# Serverpod Offline Files

`serverpod_offline_files` lets a native Dart or Flutter app attach files to synced
records while offline. A user can save a photo, close the app and reopen it
without a connection. Once the device reconnects and syncs, another device
can fetch the photo from private Serverpod storage.

This optional module builds on `serverpod_offline_sync`. Row sync carries the
file ID, size, content type, SHA-256 digest and an upload timestamp. The bytes
travel separately through `CloudStorage`. A device can sync a list of reports
without downloading every attachment.

## What users see

Suppose a field worker takes a photo on a phone and a colleague opens the
same report on a tablet. Both belong to the report's shared space.

| When | Phone | Tablet |
| --- | --- | --- |
| The phone is offline | Saves the photo and shows it immediately | Still shows the previous report |
| The report and file metadata sync | Keeps the local copy while the upload runs | Can show the report with a pending attachment |
| The server verifies the bytes | Can clear the pending upload | Can request the photo, even before the next row sync |
| The upload timestamp syncs | Keeps its copy for offline use | Downloads automatically by default, or waits for the first read |
| Both devices go offline | Can reopen the original | Can open a downloaded photo. A photo it never fetched must wait |

A **completed row sync** tells the application that rows were exchanged.
A **confirmed upload** means the server checked the bytes and recorded the
object. A **local copy** lets that device open the file offline while it has
access. The UI can show these states separately. Keep the report and its
reference intact if a read fails.

## Adding an attachment

The application owns the reference. For example, a synced
[`Attachment` row](../../tests/serverpod_offline_files/serverpod_offline_files_test_server/lib/src/models/attachment.spy.yaml)
stores a `UuidValue` called `fileId`. Each edit that changes the bytes creates a
new file ID. Row sync resolves concurrent edits to the reference.

Given an account's sync session, a private directory for this user and space,
and the photo bytes, a writer can save the attachment offline.

```dart
final files = await client.offlineFiles.open(
  session,
  userId: userId,
  space: spaceUuid,
  directory: directory,
);

await session.db.transactionForUser(userId, (tx) async {
  final photo = await files.add(bytes, contentType: 'image/jpeg', transaction: tx);
  await Attachment.db.insertRow(session, Attachment(fileId: photo.id!), transaction: tx);
}, spaceId: files.space);
```

Omit `space` for personal files. For several large files, use
[`stage` and `insert`](../../packages/serverpod_offline_files_client/README.md#save-a-reference)
to write the bytes before opening the transaction.

When connected, call `await client.offlineFiles.syncOnce(session)` or start
`client.offlineFiles.syncContinuously(session)`. One session coordinates all
its open stores. Keep them open for transfers. On another device, use
`await files.read(attachment.fileId)` to read a local copy or request a download.
Set `eagerDownloads: false` when opening a store to fetch only on demand.

## Responsibilities and limits

| Component | Responsibility |
| --- | --- |
| [Client package](../../packages/serverpod_offline_files_client/README.md) | Local files, transfer scheduling, integrity checks, status and restart recovery |
| [Server package](../../packages/serverpod_offline_files_server/README.md) | Space permissions, quota reservations, temporary storage access, verification and maintenance |
| Application | Authentication, space grants, attachment references, reconnecting row sync, presenting failures, scheduling maintenance and deciding retention |

The current packages target Serverpod 4.2.0, use SQLite on the device and
PostgreSQL on the server, and require UUID user IDs. The client uses `dart:io`.
The defaults are 10 MiB per file, 2 GiB per space and three concurrent
transfers per store. Upload and server verification can each hold a whole
file in memory. An interrupted transfer starts again from the beginning.

Sharing works by space. For a single file, or for the public, the server can
[make a link](../../packages/serverpod_offline_files_server/README.md#share-outside-a-space).
The application decides who gets it.

The module provides no browser storage, OS background transfer service,
in-place file editing or automatic eviction. Apps can
[free up space](../../packages/serverpod_offline_files_client/README.md#free-up-space)
themselves. By default, removing the last known reference leaves the object in
storage and counting toward quota.
[Opt-in cleanup](transfer-protocol.md#retention-and-deletion) reclaims space
after a grace period. An offline device may still hold a reference, so the
application must be able to repair late edits before enabling deletion.

Try it with the [attachment demo](../../examples/offline_files/README.md), an app and
a server of their own. See the [transfer protocol](transfer-protocol.md) for the four endpoint calls,
failure recovery, status fields and deletion rules.
