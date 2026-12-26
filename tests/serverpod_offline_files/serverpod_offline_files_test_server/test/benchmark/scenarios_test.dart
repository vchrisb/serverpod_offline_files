import 'dart:io';

import 'package:test/test.dart';

import '../../benchmark/src/report.dart';
import '../../benchmark/src/scenarios.dart';
import '../support/test_server.dart';

const _load = Load(
  smallFiles: 5,
  smallFileSize: 1024,
  largeFiles: 2,
  largeFileSize: 100 * 1024,
  storedFiles: 8,
  newFiles: 3,
);

/// What each scenario may ask of the server, at most once per file. More slows down every connection
/// with a long round trip, which the times on one computer hardly show.
final Map<String, Map<String, int>> _calls = {
  'add to a full store': {},
  'read from a full store': {},
  'open a full store': {'confirmed': 1},
  'wake a full store': {},
  'evict a full store': {'confirmed': 1},
  'send many files, device only': _sent(_load.storedFiles),
  'receive many files, device only': _received(_load.storedFiles),
  'send small files': _sent(_load.smallFiles),
  'send large files': _sent(_load.largeFiles),
  'receive small files': _received(_load.smallFiles),
  'receive large files': _received(_load.largeFiles),
  'send to a full space': _sent(_load.newFiles),
  'ask what a full space has': {'confirmed': 1},
  'maintain a full space': {},
};

Map<String, int> _sent(int files) => {'createUpload': files, 'upload': files, 'confirmUpload': files};

Map<String, int> _received(int files) => {'createDownload': files, 'download': files};

void main() {
  late Directory directory;
  late TestServer server;

  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('offline_files_');
    // A database of its own, as other tests may run at the same time.
    server = await TestServer.start(dataPath: '${directory.path}/pg');
  });
  tearDownAll(() async {
    await server.stop();
    await directory.delete(recursive: true);
  });

  test('every scenario has its calls here', () => expect(_calls.keys, scenarios.keys));

  for (final MapEntry(key: name, value: calls) in _calls.entries) {
    test('$name makes no more calls than needed', () async {
      final measurement = await measure(name, Bench(server, _load), samples: 1);
      expect(measurement.calls, calls);
      expect(measurement.median, greaterThan(0));
    });
  }
}
