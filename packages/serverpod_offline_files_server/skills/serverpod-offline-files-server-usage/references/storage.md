# Storage

Reference for the [Serverpod Offline Files server](../SKILL.md) skill.

## What the storage must do

The storage must be private, and support direct uploads, verification, temporary download links and **`preventOverwrite` for direct uploads**. Otherwise a link that is still valid could replace a file after it was verified. The module never retries without this protection.

| Storage of Serverpod 4.2.0 | |
| --- | --- |
| Default `private` storage in the database | Works, tested |
| `S3CompatCloudStorage` with `PresignedPutUploadStrategy` | Works, tested with RustFS |
| `S3CloudStorage`, `GoogleCloudStorage` | **Do not work.** Their multipart POST cannot prevent overwrites |
| Cloudflare R2, `NativeGoogleCloudStorage` | Should work according to their source, not tested |

An S3 service must enforce the signed `If-None-Match: *` and `Content-Length` headers. The module cannot detect one that ignores them. Test yours: upload twice through the same link, and check that the second upload is refused.

## S3

Add `serverpod_cloud_storage_s3_compat` in the version of Serverpod. Register the storage before `pod.start()`, with the id that `OfflineFilesConfig.storageId` names:

```dart
pod.addCloudStorage(
  S3CompatCloudStorage(
    storageId: 'offline-files',
    accessKey: pod.getPassword('offlineFilesAccessKey')!,
    secretKey: pod.getPassword('offlineFilesSecretKey')!,
    bucket: 'offline-files',
    region: 'us-east-1',
    public: false,
    endpoints: CustomEndpointConfig(baseUri: Uri.parse('https://s3.example.com/')),
    uploadStrategy: PresignedPutUploadStrategy(),
  ),
);
pod.configureOfflineFiles(const OfflineFilesConfig(storageId: 'offline-files'));
```

The devices use the links directly, so they must reach the endpoint. Changing the storage of a running server does not move the files it has.

## Uploads stay pending

1. Look for the storage's error in the server log. One about `preventOverwrite` means that the storage or its upload strategy does not support it.
2. Without an error, check that the device can reach the host in the link: the `publicHost` of the API server with database storage, otherwise the S3 endpoint.
3. `status.problem` on the device has the module's own refusals, such as `quotaExceeded`.

## Many devices

For more than about 1000 devices at once, the server needs `relic_native` 2.1.1, which Serverpod 4.2.0 does not have.
