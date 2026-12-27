/// What a test does with the files on the server, through `TestServer.call`.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:serverpod/serverpod.dart';
import 'package:serverpod_cloud_storage_s3_compat/serverpod_cloud_storage_s3_compat.dart';
import 'package:serverpod_offline_files_server/serverpod_offline_files_server.dart';
import 'package:serverpod_offline_sync_server/serverpod_offline_sync_server.dart' hide Protocol;

typedef FileOfSpace = (UuidValue account, UuidValue file);

String _path(UuidValue account, UuidValue file) => '${account.uuid}/${file.uuid}';

CloudStorage _storage(Session session) => session.serverpod.storage[session.serverpod.offlineFilesConfig.storageId]!;

/// The files the server has confirmed.
Future<List<UuidValue>> objectsOf(Session session, UuidValue account) async => [
  for (final object in await OfflineFileObject.db.find(session, where: (t) => t.spaceUuid.equals(account)))
    object.fileId,
];

Future<Set<UuidValue>> unreferencedOf(Session session, UuidValue account) async => {
  for (final object in await OfflineFileObject.db.find(session, where: (t) => t.spaceUuid.equals(account)))
    if (object.unreferencedSince != null) object.fileId,
};

Future<List<UuidValue>> reservationsOf(Session session, UuidValue account) async => [
  for (final reservation in await OfflineFileReservation.db.find(session, where: (t) => t.spaceUuid.equals(account)))
    reservation.fileId,
];

Future<void> expireReservations(Session session, UuidValue account) => OfflineFileReservation.db.updateWhere(
  session,
  columnValues: (t) => [t.expiresAt(DateTime.utc(2020))],
  where: (t) => t.spaceUuid.equals(account),
);

/// Of all accounts.
Future<void> expireLinks(Session session, void _) =>
    session.db.unsafeExecute('UPDATE "serverpod_cloud_storage_direct_download" SET "expiration" = \'2020-01-01\'');

/// A link for someone who is not a member, or the name of the problem.
Future<(String? url, String? problem)> linkFor(Session session, (UuidValue, UuidValue, Duration?) file) async {
  try {
    final download = await createOfflineFileDownload(session, file.$1, file.$2, expiresIn: file.$3);
    return (download.url, null);
  } on OfflineFilesException catch (error) {
    return (null, error.problem.name);
  }
}

/// A link that says what the file is and how to save it.
Future<String> describedLinkFor(Session session, (UuidValue, UuidValue, String?, String?) file) async =>
    (await createOfflineFileDownload(
      session,
      file.$1,
      file.$2,
      contentType: file.$3,
      downloadFileName: file.$4,
    )).url;

/// What a server does that crashes right after the storage has verified an upload.
Future<bool> verifyOnly(Session session, FileOfSpace file) =>
    _storage(session).verifyUpload(session: session, path: _path(file.$1, file.$2));

/// As if other bytes had arrived.
Future<void> storeWrong(Session session, (UuidValue, UuidValue, int) file) => _storage(session).storeFile(
  session: session,
  path: _path(file.$1, file.$2),
  byteData: ByteData(file.$3),
);

/// Loses a file, but not its row.
Future<void> forget(Session session, FileOfSpace file) async {
  await OfflineFileObject.db.deleteWhere(session, where: (t) => t.fileId.equals(file.$2));
  await _storage(session).deleteFile(session: session, path: _path(file.$1, file.$2));
}

Future<void> maintain(Session session, void _) => maintainOfflineFiles(session);

/// Runs the maintenance, and in between, as soon as the bytes of the file are checked, removes the
/// space or else the upload.
Future<void> maintainInterrupted(Session session, (UuidValue, UuidValue, {bool deletesSpace}) file) async {
  final (space, id, :deletesSpace) = file;
  final storages = session.serverpod.storage;
  final original = _storage(session);
  storages[original.storageId] = _InterruptedStorage(original, _path(space, id), () async {
    if (deletesSpace) return deleteSpace(session, space);
    await original.deleteFile(session: session, path: _path(space, id));
    await OfflineFileReservation.db.deleteWhere(session, where: (t) => t.fileId.equals(id));
  });
  try {
    await maintainOfflineFiles(session);
  } finally {
    storages[original.storageId] = original;
  }
}

