---
name: serverpod-offline-files-client-usage
description: Files and attachments that work offline in a Serverpod app (`serverpod_offline_files_client`, `client.offlineFiles`) — opening a store, saving files with synced rows, reading, syncing, transfer status, freeing up space. Use when an app adds, shows, syncs or removes files next to models with database `sync`. For the server's setup, storage and retention, use serverpod-offline-files-server-usage.
---

# Serverpod Offline Files: the app

`serverpod_offline_files_client` keeps files next to the rows of `serverpod_offline_sync`. Row sync carries the metadata (`OfflineFile`: `contentType`, `byteSize`, `sha256`, `uploadedAt`). The bytes stay in a local directory and travel separately through private server storage.

- **A file never changes.** Different bytes are a new file with a new id. To edit, add a new file and update the reference.
- **The app owns the reference.** Store the file's id in a synced model of its own, as a plain `UuidValue`.
- **A row can arrive before its bytes.** Always handle a file that is not available yet, and keep the row and its reference when a read fails.
- **Row sync finishing does not mean the files are uploaded.** Transfers go on in the background while the store is open.
- **Native only.** The package uses `dart:io` and does not run on the web.

This builds on the `serverpod-offline-sync` skill: spaces, `transactionForUser` and the rules for synced models apply here too.

## References

| Task | Reference |
| --- | --- |
| Show pending, blocked or lost files, handle errors and retries | [status-and-errors.md](references/status-and-errors.md) |
| Remove local copies to save space | [free-up-space.md](references/free-up-space.md) |

## Model the reference

```yaml
class: Attachment
table: attachment
database: sync
fields:
  name: String
  ### The id of an `OfflineFile`.
  fileId: UuidValue
```

## Open a store

After sign-in, open the sync session and then one store per account and space:

```dart
final session = await client.createSyncSession(databasePath, persistentUserId: userId);
final files = await client.offlineFiles.open(
  session,
  userId: userId, // the same as persistentUserId
  directory: Directory(path.join(accountDirectory.path, 'files')),
);
```

- **Give each account and space a directory of its own**, that nothing else writes to. The wrong directory can make staged files look like a rolled-back add, which removes them.
- Keep the store open as long as the account is, not per screen. A second open of the directory throws `StateError`, also from another isolate.
- Use persistent app storage, not a cache or temporary directory: it can hold the only copy of a file. On iOS, do not use a directory shared through an app group.
- `eagerDownloads: false` downloads a file only when it is read. The default downloads all files of the space.
- For a shared space, pass `space: spaceUuid`, after row sync has delivered the membership. Without a membership, `open` throws `OfflineFilesException` with `accessDenied`.

## Save a file with its reference

Write the bytes first, then the file's row and the reference in **one transaction of the store's space**, so that neither exists without the other. This needs no connection:

```dart
final file = await files.stage(bytes, contentType: 'image/jpeg');
try {
  await session.db.transactionForUser(userId, (tx) async {
    await files.insert([file], transaction: tx);
    await Attachment.db.insertRow(session, Attachment(name: name, fileId: file.id!), transaction: tx);
  }, spaceId: files.space);
} on Object {
  await files.discard([file]);
  rethrow;
}
```

- For a single small file, `files.add(bytes, contentType: ..., transaction: tx)` inside the transaction stages and inserts at once.
- Always pass `spaceId: files.space`. `insert` throws `StateError` in a transaction of another space.
- Never insert, update or delete `OfflineFile` rows yourself, and never touch the files in the directory.
- `stage` needs write access and throws `OfflineFilesException` with `accessDenied` for a `readOnly` member.
- The server refuses files above its limit, by default 10 MiB, only at the upload. Check the size before saving.

To replace a file, stage and insert the new one and update the reference with `columns: (t) => [t.fileId]` in the same transaction. To remove an attachment, delete only the app's row.

## Read a file

```dart
try {
  final bytes = await files.read(attachment.fileId); // downloads it first if needed
} on FileNotAvailableException {
  // Not here, and it cannot be downloaded now. Show a placeholder and offer to try again.
}
```

`files.isOnDevice(id)` tells whether a read needs no connection. `session.db.watch<OfflineFile>()` tells the UI about size, type and `uploadedAt`, which is only a hint.

## Synchronize

**Use `client.offlineFiles` in place of `client.offlineSync`**, never both. It synchronizes the rows and wakes all open stores of the session, so one call or subscription per session is enough, whatever the number of stores.

```dart
await client.offlineFiles.syncOnce(session); // e.g. on pull-to-refresh
```

`syncContinuously` does not reconnect. The app does:

```dart
final leaving = Completer<void>(); // completed when the user leaves the account

while (!leaving.isCompleted) {
  try {
    await client.offlineFiles.syncOnce(session);
    final subscription = client.offlineFiles.syncContinuously(session);
    try {
      await Future.any([subscription.done, leaving.future]);
    } finally {
      await subscription.cancel();
    }
  } on Object catch (error) {
    // Offline, or a failure that retrying does not fix: see the serverpod-offline-sync skill.
    debugPrint('Could not synchronize: $error');
  }
  await Future.any([leaving.future, Future<void>.delayed(const Duration(seconds: 5))]);
}
```

Both take `onMergeSuccess`, like those of `client.offlineSync`. Call `files.wake()` only to retry at once, or after a row sync of your own.

## Leave the account

Close in this order, and await each step:

```dart
leaving.complete();
await syncing; // the loop above, which cancels the subscription
await files.close();
await session.close();
```

Closing does not wait for uploads. They resume at the next open. **Before deleting an account's directory**, check that nothing is left to upload, as in [status-and-errors.md](references/status-and-errors.md#before-deleting-local-data).
