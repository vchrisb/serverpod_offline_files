import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:serverpod/serverpod.dart';
import 'package:serverpod_offline_files_server/src/business/offline_files_config.dart';
import 'package:serverpod_offline_files_server/src/business/offline_files_space.dart';
import 'package:serverpod_offline_files_server/src/generated/protocol.dart';
import 'package:serverpod_offline_sync_server/serverpod_offline_sync_server.dart';

/// File operations for the current request.
extension OfflineFilesSessionExtension on Session {
  /// The offline files, as the authenticated user of this session may use them.
  OfflineFilesSession get offlineFiles => OfflineFilesSession(this);
}

/// Checks the authenticated user's permissions for every operation.
class OfflineFilesSession {
  /// Use `session.offlineFiles` instead.
  OfflineFilesSession(this._session);

  final Session _session;

  /// How many ids [confirmed] takes at most.
  static const maxConfirmed = 500;

  /// Keeps room for a file and says where to upload it.
  Future<OfflineFileUpload> createUpload(UuidValue fileId, {UuidValue? space}) async =>
      (await _files(space, write: true)).createUpload(fileId);

  /// Checks what was uploaded. The file is only safe once this has returned.
  Future<void> confirmUpload(UuidValue fileId, {UuidValue? space}) async =>
      (await _files(space, write: true)).confirmUpload(fileId);

  /// Returns a link to download a file, with its size and digest.
  Future<OfflineFileDownload> createDownload(UuidValue fileId, {UuidValue? space}) async =>
      (await _files(space)).createDownload(fileId);

  /// Which of [fileIds] the server has.
  Future<Set<UuidValue>> confirmed(Set<UuidValue> fileIds, {UuidValue? space}) async {
    if (fileIds.length > maxConfirmed) throw OfflineFilesException(problem: OfflineFilesProblem.tooLarge);
    return (await _files(space)).confirmed(fileIds);
  }

  Future<OfflineFiles> _files(UuidValue? space, {bool write = false}) async {
    final user = UuidValue.withValidation(
      _session.authenticated?.userIdentifier ??
          (throw OfflineFilesException(problem: OfflineFilesProblem.accessDenied)),
    );
    final role = await _session.offlineSync.spaces.roleOf(user: user, space: space ?? user);
    if (role == null || write && !role.canWrite) {
      throw OfflineFilesException(problem: OfflineFilesProblem.accessDenied);
    }
    return OfflineFiles(_session, user: user, space: space ?? user);
  }
}

/// The files of one [space], for [user], whose access has to be checked before.
///
/// Every decision is made in a transaction for the space, which locks it. So two devices cannot both
/// take the last room, nor confirm and remove a file at once. The storage is never waited for in
/// one, but to remove bytes that are wrong.
class OfflineFiles {
  /// Does not check the access of [user] to [space]. `session.offlineFiles` does.
  OfflineFiles(this._session, {required this.user, required this.space});

  final Session _session;

  /// The user on whose behalf rows are written.
  final UuidValue user;

  /// The space of the files.
  final UuidValue space;

  /// For work of the server itself. A space may always act in itself.
  OfflineFiles.asServer(Session session, UuidValue space) : this(session, user: space, space: space);

  OfflineFilesConfig get _config => _session.serverpod.offlineFilesConfig;

  CloudStorage get _storage =>
      _session.serverpod.storage[_config.storageId] ?? (throw StateError('No storage "${_config.storageId}"'));

  String _path(UuidValue fileId) => '${space.uuid}/${fileId.uuid}';

  /// Keeps room for a file and says where to upload it. Without a description, it is there already.
  Future<OfflineFileUpload> createUpload(UuidValue fileId) async {
    final reservation = await _locked((transaction) => _reserve(fileId, transaction));
    if (reservation == null) return OfflineFileUpload();
    final description = await _storage.createUploadDescription(
      session: _session,
      path: _path(fileId),
      options: UploadOptions(
        expirationDuration: _config.linkDuration,
        maxFileSize: reservation.byteSize,
        contentLength: reservation.byteSize,
        // Never retry without it if the storage refuses: the link could replace a verified file.
        preventOverwrite: true,
      ),
    );
    // Reserving quota and signing the link take time. Never hand out a link
    // that could still accept bytes after cleanup has forgotten the reservation.
    if (DateTime.now().toUtc().add(_config.linkDuration).isAfter(reservation.expiresAt)) {
      throw OfflineFilesException(problem: OfflineFilesProblem.notReserved);
    }
    return OfflineFileUpload(description: description.encode());
  }

