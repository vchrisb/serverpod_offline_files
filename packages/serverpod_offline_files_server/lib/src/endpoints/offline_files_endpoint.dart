import 'package:serverpod/serverpod.dart';
import 'package:serverpod_offline_files_server/src/business/offline_files.dart';
import 'package:serverpod_offline_files_server/src/generated/protocol.dart';

/// Moves the bytes of files, whose rows `serverpod_offline_sync` synchronizes. Each call is about a
/// file of a space, by default the account's own.
class OfflineFilesEndpoint extends Endpoint {
  @override
  bool get requireLogin => true;

  /// Keeps room for a file and says where to upload it.
  Future<OfflineFileUpload> createUpload(Session session, UuidValue fileId, {UuidValue? space}) =>
      session.offlineFiles.createUpload(fileId, space: space);

  /// Checks what was uploaded. The file is only safe once this has returned.
  Future<void> confirmUpload(Session session, UuidValue fileId, {UuidValue? space}) =>
      session.offlineFiles.confirmUpload(fileId, space: space);

  /// Returns a link to download a file, with its size and digest.
  Future<OfflineFileDownload> createDownload(Session session, UuidValue fileId, {UuidValue? space}) =>
      session.offlineFiles.createDownload(fileId, space: space);

  /// Which of [fileIds] the server has.
  Future<Set<UuidValue>> confirmed(Session session, Set<UuidValue> fileIds, {UuidValue? space}) =>
      session.offlineFiles.confirmed(fileIds, space: space);
}
