import 'dart:io';
import 'dart:isolate';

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
}
