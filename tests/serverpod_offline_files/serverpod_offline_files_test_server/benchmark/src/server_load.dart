/// What the scenarios do on the server, through `TestServer.call`.
library;

import 'package:serverpod/serverpod.dart';
import 'package:serverpod_offline_files_server/serverpod_offline_files_server.dart';
import 'package:serverpod_offline_files_test_server/src/generated/protocol.dart' show Attachment;
import 'package:serverpod_offline_sync_server/serverpod_offline_sync_server.dart' hide Protocol;

/// Gives [load]'s account that many confirmed files, without bytes, and refers to every other one.
Future<Set<UuidValue>> fillSpace(Session session, (UuidValue account, int files) load) async {
  final (account, count) = load;
  final ids = [for (var i = 0; i < count; i++) const Uuid().v7obj()];
  await session.db.transactionForUser(account, (tx) async {
    await Attachment.db.insert(
      session,
      [for (var i = 0; i < count; i += 2) Attachment(fileId: ids[i])],
      transaction: tx,
    );
  });
  final now = DateTime.now().toUtc();
  await OfflineFileObject.db.insert(session, [
    for (final id in ids)
      OfflineFileObject(
        spaceUuid: account,
        fileId: id,
        path: '${account.uuid}/${id.uuid}',
        byteSize: 1,
        sha256: '0' * 64,
        verifiedAt: now,
      ),
  ]);
  return ids.toSet();
}

/// Lets the next maintenance find as much to mark as the first one.
Future<void> clearMarks(Session session, UuidValue account) => OfflineFileObject.db.updateWhere(
  session,
  columnValues: (t) => [t.unreferencedSince(null)],
  where: (t) => t.spaceUuid.equals(account),
);

Future<int> countMarks(Session session, UuidValue account) => OfflineFileObject.db.count(
  session,
  where: (t) => t.spaceUuid.equals(account) & t.unreferencedSince.notEquals(null),
);

/// Removes the space of [account], for the next scenario to find none of it. Leaves the bytes.
Future<void> forgetSpace(Session session, UuidValue account) async {
  await OfflineFileObject.db.deleteWhere(session, where: (t) => t.spaceUuid.equals(account));
  await OfflineFileReservation.db.deleteWhere(session, where: (t) => t.spaceUuid.equals(account));
  await OfflineSyncSpace.db.deleteWhere(session, where: (t) => t.uuidSpaceId.equals(account));
}
