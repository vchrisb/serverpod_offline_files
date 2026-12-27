# Serverpod Offline Files transfer protocol

This describes the [module](overview.md) on Serverpod 4.2.0. A file belongs
to one space. The pair `(space UUID, file UUID)` identifies one immutable
sequence of bytes. The client generates a UUIDv7 for each new file. The
server derives the storage path `<space UUID>/<file UUID>` from these IDs.

[Records](#what-each-record-establishes) · [Sequence](#a-successful-transfer) ·
[Calls](#endpoint-contract) · [Local recovery](#local-commit-and-recovery) ·
[Upload](#upload-and-confirmation) · [Download](#download-and-read) ·
[Permissions](#scheduling-and-access-changes) · [Failures](#failures-and-status) ·
[Deletion](#retention-and-deletion)

## What each record establishes

| Record | Who writes it | What it establishes |
| --- | --- | --- |
| `OfflineFile` in `offline_files_file` | Sync participants | Expected `byteSize`, lowercase hexadecimal `sha256` and declared `contentType`. Clients can write `uploadedAt`, so it only hints at availability |
| `OfflineFileReservation` in `offline_files_reservation` | Server | Space and file IDs, expected size and digest, and the time reserved quota expires |
| `OfflineFileObject` in `offline_files_object` | Server | The server verified this path, size and digest at `verifiedAt`. `unreferencedSince` tracks missing references. `deletionStartedAt` retires the ID and `deletedAt` releases quota |
| File and markers in a dedicated directory | One client store | Which bytes this device has and which still need confirmation |

Only the first row participates in row sync. The two server records each
have a unique index on the ID pair. **The server requires an active, committed object record
before it will issue a download to a member.** A reservation, storage upload
response or synced timestamp alone cannot do that. Confirmation records a
past verification. Storage can still lose the bytes later.

## A successful transfer

The diagram shows a first upload followed by an eager download. Row sync
and byte transfer run independently. A client may attempt the upload before
the metadata arrives and retry later.

```mermaid
sequenceDiagram
    participant A as Writer
    participant S as Serverpod
    participant B as Private storage
    participant R as Reader
    A->>A: Stage bytes and commit metadata with the reference
    A->>S: Sync rows
    S-->>R: Sync reference and file metadata
    A->>S: createUpload(fileId, space)
    S-->>A: Temporary upload description
    A->>B: Upload bytes
    A->>S: confirmUpload(fileId, space)
    S->>B: Verify, stat and retrieve
    B-->>S: Stored bytes
    S->>S: Check digest and commit confirmation
    S-->>A: Success
    S-->>R: Sync uploadedAt
    R->>S: createDownload(fileId, space)
    S-->>R: Temporary URL, size and digest
    R->>B: GET
    B-->>R: Byte stream
    R->>R: Check length and digest, then rename
```

## Endpoint contract

All four calls require login. The [endpoint](../../packages/serverpod_offline_files_server/lib/src/endpoints/offline_files_endpoint.dart)
delegates to `session.offlineFiles`. Each call accepts a named optional
`space` UUID. Omitting it selects the authenticated user's personal space.
The server checks the current role through `session.offlineSync.spaces`.
The client supplies UUIDs and the server chooses the configured private
storage, whose default ID is `private`.

| Call | Minimum access | Successful result |
| --- | --- | --- |
| `createUpload(fileId)` | Write | `OfflineFileUpload` with an encoded `description` for `FileUploader`, or a null description if already confirmed |
| `confirmUpload(fileId)` | Write | `void` once the object is confirmed, including a repeated confirmation |
| `createDownload(fileId)` | Read | `OfflineFileDownload` with a temporary `url`, `byteSize` and `sha256` from the object |
| `confirmed(fileIds)` | Read | The subset of the supplied UUIDs with object records in this space. The client batches sets of at most 500 |

Trusted server code can also call `createOfflineFileDownload(session, space, fileId)`.
It returns what `createDownload` does, without checking membership, and takes the
lifetime of the link as `expiresIn`. `contentType` and `downloadFileName` set the
response headers of that link. No endpoint of the module exposes it. See
[sharing outside a space](../../packages/serverpod_offline_files_server/README.md#share-outside-a-space).

## Local commit and recovery

The [file store](../../packages/serverpod_offline_files_client/lib/src/files/file_store.dart)
and SQLite commit separately. The client reconstructs work from files,
markers, synced rows and server confirmations after a restart. Before scanning
the directory, the store takes an exclusive SQLite lock on a dedicated
`.offline-files.lock` file. Another open fails with `StateError` before it
can remove staged files. Closing the store or exiting the process releases
the lock. The empty lock file can remain in the directory.

1. `stage` hashes the bytes, creates an empty `<id>.added` marker, writes and
   flushes `<id>.<counter>.part`, then renames it to `<id>`.
2. `insert` writes the metadata. `add` combines these two steps. Use the same
   space transaction for the application reference and metadata. Let errors
   roll back both rows. After rollback, `discard` can remove staged files.
3. When upload work starts, the client renames `.added` to `.pending`.
   Clearing `.pending` leaves the bytes available offline.

| Found on open | Recovery |
| --- | --- |
| A `.part` file | Remove the incomplete write |
| `.added` with a visible row or tombstone in the same space | Promote to `.pending`. A hidden row proves commitment but does not schedule an upload |
| `.added` with no row, even when including hidden rows | Discard the staged copy and marker as an uncommitted add |
| `.evicted` | Leave the file to explicit reads. Remove the marker if the bytes are there or no row is visible |
| `.pending` without a visible row | Preserve the copy and marker even if access was revoked |
| Stored bytes with a visible row | Ask `confirmed` about the ID. On confirmation check the length, and the digest of a pending copy, then clear pending state or download a wrong or missing copy again. Otherwise mark the copy pending |

Recovery and explicit `discard` check hidden rows before deleting staged bytes.
If membership was revoked, cleanup waits until access returns.
Use a separate directory for each user and space. Opening the wrong directory
can make a valid staged file look like a rolled-back add.

## Upload and confirmation

The [server implementation](../../packages/serverpod_offline_files_server/lib/src/business/offline_files.dart)
uses `transactionForUser` to serialize quota decisions in a space and
`spaceEquals` to restrict metadata reads to it.

1. **Reserve.** If the object exists, return a null description and skip the
   upload. Otherwise require a synced row, a nonnegative size within the
   file limit and exactly 64 lowercase hexadecimal digest characters. The
   content type is supplied by the client. Verification checks bytes against
   the declared length and digest and makes no claim about the file format.
2. **Check quota.** Add confirmed bytes, unexpired reservations for other
   files in the space and the proposed size. Reject totals above the space
   limit. Upsert the reservation by ID pair, so a retry counts once. The
   default reservation lasts one hour. It must outlast the upload link.
3. **Transfer.** After commit, issue a fresh description with exact content
   length, matching maximum size and `preventOverwrite: true`. If the storage
   does not support that, its error ends the call and no link is issued. Upload and
   download links default to ten minutes. If signing took too long for the
   full link lifetime to fit in the reservation, return `notReserved`
   without handing out the link. Use the latest description.
   The client calls `confirmUpload` after the uploader returns, regardless
   of its boolean result.
4. **Verify.** A repeat call for a confirmed object succeeds and fills in a
   missing timestamp on a visible row. Otherwise require a live reservation.
   Outside the transaction, call `verifyUpload`, check `statFile` and hash
   the retrieved bytes against the reservation. Database storage can return
   false after an earlier verification succeeded and the server crashed
   before commit. Inspect the bytes even in that case.
5. **Commit.** Lock the space again, check for a concurrent confirmation,
   and recheck quota because the reservation may have expired. In one
   transaction check that the same reservation is still there, insert the object, remove the reservation and set
   `uploadedAt` to `verifiedAt` if the row still exists and the field is null.
   On a mismatch, recheck under the lock and delete only a still-mismatched,
   unconfirmed upload. A space deleted during the verification is not
   recreated.

If a response is lost, the client can start again at `createUpload`. A
committed confirmation takes the short path. If only storage received the
bytes, a retry can reach verification again. Two devices may attempt the
same transfer. Only one object record counts toward quota.

## Download and read

A local read returns cached bytes without hashing them again. It compares
their length with the synced row. A copy known to be wrong counts as missing
and is downloaded again. If bytes are missing, concurrent reads of the same ID share one request. A direct read
can request a download before `uploadedAt` syncs. Eager downloads wait for
that hint. With `eagerDownloads: false`, only explicit reads fetch bytes,
apart from unconfirmed files whose local copy got lost.

`evict` removes local copies on request. It keeps unconfirmed files and those being
transferred or read, and asks `confirmed` about all others that have a visible row. It then
removes the bytes and leaves an empty `<id>.evicted` marker, which excludes the
file from eager downloads until a read has fetched it again.

The client requests a temporary URL, requires HTTP 200 and hashes the stream
while writing a temporary file. It uses the synced row's size and digest
when present, otherwise the download response's values. It stops on excess
length and requires the exact length and digest at end of stream. Only then
does it flush and rename the file. A failed transfer leaves no partial file
at the final path. A retry starts at byte zero.

## Scheduling and access changes

[The client](../../packages/serverpod_offline_files_client/lib/src/files/offline_files.dart)
runs up to three transfers per store by default, one per file. Requested
reads come first, then eligible uploads, then eager downloads by descending
file UUID. Among uploads and among eager downloads, files that failed less often
come first. A requested read can bypass a retry delay.

* `client.offlineFiles.syncOnce(session)` refreshes all open stores on that
  client and session after a successful row exchange, including an empty one.
* `syncContinuously` retries at startup. After forwarding each merge callback, it
  retries in the affected space only what waits for a connection or for a missing
  row on the server. Other failures keep their delay. The application owns the subscription
  and reconnects it. Neither method waits for all file transfers to finish.
* Stores watch file rows and shared membership. A downgrade stops new
  uploads and can leave an in-flight upload for maintenance. Revocation
  interrupts waiting reads and blocks access through the store once observed.
  Local bytes remain. An already issued link may remain valid until expiry.
* Readers retain pending copies and check for confirmation again as sync
  progresses. A write grant lets them resume recovery. `wake()` explicitly
  refreshes rows and permissions and clears retry delays.

## Failures and status

The [protocol errors](../../packages/serverpod_offline_files_server/lib/src/models/offline_files_problem.spy.yaml)
arrive as `OfflineFilesException.problem`. A failed requested download
surfaces as `FileNotAvailableException`. A shared read can also fail directly
with `accessDenied`.

| Problem | Meaning and response |
| --- | --- |
| `notSynchronized` | The server lacks this space's file row. Sync the metadata and retry |
| `notReserved` | The reservation is absent, expired or too close to expiry. Request another upload |
| `notUploaded` | Verification found no bytes. Retry the upload |
| `damaged` | Verification detected a mismatch. Check the local source before sending it again |
| `notAvailable` | The file is unconfirmed, retired or missing from storage. Preserve the reference and investigate before repairing it |
| `accessDenied` | Check membership and write access. Sync the current grants |
| `invalid` | Correct invalid size or digest metadata |
| `tooLarge` | Check the file limit or split a confirmation query exceeding 500 IDs |
| `quotaExceeded` | The space lacks capacity. Check reservations and retained objects |

A connection or authentication failure pauses automatic transfers together.
File-specific failures, including an HTTP error from the storage on download,
delay that file. If the device has no room for a download, all
automatic downloads wait, while uploads and requested reads go on. Backoff starts with a two-second
ceiling, doubles up to five minutes and uses jitter between half and all of
the ceiling. The [default transport](../../packages/serverpod_offline_files_client/lib/src/files/offline_files_transport.dart)
allows 30 seconds for ordinary calls and download inactivity, 60 seconds for
confirmation and 30 seconds plus one second per full 16 KiB for uploads.
Closing a store stops local work. An upload already sent may finish remotely.

Read [`OfflineFilesStatus`](../../packages/serverpod_offline_files_client/lib/src/files/offline_files_status.dart)
as a snapshot of local work. `isDone` requires zero `uploads`, `blockedUploads`
and automatic `downloads`, and an empty `lost` set. A pending source that is
missing or known to be corrupt needs attention, unless the server gets the
file from another device. After a revocation, `blockedUploads` includes staged
files whose rows may not be committed. `problem` reports a refusal
affecting an eligible upload. `elsewhere` counts rows awaiting bytes from
another device and does not prevent `isDone`. An on-demand store can be
done with an empty cache. Before clearing local data, account for unsynced
rows and unconfirmed copies as well as work still being discovered at startup.

## Retention and deletion

Schedule [`maintainOfflineFiles(session)`](../../packages/serverpod_offline_files_server/lib/src/business/offline_files_maintenance.dart)
daily. It tries to confirm expired reservations. If verification or quota
prevents confirmation, it rechecks the reservation under lock before clearing
an expired attempt and its unconfirmed bytes. Unexpected storage errors are
logged for a later run. A renewed reservation survives cleanup.

**Default policy.** Confirmed files remain in storage and count against quota.
With a `references` callback, maintenance records the first observation of a
missing reference and clears the mark whenever it sees a live reference.
It skips deleted spaces. The callback must use the supplied transaction
and return every live file ID in the space. An incomplete result can cause
data loss. A thrown error rolls back the decision.

**Opt-in cleanup.** A server job can call
`deleteUnreferencedOfflineFiles(session, space, gracePeriod: ...)` for a live
space with a configured lookup. Each call checks references again under the
space write lock. It starts the clock for newly unreferenced files. Only a
previous mark older than or equal to the positive grace period qualifies,
and the upload link lifetime must have elapsed since verification. The
server observes references at each scan. It cannot see unsynced edits or
references added and removed between scans.

1. In one transaction, tombstone the synced file row and set
   `deletionStartedAt`. This decision is irreversible. The server stops
   reporting the file as confirmed and refuses new transfers under that ID.
   A device that asks to upload it again keeps its copy, but no longer counts
   it as pending.
2. After commit, delete the storage object. Set `deletedAt` only after
   deletion succeeds or storage reports the object missing. Until then,
   the bytes still count toward quota. A later cleanup call or ordinary
   maintenance retries interrupted deletions. The server keeps a record
   of retired IDs to prevent reuse.
3. **Late offline edits.** A device may still hold a reference after the
   grace period. Row sync leaves cached bytes intact. If a copy survives,
   register the bytes under a new ID and replace every affected reference
   atomically with the metadata insert. If no copy is available, keep the
   reference and report the missing file. The module cannot rewrite
   application data. Leave cleanup disabled until the app handles both cases.

For a **deleted space**, stop new writes and coordinate with running jobs. If the
space is personal, also stop row sync for its user, which creates a missing space.
The calls and jobs of this module never do. They lock the space while they change
it, so a deletion waits for them. That takes a second database connection, so the
module runs at most `(maxConnectionCount - 1) ~/ 2` such changes at once, and one
per space. With fewer than 3 connections it only checks the space before. A
deletion that waits in a transaction which also wrote in the space can hold up a
call or job for a minute, which then fails and can be retried.
[`deleteOfflineFiles(session, space)`](../../packages/serverpod_offline_files_server/lib/src/business/offline_files_deletion.dart)
rejects a space that still exists. It deletes stored bytes and retains
records for recent confirmations until `verifiedAt + linkDuration` and for
reservations until `expiresAt`. Repeat while it returns false so a later
pass also removes late uploads. This server operation cannot erase copies
on disconnected devices.

The [standalone integration suite](../../tests/serverpod_offline_files/serverpod_offline_files_test_server/test/integration/files_test.dart)
exercises lost responses, interrupted verification, concurrent confirmations,
damaged downloads, quota races, role changes and deletion with late arrivals.
