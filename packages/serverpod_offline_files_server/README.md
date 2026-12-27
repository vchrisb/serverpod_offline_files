# Offline files for Serverpod

An optional companion to `serverpod_offline_sync`. The module synchronizes
file metadata as rows and transfers immutable bytes through Serverpod
`CloudStorage`. Applications keep their own references to file UUIDs.

[Product overview](../../docs/offline-files/overview.md) · [Transfer protocol](../../docs/offline-files/transfer-protocol.md) · [Compatibility](../../docs/offline-files/compatibility.md) · [Demo](../../examples/offline_files/README.md) · [Benchmarks](../../docs/offline-files/benchmarks.md)

## Setup

Add `serverpod_offline_sync_server` and `serverpod_offline_files_server`
to the server and the matching client packages to the generated client.
Register both modules in the application server's `config/generator.yaml`.

```yaml
modules:
  serverpod_offline_sync:
    nickname: offline_sync
  serverpod_offline_files:
    nickname: offline_files
```

Run `serverpod generate` and `serverpod create-migration` in the application
server. Apply the migration and deploy compatible clients together. Adding
a sync table changes the schema used by every device.

Use UUID user identifiers and private storage that supports direct uploads,
overwrite prevention, verification and temporary download links. The default storage ID is `private`.

**The storage must support `preventOverwrite` for direct uploads.** Otherwise a
link that is still valid could replace a file after it was verified. For S3, use
`S3CompatCloudStorage` with `PresignedPutUploadStrategy`. The multipart POST of
`S3CloudStorage` does not support it. With such a storage every upload fails with
the storage's error in the server log, and the files stay pending on the devices.
The module never retries without the protection. It cannot detect a storage or
service that ignores the option, so check yours against
[Compatibility](../../docs/offline-files/compatibility.md#private-storage).

To override the default limits, configure the instance before startup.

```dart
pod.configureOfflineFiles(const OfflineFilesConfig(
  maxFileSize: 20 * 1024 * 1024,
  maxSpaceSize: 4 * 1024 * 1024 * 1024,
));
```

`configureOfflineFiles` throws `ArgumentError` before replacing the current
configuration if either size limit is nonpositive, the file limit exceeds
the space limit, or the storage ID is blank. Empty files are still allowed.
Use a positive `linkDuration` and a longer `reservationDuration`. Leave time
for the server to commit the reservation and issue the upload link.

For more than about 1000 devices at once, the server needs `relic_native` 2.1.1,
which Serverpod 4.2.0 does not have yet. See
[Compatibility](../../docs/offline-files/compatibility.md#relic_native-211--http-adapter-under-load).

## Access and lifecycle

The generated endpoint delegates to `session.offlineFiles`. The authenticated
user's personal space is the default. Pass `space: spaceUuid` for a shared
space. Downloads and confirmation queries require membership. Creating and
confirming uploads require write access. A verified storage object is the
source of truth for availability. The synced `uploadedAt` field is a hint.

## Share outside a space

To give a file to someone who is not a member, or to the public, call
`createOfflineFileDownload` on the server. **It checks no access.** Decide
first whether the caller may have the file, and never expose it as an endpoint
that takes any space and file ID.

```dart
final download = await createOfflineFileDownload(
  session,
  space,
  fileId,
  expiresIn: const Duration(days: 1),
);
```

`expiresIn` defaults to `linkDuration`. The storage may limit it: S3 accepts at
most 7 days. Anyone with `download.url` can use it until then, and it cannot be
revoked. It throws `OfflineFilesException` with `notAvailable` if the file is
not confirmed or retired, or the space is deleted.

For a share that lasts longer or can be revoked, keep a table of tokens in the
application. Give out a URL of your own server, check the token on each visit
and redirect to a fresh, short link. If you use cleanup, return the shared file
IDs from `references` too, or their files can be deleted.

By default the file is served as `application/octet-stream` and without a name.
Two optional parameters change that for one link:

* `contentType`, such as `image/jpeg`, lets a browser show the file. The type in
  the file's row is only what the uploader claims. Pass only types that are safe
  to show. HTML and SVG can run scripts on the domain that serves them, with
  database storage that of your API.
* `downloadFileName` makes a browser save the file under that name, also with a
  `contentType`.

## Retention and quota

Schedule `maintainOfflineFiles(session)` daily to settle expired reservations.
It keeps confirmed objects by default, even after the last known reference
disappears. Those bytes still count against quota.

For reference tracking, supply `references` in `OfflineFilesConfig`. The
callback now takes a third argument, the transaction holding the space
write lock. Use it for every query and remove any nested transaction.
Include every source of live file IDs, including serialized references.
Throw if the lookup cannot finish. An empty set means nothing is referenced.

```dart
Future<Set<UuidValue>> fileReferences(Session session, UuidValue space, Transaction tx) async {
  final rows = await Attachment.db.find(session, where: (t) => t.spaceEquals(space), transaction: tx);
  return {for (final row in rows) row.fileId};
}
```

Maintenance marks unreferenced files and clears the mark when it sees a
reference again. Only applications that can repair late offline edits should
also call the following from a trusted server job for each live space.

```dart
final released = await deleteUnreferencedOfflineFiles(
  session,
  space,
  gracePeriod: const Duration(days: 30),
);
```

The example uses 30 days. Choose a positive period for your application.
The call returns the number of files whose quota it released. A file ID is
permanently retired before storage deletion. Maintenance retries interrupted
deletions. Review [offline recovery](../../docs/offline-files/transfer-protocol.md#retention-and-deletion)
before enabling cleanup.

Maintenance leaves deleted spaces alone. After deleting one, call
`deleteOfflineFiles(session, space)` to remove its objects, reservations and
storage bytes. It returns false while an upload link may still be valid.
Call it again later until it returns true.
