/// The demo's devices with its server. It needs what `serverpod generate` makes.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:attachment_demo/src/attachment_device.dart';
import 'package:attachment_demo/src/device_panel.dart';
import 'package:attachment_demo/src/sample_image.dart';
import 'package:attachment_demo_client/attachment_demo_client.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:serverpod_offline_files_client/serverpod_offline_files_client.dart';

/// In a process of its own. *Why:* a device with SQLite does not get along with a server in the same
/// isolate.
class _Server() {
  late final Process _process;
  late final int port;

  Future<void> start() async {
    _process = await Process.start('dart', [
      'run',
      'tool/app_test_server.dart',
    ], workingDirectory: '../attachment_demo_server');
    unawaited(_process.stderr.transform(utf8.decoder).forEach(debugPrint));
    final started = Completer<int>();
    unawaited(
      _process.stdout.transform(utf8.decoder).transform(const LineSplitter()).forEach((line) {
        if (line.startsWith('port ')) started.complete(int.parse(line.substring(5)));
      }),
    );
    port = await started.future.timeout(const Duration(seconds: 60));
  }

  Future<void> stop() async {
    await _process.stdin.close();
    await _process.exitCode;
  }
}

Future<void> _until(AttachmentDevice device, bool Function() test, String what) async {
  final reached = Completer<void>();
  void check() {
    if (test() && !reached.isCompleted) reached.complete();
  }

  device.addListener(check);
  check();
  await reached.future.timeout(const Duration(seconds: 20), onTimeout: () => fail('${device.name} never: $what'));
  device.removeListener(check);
}

