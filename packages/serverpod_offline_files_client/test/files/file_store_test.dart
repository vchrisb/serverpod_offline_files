import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:serverpod_client/serverpod_client.dart';
import 'package:serverpod_offline_files_client/src/files/file_store.dart';
import 'package:test/test.dart';

Future<void> _openAndClose(Directory directory) async {
  final store = await FileStore.open(directory);
  store.close();
}

void main() {
  test('another isolate cannot claim the directory until the owner closes', () async {
    final directory = await Directory.systemTemp.createTemp('offline-files-lock-');
    addTearDown(() => directory.delete(recursive: true));
    final owner = await FileStore.open(directory);
    try {
      await expectLater(Isolate.run(() => _openAndClose(directory)), throwsStateError);
    } finally {
      owner.close();
    }
    await Isolate.run(() => _openAndClose(directory));
  });

  test('several callers can note the same at once', () async {
    final directory = await Directory.systemTemp.createTemp('offline-files-markers-');
    addTearDown(() => directory.delete(recursive: true));
    final store = await FileStore.open(directory);
    addTearDown(store.close);
    final id = const Uuid().v7obj();
    await store.add(id, Uint8List(3));
    await Future.wait([store.markPending(id), store.markPending(id)]);
    expect(store.pending, {id});
    await Future.wait([store.markConfirmed(id), store.markConfirmed(id)]);
    expect(store.pending, isEmpty);
    expect(store.has(id), isTrue);
  });
}
