# Offline files for Serverpod clients

Use immutable files alongside rows synchronized by `serverpod_offline_sync`.
The client stores bytes in a local directory and transfers them through private
Serverpod storage. It uses `dart:io` and runs on native Dart and Flutter targets.

[Product overview](../../docs/offline-files/overview.md) · [Transfer protocol](../../docs/offline-files/transfer-protocol.md) · [Compatibility](../../docs/offline-files/compatibility.md) · [Demo](../../examples/offline_files/README.md) · [Benchmarks](../../docs/offline-files/benchmarks.md)

## Open a store

Add `serverpod_offline_files_client` and `serverpod_offline_sync_client` to
the application client. Configure both modules on the server and generate the
client. Import both client libraries along with the generated application client.

```dart
final session = await client.createSyncSession(databasePath, persistentUserId: userId);
final files = await client.offlineFiles.open(
  session,
  userId: userId,
  directory: directory,
);
final file = await files.add(bytes, contentType: 'image/jpeg');
await client.offlineFiles.syncOnce(session);
final localBytes = await files.read(file.id!);

// When leaving the account, after cancelling any continuous sync.
await files.close();
await session.close();
```

Keep the store open for the account's lifetime. Each account and space needs
its own directory. Use the same user UUID for the session and the store.
A second open of that directory throws `StateError`, including from another
isolate. Await `files.close()` before reopening. Leave `.offline-files.lock`
in place. Its presence alone does not mean the store is open.

On iOS, use a directory of the app itself, not one shared through an app group.
The store keeps its lock file locked while it is open, and iOS can end an app that
is suspended while it holds a lock in a shared directory.

## Synchronize rows and files

Use one sync call per database session, even with multiple spaces open.
`client.offlineFiles.syncOnce(session)` runs Serverpod row sync and refreshes
all stores opened on that client and session. A successful round retries
pending transfers even when no rows changed. Its return means the row exchange
and local refresh finished. Uploads and downloads can still be running.
Keep the store open while they finish. Pending work resumes on reopen.

For continuous sync, start one subscription for the session. In this example
`leavingAccount` completes when the user closes the workspace.

```dart
final subscription = client.offlineFiles.syncContinuously(session);
try {
  await Future.any([subscription.done, leavingAccount]);
} finally {
  await subscription.cancel();
}
```

Cancel the subscription when leaving the account, before closing stores and
the database. As with Serverpod row sync, the caller handles disconnections
and restarts the subscription. Both entry points accept `onMergeSuccess`.
They delegate to `client.offlineSync`, so running a second row sync is
unnecessary. Stores watch local writes, incoming changes and shared roles.

Use `files.wake()` for an explicit retry, to refresh status after a local
transaction, or when integrating a custom row sync loop. With the helpers
above, ordinary synchronization needs no separate wake call.

## Save a reference

An application can store a file UUID in a synced row. Stage large files before
the transaction, then insert the metadata and reference together. For example,
given an application model `Attachment` with a `fileId` field, use

```dart
final file = await files.stage(bytes, contentType: 'application/pdf');
try {
  await session.db.transactionForUser(userId, (tx) async {
    await files.insert([file], transaction: tx);
    await Attachment.db.insertRow(session, Attachment(fileId: file.id!), transaction: tx);
  }, spaceId: files.space);
} catch (_) {
  await files.discard([file]);
  rethrow;
}
```

For a shared space, sync membership first and pass `space: spaceUuid` to
`open`. Readers can fetch files. Writes require a read-write grant. The
client watches the locally synced membership even when no file row changes.
Revocation interrupts waiting reads and prevents access to cached bytes
through the store. The bytes stay on disk.

If the server loses its copy or a writer becomes a reader before an upload
finishes, the client retains the unconfirmed bytes. While write access is
missing, `status.blockedUploads` counts those copies separately from
`status.uploads`. They keep `status.isDone` false. A reader checks for
confirmation as sync progresses without trying to upload. Recovery resumes
when the device learns that write access has returned.

## Free up space

The store never removes files by itself. `files.localFiles` has the IDs of all files
that take up space on the device, and `files.evict(ids)` removes those that need not
be there. For example, remove what no attachment refers to any more, after a sync.

```dart
final attachments = await Attachment.db.find(session, where: (t) => t.spaceEquals(files.space));
final used = {for (final attachment in attachments) attachment.fileId};
final removed = await files.evict(files.localFiles.difference(used));
```

`evict` keeps what may be the only copy: files still to be uploaded, and files that
the server does not have. It asks the server each time, and throws without removing
anything if that fails. Only files whose metadata row is gone need no connection.
Rows and the copies of other devices stay. An evicted file is not downloaded
automatically again, even after a restart, but `read` fetches it.

An empty `<id>.evicted` file remembers this. If your app repairs late offline edits
after a [cleanup on the server](../../docs/offline-files/transfer-protocol.md#retention-and-deletion),
do that before evicting, as the cached copy may be the last one.

## Transfers

Downloads are eager by default. Set `eagerDownloads: false` to fetch only
on `read`. A row can arrive before its bytes. Handle `FileNotAvailableException`
and retry later. Observe `statusChanges` and check `status.uploads`,
`status.blockedUploads` and `status.lost` before removing a directory. Closing stops
local work but an in-flight upload may finish remotely. The server verifies size and SHA-256
before confirming the file.
