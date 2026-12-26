import 'package:attachment_demo_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart';
import 'package:serverpod_offline_files_server/serverpod_offline_files_server.dart';
import 'package:serverpod_offline_sync_server/serverpod_offline_sync_server.dart' show SpaceUuidFilter;

/// The files that attachments of [space] still refer to.
Future<Set<UuidValue>> fileReferences(Session session, UuidValue space, Transaction transaction) async {
  final attachments = await Attachment.db.find(
    session,
    where: (t) => t.spaceEquals(space),
    transaction: transaction,
  );
  return {for (final attachment in attachments) attachment.fileId};
}

/// Looks after the files every night.
class FilesFutureCall() extends FutureCall {
  static const identifier = 'files';

  Future<void> maintain(Session session) => maintainOfflineFiles(session);
}
