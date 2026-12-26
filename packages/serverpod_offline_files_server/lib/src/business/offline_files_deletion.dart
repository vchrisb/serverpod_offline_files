import 'package:serverpod/serverpod.dart';
import 'package:serverpod_offline_files_server/src/business/offline_files_config.dart';
import 'package:serverpod_offline_files_server/src/generated/protocol.dart';
import 'package:serverpod_offline_sync_server/serverpod_offline_sync_server.dart' show OfflineSyncSpace;

/// Deletes all files of [space], which has to be deleted before: nobody can add one then. Can be
/// repeated, as after an interruption.
///
/// Returns whether nothing is left to do. A link to upload a file works for a while, so a file that was
/// reserved or confirmed a short time ago stays noted, for a later call to delete what may still arrive.
Future<bool> deleteOfflineFiles(Session session, UuidValue space) async {
  if (await OfflineSyncSpace.db.findFirstRow(session, where: (t) => t.uuidSpaceId.equals(space)) != null) {
    throw StateError('The space ${space.uuid} is still there');
  }
  final config = session.serverpod.offlineFilesConfig;
  final storage = session.serverpod.storage[config.storageId] ?? (throw StateError('No storage "${config.storageId}"'));
  Future<void> delete(UuidValue fileId, [String? path]) =>
      storage.deleteFile(session: session, path: path ?? '${space.uuid}/${fileId.uuid}');

  final now = DateTime.now().toUtc();
  var isDone = true;
  final objects = await OfflineFileObject.db.find(session, where: (t) => t.spaceUuid.equals(space));
  for (final object in objects) {
    if (object.deletedAt == null) await delete(object.fileId, object.path);
    if (object.verifiedAt.add(config.linkDuration).isAfter(now)) {
      isDone = false;
    } else {
      await OfflineFileObject.db.deleteRow(session, object);
    }
  }
  final reservations = await OfflineFileReservation.db.find(session, where: (t) => t.spaceUuid.equals(space));
  for (final reservation in reservations) {
    await delete(reservation.fileId);
    if (reservation.expiresAt.isAfter(now)) {
      isDone = false;
    } else {
      await OfflineFileReservation.db.deleteRow(session, reservation);
    }
  }
  return isDone;
}
