---
name: serverpod-offline-files-server-usage
description: Server side of offline files in Serverpod (`serverpod_offline_files_server`) — adding the module, choosing private storage, limits, maintenance, share links, deleting files. Use when setting up or configuring offline files, or writing server code for them. For the app's part, use serverpod-offline-files-client-usage. For plain uploads without offline sync, use serverpod-file-uploads.
---

# Serverpod Offline Files: the server

`serverpod_offline_files_server` stores the files of apps that use `serverpod_offline_sync`. The rows (`OfflineFile`) synchronize like any other, and the module's endpoint checks access, reserves quota, hands out temporary links to private storage and verifies size and SHA-256 of each upload.

- **The app needs no endpoint for transfers.** The client package calls the module's own.
- **A file belongs to a space.** Members may download, and members with `readWrite` may upload. There are no permissions per file.
- **A file never changes**, and its id is never used again after a deletion.
- **`OfflineFile.uploadedAt` and `contentType` are only claims of a client.** Do not decide on them in server code.
- **By default, nothing is ever deleted**, also not when the last reference is gone. Files go on counting against the quota.

## References

| Task | Reference |
| --- | --- |
| Use S3 or another storage, or find out why uploads stay pending | [storage.md](references/storage.md) |
| Track references, delete unreferenced files, clean up after a deleted space | [retention.md](references/retention.md) |
| Give a file to someone outside the space | [sharing.md](references/sharing.md) |

## Set up

1. Add `serverpod_offline_sync_server` and `serverpod_offline_files_server` to the server, and `serverpod_offline_sync_client` and `serverpod_offline_files_client` to the generated client and the app. Keep the Serverpod packages and the CLI on the same version. The files packages are not on pub.dev, so depend on both through Git at the same `ref`:

   ```yaml
   dependencies:
     serverpod_offline_files_server:
       git:
         url: https://github.com/vchrisb/serverpod_offline_files.git
         path: packages/serverpod_offline_files_server
         ref: v0.1.0
   ```

2. Register both modules in `config/generator.yaml`:

   ```yaml
   modules:
     serverpod_offline_sync:
       nickname: offline_sync
     serverpod_offline_files:
       nickname: offline_files
   ```

3. Run `serverpod generate` and `serverpod create-migration`, and apply the migration.

The module adds a sync table, so **every app must be updated before it can sync again**. Release the server and the app together. User ids must be UUIDs.

## Configure

Only needed to change the defaults. Call it before `pod.start()`:

```dart
pod.configureOfflineFiles(const OfflineFilesConfig(
  maxFileSize: 20 * 1024 * 1024,
  maxSpaceSize: 4 * 1024 * 1024 * 1024,
  references: fileReferences,
));
```

| Option | Default | |
| --- | --- | --- |
| `maxFileSize` | 10 MiB | The server and the devices hold a whole file in memory |
| `maxSpaceSize` | 2 GiB | For all files of a space, including reservations |
| `linkDuration` | 10 minutes | How long links for uploads and downloads work |
| `reservationDuration` | 1 hour | Must exceed `linkDuration` |
| `storageId` | `private` | Must be a private storage that prevents overwrites, see [storage.md](references/storage.md) |
| `references` | none | Finds the files still in use, see [retention.md](references/retention.md) |

## Schedule maintenance

**Always schedule `maintainOfflineFiles` daily.** It settles expired reservations and retries interrupted deletions. It never starts to delete a confirmed file.

```dart
class FilesFutureCall extends FutureCall {
  static const identifier = 'files';

  Future<void> maintain(Session session) => maintainOfflineFiles(session);
}
```

After `serverpod generate`, following `pod.start()`:

```dart
await pod.futureCalls.cancel(FilesFutureCall.identifier); // not twice, after a restart
await pod.futureCalls.callRecurring(identifier: FilesFutureCall.identifier).cron('0 3 * * *').files.maintain();
```

## Rules for server code

- `session.offlineFiles` acts as the authenticated user and checks the access to the space. Pass `space:` for a shared one.
- The top-level functions `createOfflineFileDownload`, `deleteUnreferencedOfflineFiles`, `deleteOfflineFiles` and `maintainOfflineFiles` **check no access**. Call them only from trusted code, or after a check of your own.
- Never write the tables `offline_files_file`, `offline_files_object` and `offline_files_reservation` yourself, and never change or delete the module's objects in the storage.
