import 'package:serverpod/serverpod.dart';
import 'package:serverpod_offline_files_server/src/business/offline_files.dart';
import 'package:serverpod_offline_files_server/src/business/offline_files_config.dart';
import 'package:serverpod_offline_files_server/src/generated/protocol.dart';
import 'package:serverpod_offline_sync_server/serverpod_offline_sync_server.dart' show OfflineSyncSpace;

// Acting as a space creates it if missing. Skip deleted spaces before
// entering a sync transaction or calling the application's reference lookup.
Future<bool> _exists(Session session, UuidValue space) async =>
    await OfflineSyncSpace.db.findFirstRow(session, where: (t) => t.uuidSpaceId.equals(space)) != null;

/// Settle expired reservations, retry previously requested deletions and
/// mark unreferenced objects. Never start a deletion of a confirmed file.
Future<void> maintainOfflineFiles(Session session) async {
  final expired = await OfflineFileReservation.db.find(session, where: (t) => t.expiresAt < DateTime.now().toUtc());
  for (final reservation in expired) {
    await _logged(session, () async {
      if (await _exists(session, reservation.spaceUuid)) {
        await OfflineFiles.asServer(session, reservation.spaceUuid).settle(reservation);
      }
    });
  }
  for (final object in await _pending(session)) {
    await _logged(session, () async {
      if (await _exists(session, object.spaceUuid)) await _finishDeletion(session, object);
    });
  }
  final references = session.serverpod.offlineFilesConfig.references;
  if (references == null) return;
  final spaces = await session.db.unsafeQuery(
    'SELECT DISTINCT "spaceUuid" FROM "${OfflineFileObject.t.tableName}" WHERE "deletionStartedAt" IS NULL',
  );
  for (final row in spaces) {
    final space = UuidValue.withValidation('${row.single}');
    await _logged(session, () async {
      if (await _exists(session, space)) {
        await OfflineFiles.asServer(session, space).markUnreferenced(references);
      }
    });
  }
}

/// Irrevocably retire files observed without live references for [gracePeriod].
/// Call from a trusted server job only if the app can repair late offline edits.
/// Returns the number of objects for which this call released quota.
/// A failed storage deletion can be retried by [maintainOfflineFiles].
Future<int> deleteUnreferencedOfflineFiles(Session session, UuidValue space, {required Duration gracePeriod}) async {
  if (gracePeriod <= Duration.zero) throw ArgumentError.value(gracePeriod, 'gracePeriod', 'Must be positive');
  final references = session.serverpod.offlineFilesConfig.references;
  if (references == null) throw StateError('Cleanup requires a complete reference lookup.');
  if (!await _exists(session, space)) throw StateError('The space ${space.uuid} does not exist.');
  await OfflineFiles.asServer(session, space).markUnreferenced(references, gracePeriod: gracePeriod);
  var deleted = 0;
  for (final object in await _pending(session, space)) {
    if (await _finishDeletion(session, object)) deleted++;
  }
  return deleted;
}

Future<List<OfflineFileObject>> _pending(Session session, [UuidValue? space]) => OfflineFileObject.db.find(
  session,
  where: (t) {
    final pending = t.deletionStartedAt.notEquals(null) & t.deletedAt.equals(null);
    return space == null ? pending : pending & t.spaceUuid.equals(space);
  },
);

// Retirement is durable before storage I/O. Repeating the delete is safe even
// after a crash between storage success and the quota update.
Future<bool> _finishDeletion(Session session, OfflineFileObject object) async {
  final id = session.serverpod.offlineFilesConfig.storageId;
  final storage = session.serverpod.storage[id] ?? (throw StateError('No storage "$id"'));
  try {
    await storage.deleteFile(session: session, path: object.path);
  } on CloudStorageFileNotFoundException {
    // A previous attempt already removed the bytes.
  }
  final changed = await OfflineFileObject.db.updateWhere(
    session,
    columnValues: (t) => [t.deletedAt(DateTime.now().toUtc())],
    where: (t) => t.id.equals(object.id!) & t.deletedAt.equals(null),
  );
  return changed.isNotEmpty;
}

Future<void> _logged(Session session, Future<void> Function() action) async {
  try {
    await action();
  } on Object catch (error, stackTrace) {
    session.log(
      'Maintaining the files failed',
      level: LogLevel.error,
      exception: error,
      stackTrace: stackTrace,
    );
  }
}