/// Lets another writer hold the space for [Duration], and returns once it does.
Future<void> holdSpace(Session session, (UuidValue, Duration) hold) async {
  final (space, duration) = hold;
  final writer = await session.serverpod.createSession(enableLogging: false);
  final isHeld = Completer<void>();
  final writing = writer.db.transactionForUser(space, (tx) {
    isHeld.complete();
    return Future<void>.delayed(duration);
  }, spaceId: space);
  unawaited(writing.whenComplete(writer.close));
  await isHeld.future;
}

/// Tries to delete the space while the maintenance, or else a request that the test makes meanwhile,
/// has found it, but its sync transaction has not begun. Returns whether the deletion had to wait.
Future<bool> deleteMeanwhile(Session session, (UuidValue, {bool maintains}) of) async {
  final (space, :maintains) = of;
  Future<void>? maintenance;
  var hasWaited = false;
  await session.db.transaction((tx) async {
    // Holds up a sync transaction where it looks for its node, right after its space.
    await session.db.unsafeExecute('LOCK TABLE "crdt_nodes" IN ACCESS EXCLUSIVE MODE', transaction: tx);
    if (maintains) {
      final other = await session.serverpod.createSession(enableLogging: false);
      maintenance = maintainOfflineFiles(other).whenComplete(other.close);
    }
    final waiting = Stopwatch()..start();
    while ((await session.db.unsafeQuery(
      "SELECT 1 FROM pg_locks WHERE relation = 'crdt_nodes'::regclass AND NOT granted",
      transaction: tx,
    )).isEmpty) {
      if (waiting.elapsed > const Duration(seconds: 10)) throw StateError('Nothing waits');
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    final savepoint = await tx.createSavepoint();
    await session.db.unsafeExecute("SET LOCAL lock_timeout = '300ms'", transaction: tx);
    try {
      await session.db.unsafeExecute(
        'DELETE FROM "offline_sync_spaces" WHERE "uuidSpaceId" = \'${space.uuid}\'',
        transaction: tx,
      );
    } on DatabaseQueryException catch (error) {
      // lock_not_available
      if (error.code != '55P03') rethrow;
      hasWaited = true;
    }
    await savepoint.rollback();
  });
  await maintenance;
  return hasWaited;
}

/// Takes away the write access of the user, or all access, as soon as the bytes of the file are checked.
Future<void> restrictDuringCheck(
  Session session,
  (UuidValue, UuidValue, UuidValue, {bool revokes}) of,
) async {
  final (space, id, user, :revokes) = of;
  final pod = session.serverpod;
  final original = _storage(session);
  pod.storage[original.storageId] = _InterruptedStorage(original, _path(space, id), () async {
    pod.storage[original.storageId] = original;
    final other = await pod.createSession(enableLogging: false);
    try {
      await (revokes ? revokeReader(other, (space, user)) : setWriteAccess(other, (space, user, false)));
    } finally {
      await other.close();
    }
  });
}

/// Does something else after the file at a path was read.
class _InterruptedStorage(
  final CloudStorage _storage,
  final String _path,
  final Future<void> Function() _interrupt,
) implements CloudStorage {
  @override
  Future<bool> verifyUpload({required Session session, required String path}) =>
      _storage.verifyUpload(session: session, path: path);

  @override
  Future<FileStat> statFile({required Session session, required String path}) =>
      _storage.statFile(session: session, path: path);

  @override
  Future<ByteData> retrieveFile({required Session session, required String path}) async {
    final bytes = await _storage.retrieveFile(session: session, path: path);
    if (path == _path) await _interrupt();
    return bytes;
  }

  @override
  Future<void> deleteFile({required Session session, required String path}) =>
      _storage.deleteFile(session: session, path: path);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<bool> deleteFiles(Session session, UuidValue space) => deleteOfflineFiles(session, space);

/// As if the links to upload files had expired.
Future<void> expireUploads(Session session, UuidValue space) async {
  await expireReservations(session, space);
  await OfflineFileObject.db.updateWhere(
    session,
    columnValues: (t) => [t.verifiedAt(DateTime.utc(2020))],
    where: (t) => t.spaceUuid.equals(space),
  );
}

Future<bool> isStored(Session session, FileOfSpace file) =>
    _storage(session).fileExists(session: session, path: _path(file.$1, file.$2));

Future<UuidValue> share(Session session, (UuidValue, UuidValue) users) => session.offlineSync.spaces.create(
  grants: {users.$1: OfflineSyncSpaceRole.readWrite, users.$2: OfflineSyncSpaceRole.readOnly},
);

Future<void> setWriteAccess(Session session, (UuidValue, UuidValue, bool) grant) => session.offlineSync.spaces.grant(
  space: grant.$1,
  user: grant.$2,
  role: grant.$3 ? OfflineSyncSpaceRole.readWrite : OfflineSyncSpaceRole.readOnly,
);

Future<void> revokeReader(Session session, (UuidValue, UuidValue) membership) =>
    session.offlineSync.spaces.revoke(space: membership.$1, user: membership.$2);

Future<void> deleteSpace(Session session, UuidValue space) =>
    OfflineSyncSpace.db.deleteWhere(session, where: (t) => t.uuidSpaceId.equals(space));

Future<bool> hasSpace(Session session, UuidValue space) async =>
    await OfflineSyncSpace.db.findFirstRow(session, where: (t) => t.uuidSpaceId.equals(space)) != null;

Future<bool> rejectsConfiguration(Session session, OfflineFilesConfig config) async {
  final pod = session.serverpod;
  final original = pod.offlineFilesConfig;
  try {
    pod.configureOfflineFiles(config);
    return false;
  } on ArgumentError {
    return identical(pod.offlineFilesConfig, original);
  } finally {
    pod.configureOfflineFiles(original);
  }
}

Future<OfflineFilesConfig> useMinimalMargin(Session session, void _) async {
  final pod = session.serverpod;
  final original = pod.offlineFilesConfig;
  pod.configureOfflineFiles(
    OfflineFilesConfig(
      storageId: original.storageId,
      linkDuration: original.linkDuration,
      reservationDuration: original.linkDuration + const Duration(microseconds: 1),
    ),
  );
  return original;
}

/// Uses an S3 storage that cannot prevent overwrites. It signs links without a connection.
Future<OfflineFilesConfig> useMultipartStorage(Session session, void _) async {
  final pod = session.serverpod;
  final original = pod.offlineFilesConfig;
  const storageId = 'multipart';
  pod.storage[storageId] = S3CompatCloudStorage(
    storageId: storageId,
    accessKey: 'localtest',
    secretKey: 'localtestonly',
    bucket: 'offline-files',
    region: 'us-east-1',
    public: false,
    endpoints: CustomEndpointConfig(baseUri: Uri.parse('http://127.0.0.1/')),
    uploadStrategy: MultipartPostUploadStrategy(),
  );
  pod.configureOfflineFiles(const OfflineFilesConfig(storageId: storageId));
  return original;
}

Future<void> restoreConfig(Session session, OfflineFilesConfig config) async =>
    session.serverpod.configureOfflineFiles(config);

Future<int> collect(Session session, UuidValue space) =>
    deleteUnreferencedOfflineFiles(session, space, gracePeriod: const Duration(days: 30));

Future<void> ageMark(Session session, FileOfSpace file) async {
  await OfflineFileObject.db.updateWhere(
    session,
    columnValues: (t) => [t.unreferencedSince(DateTime.now().toUtc().subtract(const Duration(days: 31)))],
    where: (t) => t.spaceUuid.equals(file.$1) & t.fileId.equals(file.$2) & t.unreferencedSince.notEquals(null),
  );
}

Future<void> collectWithoutStorage(Session session, UuidValue space) async {
  final pod = session.serverpod;
  final original = pod.offlineFilesConfig;
  try {
    pod.configureOfflineFiles(OfflineFilesConfig(storageId: 'missing', references: original.references));
    await collect(session, space);
  } finally {
    pod.configureOfflineFiles(original);
  }
}

Future<void> collectWithoutLookup(Session session, UuidValue space) async {
  final pod = session.serverpod;
  final original = pod.offlineFilesConfig;
  try {
    pod.configureOfflineFiles(const OfflineFilesConfig());
    await collect(session, space);
  } finally {
    pod.configureOfflineFiles(original);
  }
}

Future<int> collectImmediately(Session session, UuidValue space) =>
    deleteUnreferencedOfflineFiles(session, space, gracePeriod: Duration.zero);
