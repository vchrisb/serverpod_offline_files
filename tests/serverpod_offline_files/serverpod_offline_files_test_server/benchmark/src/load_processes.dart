/// The processes of the load benchmark: one with the server, and some with many devices each. They take
/// commands from stdin, and end with it, so that none is left if the benchmark is killed.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:serverpod_offline_files_client/serverpod_offline_files_client.dart';
import 'package:serverpod_offline_files_server/serverpod_offline_files_server.dart' show OfflineFilesConfig;
import 'package:serverpod_offline_files_test_client/serverpod_offline_files_test_client.dart';

import '../../test/support/devices.dart';
import '../../test/support/file_devices.dart' show randomBytes;
import '../../test/support/test_server.dart';
import 'scenarios.dart' show BenchDevice;
import 'transports.dart';

/// Before the arguments of [runChild].
const childArgument = '--child';

/// Marks a line on stdout as an answer, next to what Serverpod logs.
const answerMark = '@@';

/// What the devices do, all of them at once. Rows are synchronized apart from the files.
enum LoadPhase([final String? _label]) {
  open,
  add,
  sendRows('send rows'),
  upload,
  receiveRows('receive rows'),
  download;

  String get label => _label ?? name;
}

Future<void> runChild(List<String> arguments) {
  // Ctrl+C reaches all processes of a terminal. The benchmark ends them in the right order.
  ProcessSignal.sigint.watch().listen((_) {});
  return switch (arguments) {
    ['server', final dataPath, final accounts] => _runServer(dataPath, int.parse(accounts)),
    ['devices', final port, final files, final size] => _runDevices(
      port: int.parse(port),
      count: int.parse(files),
      size: int.parse(size),
    ),
    _ => throw ArgumentError.value(arguments, 'arguments'),
  };
}

void _answer(Map<String, Object?> answer) => stdout.writeln('$answerMark${jsonEncode(answer)}');

Future<void> _runServer(String dataPath, int accounts) async {
  final ended = stdin.drain<void>();
  final server = await TestServer.start(
    files: const OfflineFilesConfig(references: fileReferences),
    dataPath: dataPath,
  );
  _answer({
    'port': server.port,
    'accounts': [for (var i = 0; i < accounts; i++) (await server.newAccount()).uuid],
  });
  await ended;
  await server.stop();
  exit(0);
}

Future<void> _runDevices({required int port, required int count, required int size}) async {
  final devices = _Devices(port, count, size);
  stdin.transform(utf8.decoder).transform(const LineSplitter()).listen(
    (line) async {
      final command = jsonDecode(line) as Map<String, Object?>;
      String? failure;
      try {
        await devices.run(
          LoadPhase.values.byName(command['phase']! as String),
          accounts: [
            for (final account in command['accounts'] as List<Object?>? ?? const [])
              UuidValue.fromString(account! as String),
          ],
        );
      } on Object catch (error) {
        failure = '$error';
      }
      _answer({'calls': devices.log.take(), 'failure': failure});
    },
    // Their directories are removed with that of the run.
    onDone: () => exit(0),
  );
}

class _Devices(final int port, final int count, final int size) {
  final CallLog log = CallLog();
  final List<BenchDevice> _devices = [];
  late final _bytes = randomBytes(size);

  /// The benchmark gives up earlier.
  static const _forever = Duration(days: 1);

  Future<void> run(LoadPhase phase, {required List<UuidValue> accounts}) => switch (phase) {
    LoadPhase.open => _open(accounts),
    LoadPhase.add => _add(),
    LoadPhase.sendRows => _all(_sync),
    LoadPhase.upload => _all((device) async {
      await device.until((status) => status.uploads == count, timeout: _forever);
      device.transport.release();
      await device.until((status) => status.uploads == 0, timeout: _forever);
      device.transport.hold();
    }),
    LoadPhase.receiveRows => _all((device) async {
      await _sync(device);
      await device.until((status) => status.downloads == count, timeout: _forever);
    }),
    LoadPhase.download => _all((device) async {
      device.transport.release();
      await device.until((status) => status.downloads == 0, timeout: _forever);
      final there = device.files.localFiles.length;
      if (there != 2 * count) throw StateError('A device has $there files instead of ${2 * count}');
    }),
  };

  Future<void> _all(Future<void> Function(BenchDevice device) action) => Future.wait([
    for (final device in _devices) action(device),
  ]);

  Future<void> _open(List<UuidValue> accounts) async {
    const atOnce = 8;
    for (var start = 0; start < accounts.length; start += atOnce) {
      await Future.wait([
        for (final account in accounts.skip(start).take(atOnce))
          () async {
            final device = await Device.create(account, port: port);
            final transport = MeteredTransport(TimedTransport(ServerpodOfflineFilesTransport(device.client), log));
            final result = BenchDevice(device, transport..hold(), isLocal: false);
            await result.open();
            _devices.add(result);
          }(),
      ]);
    }
  }

  Future<void> _add() async {
    for (final device in _devices) {
      await device.add(count, _bytes);
    }
  }

  /// Tries again as an app would, since many connections at once can be refused.
  Future<void> _sync(BenchDevice device) async {
    const attempts = 5;
    for (var attempt = 1; ; attempt++) {
      try {
        return await log.time('syncOnce', device.sync);
      } on Object {
        if (attempt == attempts) rethrow;
        await Future<void>.delayed(Duration(seconds: attempt));
      }
    }
  }
}