  /// Keeps room for the file, or returns null if the file is there already.
  Future<OfflineFileReservation?> _reserve(UuidValue fileId, Transaction transaction) async {
    if (await _object(fileId, transaction) != null) return null;
    final file = await _file(fileId, transaction);
    if (file == null) throw OfflineFilesException(problem: OfflineFilesProblem.notSynchronized);
    if (file.byteSize < 0 || !_sha256.hasMatch(file.sha256)) {
      throw OfflineFilesException(problem: OfflineFilesProblem.invalid);
    }
    if (file.byteSize > _config.maxFileSize) throw OfflineFilesException(problem: OfflineFilesProblem.tooLarge);
    if (!await _hasRoom(fileId, file.byteSize, transaction)) {
      throw OfflineFilesException(problem: OfflineFilesProblem.quotaExceeded);
    }
    return OfflineFileReservation.db.upsertRow(
      _session,
      OfflineFileReservation(
        spaceUuid: space,
        fileId: fileId,
        byteSize: file.byteSize,
        sha256: file.sha256,
        expiresAt: DateTime.now().toUtc().add(_config.reservationDuration),
      ),
      conflictColumns: (t) => [t.spaceUuid, t.fileId],
      transaction: transaction,
    );
  }

  /// Whether [byteSize] more fit, next to the files there are and the other ones being uploaded.
  Future<bool> _hasRoom(UuidValue fileId, int byteSize, Transaction transaction) async {
    final used = await _session.db.unsafeQuery(
      '''
SELECT (
  SELECT COALESCE(SUM("byteSize"), 0) FROM "${OfflineFileObject.t.tableName}" WHERE "spaceUuid" = CAST(@space AS uuid) AND "deletedAt" IS NULL
) + (
  SELECT COALESCE(SUM("byteSize"), 0) FROM "${OfflineFileReservation.t.tableName}"
  WHERE "spaceUuid" = CAST(@space AS uuid) AND "fileId" <> CAST(@file AS uuid) AND "expiresAt" > @now
)''',
      parameters: QueryParameters.named({'space': space.uuid, 'file': fileId.uuid, 'now': DateTime.now().toUtc()}),
      transaction: transaction,
    );
    return int.parse('${used.single.single}') + byteSize <= _config.maxSpaceSize;
  }

  /// Checks the uploaded bytes and makes the file available. Can be repeated.
  Future<void> confirmUpload(UuidValue fileId) async {
    final object = await _object(fileId);
    if (object != null) return _locked((transaction) => _setUploadedAt(object, transaction));
    final reservation = await _reservation(fileId);
    if (reservation == null || !reservation.expiresAt.isAfter(DateTime.now())) {
      throw OfflineFilesException(problem: OfflineFilesProblem.notReserved);
    }
    await _confirm(reservation);
  }

  Future<void> _confirm(OfflineFileReservation reservation) async {
    final fileId = reservation.fileId;
    switch (await _check(reservation)) {
      case _Upload.missing:
        throw OfflineFilesException(problem: OfflineFilesProblem.notUploaded);
      case _Upload.wrong:
        await _removeWrong(reservation);
      case _Upload.right:
        await _locked((transaction) async {
          if (await _object(fileId, transaction) != null) return;
          // Cleanup may have removed the checked bytes, along with the reservation.
          if ((await _reservation(fileId, transaction))?.id != reservation.id) {
            throw OfflineFilesException(problem: OfflineFilesProblem.notReserved);
          }
          // It may have expired since, and its room may be taken.
          if (!await _hasRoom(fileId, reservation.byteSize, transaction)) {
            throw OfflineFilesException(problem: OfflineFilesProblem.quotaExceeded);
          }
          final object = await OfflineFileObject.db.insertRow(
            _session,
            OfflineFileObject(
              spaceUuid: space,
              fileId: fileId,
              path: _path(fileId),
              byteSize: reservation.byteSize,
              sha256: reservation.sha256,
              verifiedAt: DateTime.now().toUtc(),
            ),
            transaction: transaction,
          );
          await _deleteReservation(fileId, transaction);
          await _setUploadedAt(object, transaction);
        });
    }
  }

