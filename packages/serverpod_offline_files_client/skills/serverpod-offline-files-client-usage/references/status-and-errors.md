# Status and errors

Reference for the [Serverpod Offline Files client](../SKILL.md) skill.

## Status

`files.status` is a snapshot of one store, and `files.statusChanges` a broadcast stream of its changes, without the current value. Read `status` first, then listen.

| Field | Meaning | For the user |
| --- | --- | --- |
| `uploads` | Local files the server has not confirmed | "Uploading", keep the app open |
| `blockedUploads` | The same, but the user has no write access now | Keep the bytes. They upload once access returns |
| `downloads` | Files still to download without being asked | "Downloading". With `eagerDownloads: false`, only files that got lost here |
| `elsewhere` | Files another device has not uploaded yet | Only that device can help |
| `lost` | Ids added on this device whose bytes are missing or wrong | Needs attention: they may not exist anywhere |
| `problem` | Why the server refuses an upload | See the table below |
| `isDone` | No uploads, blocked uploads or downloads, and nothing lost | "All files are safe". Ignores `elsewhere` |

There is no progress in bytes. An interrupted transfer starts again from the beginning.

## Errors

| Thrown by | Exception | Response |
| --- | --- | --- |
| `read` | `FileNotAvailableException`, with `fileId` and `cause` | Show a placeholder, keep the reference, try again later |
| `open`, `stage`, `read`, `evict` | `OfflineFilesException` with `accessDenied` | The user is not a member of the space, or for `stage` may only read. Synchronize the rows to learn of a grant |
| `open` | `StateError` | The directory is open already. Share the open store, or await its `close()` |
| `insert` | `StateError` | The transaction belongs to another space. Pass `spaceId: files.space` |
| all but `wake` | `StateError` | The store is closed |

Uploads fail in the background, and the store retries them by itself, after 2 seconds up to 5 minutes. **Write no retry loop for transfers.** `status.problem` has the server's refusal:

| `OfflineFilesProblem` | Response |
| --- | --- |
| `tooLarge` | The file is above the server's `maxFileSize`. Retrying does not help: replace it with a smaller file |
| `quotaExceeded` | The space is full. Raise the limit or clean up on the server |
| `accessDenied` | The user may not write in the space any more |
| `notSynchronized` | The row has not reached the server. Fix row sync first |
| `damaged` | Other bytes arrived than announced. It is retried |
| `notReserved`, `notUploaded` | Passes with a retry. If it stays, check the storage on the server |
| `invalid` | The `OfflineFile` row is wrong. Never write these rows yourself |
| `notAvailable` | The server does not have the file, or has deleted it for good |

When uploads stay pending without a `problem`, look at the server's log. The likely cause is a storage that cannot prevent overwrites, as the `serverpod-offline-files-server-usage` skill explains.

## Access changes

A store follows the synced membership by itself. After a revocation, `read` throws `accessDenied`, also for local files, and the bytes stay on the device. After a new grant, the store goes on with what is pending. Do not reopen it.

## Before deleting local data

The device can hold the only copy of a file. After a sync, `await files.wake()`, then delete the directory only if `status.uploads` and `status.blockedUploads` are 0 and `status.lost` is empty. Otherwise ask the user. Rows that were never synchronized are lost too when the database is deleted.