void main() {
  final server = _Server();
  setUpAll(() async {
    // The binding of the widget tests answers every request with an error otherwise.
    HttpOverrides.global = null;
    await server.start();
  });
  tearDownAll(server.stop);

  late Directory directory;
  late UuidValue account;

  Future<AttachmentDevice> open(String name, {bool downloadsAll = true, DateTime Function() now = DateTime.now}) =>
      AttachmentDevice.open(
        name: name,
        account: account,
        server: Uri.parse('http://localhost:${server.port}/'),
        directory: Directory('${directory.path}/$name'),
        downloadsAll: downloadsAll,
        now: now,
      );

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('attachment_demo_devices_');
    account = const Uuid().v7obj();
  });
  tearDown(() => directory.delete(recursive: true));

  test('an attachment added offline survives a restart, and arrives once there is a connection', () async {
    final bytes = Uint8List.fromList(utf8.encode('Something to keep'));
    var phone = await open('phone');
    phone.isOnline = false;
    await phone.add('note.txt', bytes, contentType: 'text/plain');
    await _until(phone, () => phone.status.uploads == 1, 'waits to upload');
    await phone.close();

    phone = await open('phone');
    addTearDown(phone.close);
    await _until(phone, () => phone.attachments.isNotEmpty, 'has it after the restart');
    expect(await phone.read(phone.attachments.single), bytes);

    final tablet = await open('tablet');
    addTearDown(tablet.close);
    await _until(tablet, () => tablet.attachments.isNotEmpty, 'has the attachment');
    await _until(tablet, () => tablet.isOnDevice(tablet.attachments.single), 'has the file');
    tablet.isOnline = false;
    expect(await tablet.read(tablet.attachments.single), bytes);
  });

  test('a device that downloads what is opened needs a connection the first time', () async {
    final bytes = Uint8List.fromList([1, 2, 3]);
    final phone = await open('phone');
    addTearDown(phone.close);
    final tablet = await open('tablet', downloadsAll: false);
    addTearDown(tablet.close);
    await phone.add('small.bin', bytes, contentType: 'application/octet-stream');
    await _until(
      tablet,
      () => tablet.attachments.isNotEmpty && tablet.fileOf(tablet.attachments.single)?.uploadedAt != null,
      'knows that the file is on the server',
    );
    final attachment = tablet.attachments.single;
    expect(tablet.isOnDevice(attachment), isFalse);

    tablet.isOnline = false;
    await expectLater(tablet.read(attachment), throwsA(isA<FileNotAvailableException>()));
    tablet.isOnline = true;
    expect(await tablet.read(attachment), bytes);
    expect(tablet.isOnDevice(attachment), isTrue);
  });

  test('a device goes on after its connection was off, and deletes on the other one', () async {
    final phone = await open('phone');
    addTearDown(phone.close);
    final tablet = await open('tablet');
    addTearDown(tablet.close);
    await phone.add('small.bin', Uint8List(3), contentType: 'application/octet-stream');
    await _until(tablet, () => tablet.attachments.isNotEmpty, 'has the attachment');

    phone.isOnline = false;
    await phone.remove(phone.attachments.single);
    await _until(phone, () => phone.attachments.isEmpty, 'has deleted it');
    expect(tablet.attachments, isNotEmpty);
    phone.isOnline = true;
    await _until(tablet, () => tablet.attachments.isEmpty, 'has deleted it');
  });

  test('freeing up space removes files of deleted attachments, but only once the server has them', () async {
    final phone = await open('phone');
    addTearDown(phone.close);
    phone.isOnline = false;
    await phone.add('kept.bin', Uint8List(3), contentType: 'application/octet-stream');
    await phone.add('deleted.bin', Uint8List(4), contentType: 'application/octet-stream');
    await _until(phone, () => phone.attachments.length == 2, 'has the attachments');
    final deleted = phone.attachments.singleWhere((attachment) => attachment.name == 'deleted.bin');
    await phone.remove(deleted);
    await _until(phone, () => phone.attachments.length == 1, 'has deleted it');
    expect(await phone.freeUpSpace(unopenedFor: Duration.zero), 0, reason: 'they are the only copies');
    expect(phone.isOnDevice(deleted), isTrue);

    phone.isOnline = true;
    await _until(phone, () => phone.isConnected && phone.status.isDone, 'has uploaded them');
    expect(await phone.freeUpSpace(unopenedFor: const Duration(days: 30)), 1);
    expect(phone.isOnDevice(deleted), isFalse);
    expect(phone.isOnDevice(phone.attachments.single), isTrue);
  });

  test('freeing up space removes files not opened for a while, also after a restart', () async {
    const month = Duration(days: 30);
    final start = DateTime.utc(2027);
    var now = start;
    final bytes = Uint8List.fromList([1, 2, 3]);
    var phone = await open('phone', now: () => now);
    for (final name in ['opened.bin', 'thumbnail.bin']) {
      await phone.add(name, bytes, contentType: 'application/octet-stream');
    }
    await _until(phone, () => phone.attachments.length == 2 && phone.status.isDone, 'has uploaded them');
    Attachment named(String name) => phone.attachments.singleWhere((attachment) => attachment.name == name);

    now = start.add(const Duration(days: 20));
    await phone.view(named('opened.bin'));
    await phone.read(named('thumbnail.bin'));
    expect(await phone.freeUpSpace(unopenedFor: month), 0);
    await phone.close();

    now = start.add(const Duration(days: 31));
    phone = await open('phone', now: () => now);
    addTearDown(phone.close);
    await _until(phone, () => phone.isConnected && phone.attachments.length == 2, 'is back');
    expect(await phone.freeUpSpace(unopenedFor: month), 1);
    expect(phone.isOnDevice(named('opened.bin')), isTrue);
    expect(phone.isOnDevice(named('thumbnail.bin')), isFalse);

    expect(await phone.view(named('thumbnail.bin')), bytes, reason: 'it is downloaded again');
    expect(await phone.freeUpSpace(unopenedFor: month), 0, reason: 'it was just opened');
  });

  testWidgets('the panel shows where an attachment is, and opens it', (tester) async {
    late AttachmentDevice phone;
    await tester.runAsync(() async {
      phone = await open('phone');
      phone.isOnline = false;
      await phone.add('picture.png', await sampleImage(), contentType: 'image/png');
      await _until(phone, () => phone.status.uploads == 1, 'waits to upload');
      await _until(phone, () => phone.attachments.isNotEmpty, 'has the attachment');
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: DevicePanel(device: phone)),
      ),
    );
    expect(find.text('Offline, downloads every file'), findsOneWidget);
    expect(find.text('1 to upload'), findsOneWidget);
    expect(find.textContaining('Only on this device'), findsOneWidget);

    await tester.tap(find.byType(Switch));
    await tester.runAsync(
      () => _until(phone, () => phone.fileOf(phone.attachments.single)?.uploadedAt != null, 'has uploaded it'),
    );
    await tester.pump();
    expect(find.text('Connected, downloads every file'), findsOneWidget);
    expect(find.text('Nothing to transfer'), findsOneWidget);
    expect(find.textContaining('On this device and the server'), findsOneWidget);

    await tester.tap(find.text('picture.png'));
    // The file is read in real time, and the dialog opened in that of the test.
    for (var i = 0; i < 50 && find.byType(AlertDialog).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    expect(find.byType(AlertDialog), findsOneWidget);

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Free up space'));
    for (var i = 0; i < 50 && find.byType(SnackBar).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    expect(find.text('There is nothing to remove from this device'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(phone.close);
  });
}