  Future<_Upload> _check(OfflineFileReservation reservation) async {
    final path = _path(reservation.fileId);
    // Its result says nothing: it is also false for a file that was verified before, as after a crash.
    await _storage.verifyUpload(session: _session, path: path);
    try {
      final stat = await _storage.statFile(session: _session, path: path);
      if (stat.size != reservation.byteSize) return _Upload.wrong;
      final bytes = await _storage.retrieveFile(session: _session, path: path);
      final digest = sha256.convert(Uint8List.sublistView(bytes));
      return '$digest' == reservation.sha256 ? _Upload.right : _Upload.wrong;
    } on CloudStorageFileNotFoundException {
      return _Upload.missing;
    }
  }

  /// Removes what was uploaded, to make place for the right bytes. Checks again once the space is
  /// locked, as another device may have uploaded and confirmed those.
  Future<void> _removeWrong(OfflineFileReservation reservation) => _locked((transaction) async {
    if (await _object(reservation.fileId, transaction) != null) return;
    if (await _check(reservation) == _Upload.wrong) {
      await _storage.deleteFile(session: _session, path: _path(reservation.fileId));
    }
    throw OfflineFilesException(problem: OfflineFilesProblem.damaged);
  });

  /// Returns a link to download a file, with its size and digest.
  Future<OfflineFileDownload> createDownload(
    UuidValue fileId, {
    Duration? expiresIn,
    String? contentType,
    String? downloadFileName,
  }) async {
    final object = await _object(fileId);
    if (object == null) throw OfflineFilesException(problem: OfflineFilesProblem.notAvailable);
    try {
      final url = await _storage.temporaryDownloadUrl(
        session: _session,
        path: object.path,
        options: TemporaryDownloadUrlOptions(
          expirationDuration: expiresIn ?? _config.linkDuration,
          contentType: contentType,
          downloadFileName: downloadFileName,
        ),
      );
      return OfflineFileDownload(url: '$url', byteSize: object.byteSize, sha256: object.sha256);
    } on CloudStorageFileNotFoundException {
      _session.log('The storage has lost ${object.path}', level: LogLevel.error);
      throw OfflineFilesException(problem: OfflineFilesProblem.notAvailable);
    }
  }

  /// Which of [fileIds] the server has.
  Future<Set<UuidValue>> confirmed(Set<UuidValue> fileIds) async {
    final objects = await OfflineFileObject.db.find(
      _session,
      where: (t) => t.spaceUuid.equals(space) & t.fileId.inSet(fileIds) & t.deletionStartedAt.equals(null),
    );
    return {for (final object in objects) object.fileId};
  }

  /// Settles an upload that was not confirmed in time: keeps the file if it is right and there is
  /// room, and removes the reservation and what was uploaded otherwise.
  Future<void> settle(OfflineFileReservation reservation) async {
    try {
      return await _confirm(reservation);
    } on OfflineFilesException {
      // Deleted while the bytes were checked: `deleteOfflineFiles` does the rest.
      if (!await offlineFilesSpaceExists(_session, space)) return;
      await _locked((transaction) async {
        final current = await _reservation(reservation.fileId, transaction);
        // Another attempt has begun.
        if (current == null || current.expiresAt.isAfter(DateTime.now())) return;
        if (await _object(reservation.fileId, transaction) == null) {
          await _storage.deleteFile(session: _session, path: _path(reservation.fileId));
        }
        await _deleteReservation(reservation.fileId, transaction);
      });
    }
  }

