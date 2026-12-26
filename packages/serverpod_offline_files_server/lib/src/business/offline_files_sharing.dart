import 'package:serverpod/serverpod.dart';
import 'package:serverpod_offline_files_server/src/business/offline_files.dart';
import 'package:serverpod_offline_files_server/src/generated/protocol.dart';
import 'package:serverpod_offline_sync_server/serverpod_offline_sync_server.dart' show OfflineSyncSpace;

/// Returns a link to download a file of [space], with its size and digest, for someone who need not be
/// a member. Checks no access: the caller has to decide before who may have the file.
///
/// The link works for [expiresIn], by default the `linkDuration` of the configuration, and for anyone
/// who has it. It cannot be revoked. The storage may limit the duration, as S3 does to 7 days.
///
/// With [contentType], a browser may show the file instead of saving it. Pass only types that are safe to
/// show: HTML and SVG can run scripts. With [downloadFileName], a browser saves the file under that name.
/// Without them, the file is served as `application/octet-stream` and without a name.
///
/// Throws an [OfflineFilesException] with [OfflineFilesProblem.notAvailable] if the server does not have
/// the file, or the space is deleted.
Future<OfflineFileDownload> createOfflineFileDownload(
  Session session,
  UuidValue space,
  UuidValue fileId, {
  Duration? expiresIn,
  String? contentType,
  String? downloadFileName,
}) async {
  if (expiresIn != null && expiresIn <= Duration.zero) {
    throw ArgumentError.value(expiresIn, 'expiresIn', 'Must be positive');
  }
  // The files of a deleted space stay until `deleteOfflineFiles`, but nobody is to get them any more.
  if (await OfflineSyncSpace.db.findFirstRow(session, where: (t) => t.uuidSpaceId.equals(space)) == null) {
    throw OfflineFilesException(problem: OfflineFilesProblem.notAvailable);
  }
  return OfflineFiles.asServer(session, space).createDownload(
    fileId,
    expiresIn: expiresIn,
    contentType: contentType,
    downloadFileName: downloadFileName,
  );
}
