/// What a test does with the files on the server, through `TestServer.call`.
library;

import 'dart:typed_data';

import 'package:serverpod/serverpod.dart';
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
