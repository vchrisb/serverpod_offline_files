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

## Access and lifecycle

The generated endpoint delegates to `session.offlineFiles`. The authenticated
user's personal space is the default. Pass `space: spaceUuid` for a shared
space. Downloads and confirmation queries require membership. Creating and
confirming uploads require write access. A verified storage object is the
source of truth for availability. The synced `uploadedAt` field is a hint.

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
