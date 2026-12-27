# Serverpod Offline Files

Lets a native Dart or Flutter app attach files to rows synchronized by
`serverpod_offline_sync`, also without a connection. The rows carry the
metadata, and the bytes travel separately through private
[Serverpod](https://serverpod.dev) storage.

This is a community module, not part of Serverpod. It is an alpha for Serverpod
4.2.0, and breaking changes are to be expected.

| | |
| --- | --- |
| [`serverpod_offline_files_client`](packages/serverpod_offline_files_client/README.md) | The app's part |
| [`serverpod_offline_files_server`](packages/serverpod_offline_files_server/README.md) | The server's part |
| [Attachment demo](examples/offline_files/README.md) | Two devices of one account, with a server and app of its own |

## Install

The packages are not on pub.dev. Depend on them through Git, both at the same
release, the server's in the server and the client's in the generated client and
the app:

```yaml
dependencies:
  serverpod_offline_files_server:
    git:
      url: https://github.com/vchrisb/serverpod_offline_files.git
      path: packages/serverpod_offline_files_server
      ref: v0.1.0
```

Then follow the setup of the [server](packages/serverpod_offline_files_server/README.md#setup)
and the [client](packages/serverpod_offline_files_client/README.md#open-a-store).

### Agent skills

Both packages ship [skills](https://pub.dev/packages/skills) that teach a coding agent to use them. In your project, run
`dart run skills@ get`. They build on `serverpod-offline-sync`, which comes with Serverpod.

* [Client](packages/serverpod_offline_files_client/skills/serverpod-offline-files-client-usage/SKILL.md)
* [Server](packages/serverpod_offline_files_server/skills/serverpod-offline-files-server-usage/SKILL.md)

## Docs

* [Product overview](docs/offline-files/overview.md) follows an attachment from one device to another.
* [Transfer protocol](docs/offline-files/transfer-protocol.md) explains the endpoint calls, verification,
  permissions and recovery after an interruption.
* [Compatibility](docs/offline-files/compatibility.md) lists storage backends and how to verify the minimum Dart SDK.
* [Benchmarks](docs/offline-files/benchmarks.md) measure the module, and tell whether a change made it slower.

## Development

It needs Flutter and the Serverpod CLI in the version of the packages,
`dart pub global activate serverpod_cli 4.2.0`.

```sh
dart tool/bootstrap.dart    # gets the packages, generates code and makes local passwords
dart format .               # page width 120
flutter analyze
dart tool/test.dart         # with an embedded PostgreSQL
```

`git config core.hooksPath .githooks` runs the checks before each commit.
[AGENTS.md](AGENTS.md) has the rules for working on it.

## License

[BSD 3-Clause](LICENSE)
