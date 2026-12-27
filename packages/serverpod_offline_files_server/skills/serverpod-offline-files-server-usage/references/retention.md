# Retention and deletion

Reference for the [Serverpod Offline Files server](../SKILL.md) skill.

## Track references

The app's own rows refer to files, so only the app knows which are in use. Supply `references` in `OfflineFilesConfig`:

```dart
import 'package:serverpod_offline_sync_server/serverpod_offline_sync_server.dart' show SpaceUuidFilter;

Future<Set<UuidValue>> fileReferences(Session session, UuidValue space, Transaction transaction) async {
  final rows = await Attachment.db.find(session, where: (t) => t.spaceEquals(space), transaction: transaction);
  return {for (final row in rows) row.fileId};
}
```

- **Return the ids from every source**: all models with a file id, ids inside serialized fields, and share links of your own. A missing one can delete a file that is in use.
- **Throw if the lookup cannot finish.** An empty set means that nothing is in use.
- Pass `transaction` to every query, and start no other transaction.
- When a model with a file id is added, extend this function in the same change.

With it, `maintainOfflineFiles` marks files without a reference, and clears the mark when it sees one again. It still deletes nothing.

## Delete unreferenced files

**Off by default, and cannot be undone.** The server cannot see edits that a device has not synchronized. A device that was offline for longer than the grace period can still refer to a deleted file. Enable this only if the app handles that:

- If a device still has the bytes, it adds them as a new file and updates every reference, in one transaction.
- If no copy is left, it keeps the reference and reports the file as missing.

Then call it from a trusted job, for each live space:

```dart
final released = await deleteUnreferencedOfflineFiles(session, space, gracePeriod: const Duration(days: 30));
```

The grace period counts from the first run of maintenance or cleanup that saw no reference, not from the user's deletion. The call returns how many files it released from the quota. It throws `StateError` without `references`, or if the space does not exist.

## After deleting a space

Maintenance leaves deleted spaces alone. Once the space is deleted, delete its files:

```dart
final isDone = await deleteOfflineFiles(session, space);
```

- It returns `false` while an upload link may still be valid. **Call it again later until it returns `true`**, for example from a future call.
- It throws `StateError` if the space still exists.
- For a personal space, first stop row sync for its user, as that creates a missing space again.
- Copies on devices stay.
