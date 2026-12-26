# Serverpod Offline Files benchmarks

The benchmarks measure the [module](overview.md) with several devices and a
server on one computer. They live in the
[standalone test project](../../tests/serverpod_offline_files/serverpod_offline_files_test_server/benchmark/main.dart),
need no application and start an embedded PostgreSQL with an empty database,
which they remove at the end.

## Check a change

Measure before and after the change on the same computer, with nothing else
running. `.dart_tool` is ignored by Git, so the report survives switching
branches.

```sh
cd tests/serverpod_offline_files/serverpod_offline_files_test_server
dart run benchmark/main.dart --save=.dart_tool/benchmark/before.json
# Make the change, or switch to its branch.
dart run benchmark/main.dart --compare=.dart_tool/benchmark/before.json
```

The second run exits with 1 if a scenario got worse. That is either of

* **slower**: the median is more than 25% above the earlier one, and even the
  fastest sample is above the earlier median. Change the limit with
  `--tolerance=0.1`
* **more calls**: the client called its transport more often. The number is
  exact and the same on every computer

`--only=receive` limits the run to scenarios with that text in their name,
and `--samples` changes how often each is measured. A report from another
platform, number of processors or load is refused. Reports are not committed,
as times from one computer say nothing about another.

## In the tests

`dart test` runs every scenario once with a few small files and checks the
exact number of calls, in
[`scenarios_test.dart`](../../tests/serverpod_offline_files/serverpod_offline_files_test_server/test/benchmark/scenarios_test.dart).
CI therefore fails if a transfer needs another round trip. It does not
check times, which vary too much on shared runners.

After adding a scenario to
[`scenarios.dart`](../../tests/serverpod_offline_files/serverpod_offline_files_test_server/benchmark/src/scenarios.dart),
add its calls to that test.

## Scenarios

"Full" means 2000 files. Small files have 20 KiB, large ones 5 MiB. Each
scenario runs once to warm up and then seven times. Rows are synchronized
before the clock starts, so the times cover the files alone.

Medians on an Apple M6 with 12 processors, macOS and Dart 3.14.4, in December 2026:

| Scenario | What is measured | Median |
| --- | --- | --- |
| add to a full store | Adding 20 small files until the status counts them | 27 ms |
| read from a full store | Reading 20 large files from the device | 22 ms |
| open a full store | `open` | 9 ms |
| wake a full store | 20 calls of `wake`, as after row sync | 105 ms |
| evict a full store | `evict` for all 2000 files, from a new device each time | 193 ms |
| send many files, device only | Scheduling and storing 2000 uploads, with a transport that answers at once | 259 ms |
| receive many files, device only | The same for 2000 downloads | 184 ms |
| send small files | 200 uploads until confirmed | 2.1 s |
| send large files | 10 uploads until confirmed | 1.9 s |
| receive small files | 200 downloads | 0.7 s |
| receive large files | 10 downloads | 0.35 s |
| send to a full space | 20 small uploads, each checked against the quota | 199 ms |
| ask what a full space has | `confirmed` for 2000 files | 21 ms |
| maintain a full space | `maintainOfflineFiles` with 1000 files to mark | 26 ms |

Three more runs of the same code stayed within 13% of these.

## What they leave out

* **Many clients.** One device is timed at a time, with up to three transfers at
  once. This says nothing about a server under load
* **The network.** There is no latency, so compare the number of calls for
  slow connections
* **Real devices and storage.** The bytes are in PostgreSQL, through Serverpod's
  database storage
* **Memory.** The devices and the server share one process
* **Row sync**, which belongs to `serverpod_offline_sync`
