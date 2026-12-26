# Serverpod Offline Files compatibility

Serverpod **4.2.0** is the minimum and the version verified here. Keep the CLI,
generated client, server and Offline Sync packages on the same release. The
workspace pins that release. Rerun these checks when upgrading.

## Private storage

A fresh upload link for a path that already holds bytes must leave them intact.
Even after confirmation, a device may still hold a valid link. The server
requests an exact content length and `preventOverwrite: true`, then reads the
object back to check its size and SHA-256. A digest check alone cannot prevent
a later replacement. See the [transfer protocol](transfer-protocol.md).

| Storage with Serverpod 4.2.0 | Evidence |
| --- | --- |
| Default private database storage | Passed the device integration suite with embedded PostgreSQL |
| RustFS 1.1.0, path-style S3 API | Passed the same suite with `S3CompatCloudStorage` and `PresignedPutUploadStrategy` |
| `S3CloudStorage` and `GoogleCloudStorage` using multipart POST | Incompatible. Serverpod's multipart strategy rejects overwrite protection |
| Cloudflare R2 and native Google Cloud Storage | Source review only. R2 uses conditional PUT and `NativeGoogleCloudStorage` signs a generation precondition. Neither service was tested |

The S3 adapter is a test dependency. An application using it must register its
own private bucket before startup. Match its storage ID to
`OfflineFilesConfig.storageId`. Require the service to enforce the signed
`If-None-Match: *` and `Content-Length` headers. The RustFS result applies to
the tested service and configuration. Repeat the suite for other S3 implementations.

## Upstream dependencies and follow-ups

Offline Files works on Serverpod 4.2.0 without these changes. Revisit each
workaround when the pinned Serverpod release includes the corresponding change.

### [#5969](https://github.com/serverpod/serverpod/pull/5969) — Upload failures and hangs

On 4.2.0, `FileUploader` returns a boolean and a binary upload can hang if
the server is unreachable. The client limits how long it waits based on file
size, retries with backoff and relies on `confirmUpload` to verify the bytes.

Use the structured upload result to distinguish network failures from storage
rejections. Test an unreachable server and a lost upload response before
revisiting the timeout. Keep server confirmation authoritative.

### [#6175](https://github.com/serverpod/serverpod/issues/6175) — Presigned PUT for S3

The standard `S3CloudStorage` adapter uses multipart POST. For conditional
writes, configure `S3CompatCloudStorage` with `PresignedPutUploadStrategy`
as in the RustFS tests.

When the standard adapter allows strategy selection, test presigned PUT
against AWS S3 before recommending it. Verify that reusing a valid upload
link cannot replace confirmed bytes. Keep `preventOverwrite: true`.

### [#6170](https://github.com/serverpod/serverpod/pull/6170) — Upload progress

Apps can observe pending file counts through `statusChanges`. The client
uses `uploadByteData`, which may report progress only once even with the
proposed callback.

Evaluate chunked input to `FileUploader.upload` for byte-level progress on
large files. Keep the file pending until the server confirms it, even when
the callback has counted every byte.

### `relic_native` 2.1.1 — HTTP adapter under load

**Running at scale needs `relic_native` 2.1.1.** Serverpod 4.2.0 pins 2.0.0,
whose event loop can hold up every answer of the database by up to 1 ms. One
server then manages about 118 uploads per second instead of 361, and calls time
out with somewhat more than 1000 devices at once. See the
[measurements](benchmarks.md#many-devices-at-once). The changelog has the fix in
2.0.1 already, but only 2.1.1 was tested here.

Update once a Serverpod release includes it, and repeat the measurements.

## Reproduce the storage checks

After [bootstrap](../../README.md#development), run the tests from
`tests/serverpod_offline_files/serverpod_offline_files_test_server`.
With no environment override, `dart test test/integration/files_test.dart`
uses database storage. CI also runs them with RustFS, in the job `s3` of
[`check.yml`](../../.github/workflows/check.yml).

For RustFS, start a disposable instance in another terminal. Keep these
test credentials on loopback. The suite leaves objects in the bucket.

```sh
data=$(mktemp -d)
RUSTFS_CONSOLE_ENABLE=false rustfs server --address 127.0.0.1:19841 \
  --access-key localtest --secret-key localtestonly "$data"
```

Create the private test bucket once, then run the same tests.

```sh
curl -fsS --aws-sigv4 aws:amz:us-east-1:s3 -u localtest:localtestonly \
  -X PUT http://127.0.0.1:19841/offline-files
OFFLINE_FILES_S3_PORT=19841 dart test test/integration/files_test.dart
```

The [test server](../../tests/serverpod_offline_files/serverpod_offline_files_test_server/test/support/test_server.dart)
uses a separate PostgreSQL directory for metadata. The tests check the
download host's port and bucket path, reject unsigned and expired reads,
retry incomplete transfers, attempt to overwrite a confirmed object and
exercise space deletion. Stop RustFS and discard its temporary volume afterwards.

## Dart SDK

The reusable packages require **Dart 3.12.2** or later within Dart 3, matching
Serverpod Offline Sync 4.2.0. The native client uses `dart:io`. The demo and
integration project still require Dart 3.14. Both storage runs used Dart 3.14.4.

To check the minimum SDK independently, bootstrap with the workspace toolchain
first. From the repository root, copy the two packages with their generated
code into an empty directory outside this workspace. Use Dart 3.12.2 for the
following commands.

```sh
check=$(mktemp -d)
for pkg in packages/serverpod_offline_files_{client,server}; do
  mkdir -p "$check/$pkg"
  cp -R "$pkg"/{pubspec.yaml,analysis_options.yaml,lib,test} "$check/$pkg/"
done
cd "$check"
cat > pubspec.yaml <<'YAML'
name: offline_files_checks
publish_to: none
environment:
  sdk: ^3.12.2
workspace:
  - packages/serverpod_offline_files_client
  - packages/serverpod_offline_files_server
YAML
dart pub get
dart analyze --fatal-infos packages
(cd packages/serverpod_offline_files_client && dart test)
```