  /// Sample references and decide retirement in the same transaction as writers.
  /// Only an explicit cleanup call supplies a grace period.
  Future<void> markUnreferenced(OfflineFileReferences lookup, {Duration? gracePeriod}) => _locked((transaction) async {
    final references = await lookup(_session, space, transaction);
    final objects = await OfflineFileObject.db.find(
      _session,
      where: (t) => t.spaceUuid.equals(space) & t.deletionStartedAt.equals(null),
      transaction: transaction,
    );
    final now = DateTime.now().toUtc();
    final changed = <OfflineFileObject>[];
    for (final object in objects) {
      final since = object.unreferencedSince;
      if (references.contains(object.fileId)) {
        if (since != null) changed.add(object.copyWith(unreferencedSince: null));
      } else if (since == null) {
        changed.add(object.copyWith(unreferencedSince: now));
      } else if (gracePeriod != null &&
          now.difference(since) >= gracePeriod &&
          now.difference(object.verifiedAt) >= _config.linkDuration) {
        // A tombstone stops devices from automatically re-uploading a cached
        // copy on reconnect. A device can still read its local bytes.
        final file = await _file(object.fileId, transaction);
        if (file != null) await OfflineFile.db.deleteRow(_session, file, transaction: transaction);
        changed.add(object.copyWith(deletionStartedAt: now));
      }
    }
    if (changed.isEmpty) return;
    await OfflineFileObject.db.update(
      _session,
      changed,
      columns: (t) => [t.unreferencedSince, t.deletionStartedAt],
      transaction: transaction,
    );
  });

  /// The space cannot be deleted meanwhile, and is not created if it is missing.
  Future<T> _locked<T>(TransactionFunction<T> action) async {
    try {
      return await withOfflineFilesSpace(
        _session,
        space,
        () => _session.db.transactionForUser(user, action, spaceId: space),
      );
    } on OfflineSyncSpaceRoleException {
      // Taken away since the access was checked, as while the storage was waited for.
      throw OfflineFilesException(problem: OfflineFilesProblem.accessDenied);
    } on OfflineSyncSpaceMembershipException {
      throw OfflineFilesException(problem: OfflineFilesProblem.accessDenied);
    }
  }

  // A transaction selects the write space, but reads cover all memberships.
  Future<OfflineFile?> _file(UuidValue id, Transaction transaction) => OfflineFile.db.findFirstRow(
    _session,
    where: (t) => t.id.equals(id) & t.spaceEquals(space),
    transaction: transaction,
  );

  Future<OfflineFileObject?> _object(UuidValue fileId, [Transaction? transaction]) async {
    final object = await OfflineFileObject.db.findFirstRow(
      _session,
      where: (t) => t.spaceUuid.equals(space) & t.fileId.equals(fileId),
      transaction: transaction,
    );
    // Retired IDs cannot be reused, even by an old client with a stale row.
    if (object?.deletionStartedAt != null) throw OfflineFilesException(problem: OfflineFilesProblem.notAvailable);
    return object;
  }

  Future<OfflineFileReservation?> _reservation(UuidValue fileId, [Transaction? transaction]) =>
      OfflineFileReservation.db.findFirstRow(
        _session,
        where: (t) => t.spaceUuid.equals(space) & t.fileId.equals(fileId),
        transaction: transaction,
      );

  Future<void> _deleteReservation(UuidValue fileId, Transaction transaction) => OfflineFileReservation.db.deleteWhere(
    _session,
    where: (t) => t.spaceUuid.equals(space) & t.fileId.equals(fileId),
    transaction: transaction,
  );

  /// Tells the devices that the file is there, if its row does not yet.
  Future<void> _setUploadedAt(OfflineFileObject object, Transaction transaction) async {
    final file = await _file(object.fileId, transaction);
    if (file == null || file.uploadedAt != null) return;
    await OfflineFile.db.updateRow(
      _session,
      file.copyWith(uploadedAt: object.verifiedAt),
      columns: (t) => [t.uploadedAt],
      transaction: transaction,
    );
  }

  static final _sha256 = RegExp(r'^[0-9a-f]{64}$');
}

enum _Upload {
  missing,
  wrong,
  right,
}
