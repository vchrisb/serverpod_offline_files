# Attachment demo

Shows [Serverpod Offline Files](../../docs/offline-files/overview.md) with two
devices of one account next to each other. Each has its own database and files,
and they only meet through the server.

| Package | |
| --- | --- |
| [`attachment_demo_server`](attachment_demo_server) | One table, `Attachment`, whose rows refer to files |
| [`attachment_demo_client`](attachment_demo_client) | The client generated from it |
| [`attachment_demo_flutter`](attachment_demo_flutter) | The app, for macOS |

## Run it

It needs the Serverpod CLI 4.2.0. In this repository `dart tool/bootstrap.dart`
does the setup, which is `serverpod generate` in the server's package and a
`config/passwords.yaml` with a `database` password for `development`. Then start
the server, and the app in another terminal:

```sh
(cd examples/offline_files/attachment_demo_server && serverpod start)
(cd examples/offline_files/attachment_demo_flutter && flutter run -d macos)
```

The server uses port 8180. For another address, give the app
`--dart-define=SERVER_URL=http://localhost:9000/`. For another platform, first run
`flutter create --platforms=<platform> --project-name attachment_demo .` in the
app's package.

## Try it

* **Add offline.** Switch the phone off and add an image. It opens at once, and
  is "Only on this device". Quit and restart the app: it is still there. After a
  restart both devices are switched on, so it is then uploaded.
* **Download when opened.** The phone downloads every file, the tablet only
  those that are opened. An image from the phone is "On the server" on the
  tablet until you click it. With the tablet off, it cannot be opened the
  first time, and afterwards it can.
* **Delete.** The attachment disappears from both devices. Its bytes stay, as a
  device that is offline may still refer to them. The server marks them as
  unreferenced at night.
* **Free up space.** Removes files from one device: those of deleted attachments,
  and those not opened there for 30 days. A file never opened counts from when it
  arrived. Files that the server does not have stay, so this needs a connection.
  An attachment whose file was removed is "On the server" again until you click it.
  To try it without waiting, give the app `--dart-define=UNOPENED_DAYS=0`.

## Read it

* [`attachment_device.dart`](attachment_demo_flutter/lib/src/attachment_device.dart)
  is the whole integration in the app: opening, adding a file along with its
  reference, reading, freeing up space, synchronizing and closing
* [`last_opened.dart`](attachment_demo_flutter/lib/src/last_opened.dart) keeps when
  each file was opened on the device. That is up to the app, as the module cannot
  tell opening a file from reading it for a thumbnail
* [`server.dart`](attachment_demo_server/lib/server.dart) and
  [`files.dart`](attachment_demo_server/lib/src/files.dart) are that of the server:
  the configuration, the references and the nightly maintenance
* [`switchable_transport.dart`](attachment_demo_flutter/lib/src/switchable_transport.dart)
  only pretends that there is no connection. An app does not need it

**The server lets in everybody**, under whatever account they name, so it refuses
to run in staging or production. A real app uses the authentication of Serverpod.

## Test it

The tests start a server with an empty database of its own:

```sh
cd examples/offline_files/attachment_demo_flutter
flutter test --enable-impeller test_server
```
