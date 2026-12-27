# Sharing a file outside its space

Reference for the [Serverpod Offline Files server](../SKILL.md) skill.

To share with other users of the app, make them members of the space. For someone who is not a member, or for the public, create a link on the server:

```dart
final download = await createOfflineFileDownload(
  session,
  space,
  fileId,
  expiresIn: const Duration(days: 1),
  contentType: 'image/jpeg',
  downloadFileName: 'photo.jpg',
);
return download.url;
```

- **It checks no access.** Decide first whether the caller may have the file. Never expose it as an endpoint that takes any space and file id. Take both from a row that the caller may read.
- `expiresIn` defaults to `linkDuration`. S3 accepts at most 7 days. Anyone with the link can use it until then, and **it cannot be revoked**.
- `contentType` lets a browser show the file. Without it, it is served as `application/octet-stream`. Choose the type from a list of safe ones. **Never pass on `OfflineFile.contentType` unchecked, and never allow HTML or SVG**, which can run scripts on your domain.
- `downloadFileName` makes a browser save the file under that name.
- It throws `OfflineFilesException` with `notAvailable` if the file is not confirmed or was deleted, or the space is deleted.

For a share that lasts longer or can be revoked, keep a table of tokens in the app. Give out a URL of your own server, check the token on each visit, and redirect to a fresh, short link. If unreferenced files are deleted, return the shared ids from `references` too, see [retention.md](retention.md#track-references).
