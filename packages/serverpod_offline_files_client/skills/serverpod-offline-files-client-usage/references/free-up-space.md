# Freeing up space on a device

Reference for the [Serverpod Offline Files client](../SKILL.md) skill.

The store never removes files by itself, also not those whose attachment was deleted. `files.localFiles` has the ids of all files that take up space, and `files.evict(ids)` removes those that need not be there. Remove what nothing refers to any more, after a sync:

```dart
final attachments = await Attachment.db.find(session, where: (t) => t.spaceEquals(files.space));
final used = {for (final attachment in attachments) attachment.fileId};
final removed = await files.evict(files.localFiles.difference(used));
```

- `spaceEquals` comes from `package:serverpod_offline_sync_client/serverpod_offline_sync_client.dart`. Without it, `find` returns the rows of all of the user's spaces.
- Collect the ids from **every** model that refers to files.
- **Never delete files in the directory yourself.** `evict` keeps what may be the only copy: files still to be uploaded, and those the server does not have. It returns the ids it removed, which can be fewer.
- It asks the server, so it needs a connection. If that fails, it throws and removes nothing. Only files whose `OfflineFile` row is gone need no connection.
- Rows and the copies of other devices stay. An evicted file is not downloaded by itself any more, but `read` fetches it again.

To also remove files that were not opened for long, record in the app when the user opens each one. The module does not know, as it cannot tell opening a file from reading it for a thumbnail. Keep these times on the device, not in a synced row.

If the server deletes unreferenced files and the app repairs late offline edits, make these repairs before evicting. The local copy may be the last one.
