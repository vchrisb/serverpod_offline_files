/// What is measured: the work of a device alone, and the transfers with a server.
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as path;
import 'package:serverpod_offline_files_client/serverpod_offline_files_client.dart';
import 'package:serverpod_offline_files_test_client/serverpod_offline_files_test_client.dart';

import '../../test/support/devices.dart';
import '../../test/support/file_devices.dart' show randomBytes;
import '../../test/support/server_files.dart' show maintain;
import '../../test/support/test_server.dart';
import 'report.dart';
import 'server_load.dart';
import 'transports.dart';

typedef Sample = ({Duration time, Map<String, int> calls});

/// Prepares what all samples share, and returns what takes one.
typedef Scenario = Future<Future<Sample> Function()> Function(Bench bench);

final Map<String, Scenario> scenarios = {
  // Without a server.
  'add to a full store': _addToFullStore,
  'read from a full store': _readFromFullStore,
  'open a full store': _openFullStore,
  'wake a full store': _wakeFullStore,
  'evict a full store': _evictFullStore,
  'send many files, device only': (bench) async =>
      () async => bench.send(await bench.localDevice(), bench.load.storedFiles, bench.tiny),
  'receive many files, device only': _receiveLocally,
  // With one.
  'send small files': (bench) async =>
      () async => bench.send(await bench.device(), bench.load.smallFiles, bench.small),
  'send large files': (bench) async =>
      () async => bench.send(await bench.device(), bench.load.largeFiles, bench.large),
  'receive small files': (bench) async =>
      () => _receive(bench, bench.load.smallFiles, bench.small),
  'receive large files': (bench) async =>
      () => _receive(bench, bench.load.largeFiles, bench.large),
  'send to a full space': _sendToFullSpace,
  'ask what a full space has': _askFullSpace,
  'maintain a full space': _maintainFullSpace,
};

/// Measures one scenario. The first sample only warms up, and does not count.
Future<Measurement> measure(String name, Bench bench, {required int samples}) async {
  try {
    final sample = await scenarios[name]!(bench);
    await sample();
    final results = [for (var i = 0; i < samples; i++) await sample()];
    return Measurement(
      name: name,
      milliseconds: [for (final result in results) result.time.inMicroseconds / 1000],
      calls: results.last.calls,
    );
  } finally {
    await bench.cleanUp();
  }
}

/// Makes devices for the scenarios.
class Bench(final TestServer server, final Load load) {
  final Uint8List tiny = randomBytes(16);
  late final Uint8List small = randomBytes(load.smallFileSize);
  late final Uint8List large = randomBytes(load.largeFileSize);

  final List<UuidValue> _accounts = [];
  final List<BenchDevice> _devices = [];

  Future<UuidValue> account() async {
    final account = await server.newAccount();
    _accounts.add(account);
    return account;
  }

  /// A device that synchronizes with the server.
  Future<BenchDevice> device([UuidValue? account]) async {
    final device = await Device.create(account ?? await this.account(), port: server.port);
    return _open(device, ServerpodOfflineFilesTransport(device.client));
  }

  /// A device whose transfers take no time.
  Future<BenchDevice> localDevice() async {
    final device = await Device.create(const Uuid().v7obj(), port: server.port);
    return _open(device, InstantTransport(tiny, '${sha256.convert(tiny)}'), isLocal: true);
  }

  /// One that has [Load.storedFiles], all of them confirmed.
  Future<BenchDevice> fullDevice() async {
    final device = await localDevice();
    await send(device, load.storedFiles, tiny);
    return device;
  }

  Future<BenchDevice> _open(Device device, OfflineFilesTransport transport, {bool isLocal = false}) async {
    final result = BenchDevice(device, MeteredTransport(transport), isLocal: isLocal);
    _devices.add(result);
    await result.open();
    return result;
  }

  /// From the first call until the server has confirmed all files. Their rows are there before.
  Future<Sample> send(BenchDevice device, int count, Uint8List bytes) async {
    device.transport.hold();
    await device.add(count, bytes);
    await device.until((status) => status.uploads == count);
    if (!device.isLocal) await device.sync();
    return device.transferred((status) => status.uploads == 0);
  }

  Future<void> cleanUp() async {
    for (final device in _devices) {
      await device.close();
    }
    _devices.clear();
    for (final account in _accounts) {
      await server.call(forgetSpace, account);
    }
    _accounts.clear();
  }
}

/// A device with a store that can be opened again.
class BenchDevice(final Device _device, final MeteredTransport transport, {required final bool isLocal}) {
  late OfflineFiles files;

  Future<void> open() async => files = await _device.client.offlineFiles.open(
    _device.session,
    userId: _device.account,
    directory: Directory(path.join(path.dirname(_device.databasePath), 'files')),
    transport: transport,
  );

  Future<void> sync() => _device.client.offlineFiles.syncOnce(_device.session);

  /// Adds many files faster than one after the other.
  Future<void> add(int count, Uint8List bytes) async {
    const atOnce = 16;
    final staged = <OfflineFile>[];
    while (staged.length < count) {
      staged.addAll(
        await Future.wait([
          for (var i = staged.length; i < count && i < staged.length + atOnce; i++)
            files.stage(bytes, contentType: 'application/octet-stream'),
        ]),
      );
    }
    await files.insert(staged);
  }

  Future<void> until(
    bool Function(OfflineFilesStatus status) test, {
    Duration timeout = const Duration(minutes: 2),
  }) async {
    if (test(files.status)) return;
    await files.statusChanges
        .firstWhere(test)
        .timeout(timeout, onTimeout: () => throw StateError('Still ${files.status}'));
  }

  /// Lets the transfers begin that were held back, and measures until [isDone].
  Future<Sample> transferred(bool Function(OfflineFilesStatus status) isDone) => measured(() async {
    transport.release();
    await until(isDone);
  }, keepCalls: true);

  /// With [keepCalls], those count too that were held back.
  Future<Sample> measured(Future<void> Function() action, {bool keepCalls = false}) async {
    if (!keepCalls) transport.takeCalls();
    final watch = Stopwatch()..start();
    await action();
    return (time: (watch..stop()).elapsed, calls: transport.takeCalls());
  }

  Future<void> close() async {
    await files.close();
    await _device.close();
  }
}

/// Until the store has noticed the files, as an app shows them then as pending.
Future<Future<Sample> Function()> _addToFullStore(Bench bench) async {
  final device = await bench.fullDevice();
  final count = bench.load.newFiles;
  return () async {
    device.transport.hold();
    final sample = await device.measured(() async {
      for (var i = 0; i < count; i++) {
        await device.files.add(bench.small, contentType: 'application/octet-stream');
      }
      await device.until((status) => status.uploads == count);
    });
    device.transport.release();
    await device.until((status) => status.isDone);
    // How many uploads have begun by then depends on the timing.
    return (time: sample.time, calls: const <String, int>{});
  };
}

Future<Future<Sample> Function()> _readFromFullStore(Bench bench) async {
  final device = await bench.fullDevice();
  final added = [
    for (var i = 0; i < bench.load.newFiles; i++)
      (await device.files.add(bench.large, contentType: 'application/octet-stream')).id!,
  ];
  // Without it, the store may not have noticed the last file yet, and seem to be done.
  await device.files.wake();
  await device.until((status) => status.isDone);
  return () => device.measured(() async {
    for (final id in added) {
      await device.files.read(id);
    }
  });
}

Future<Future<Sample> Function()> _openFullStore(Bench bench) async {
  final device = await bench.fullDevice();
  return () async {
    await device.files.close();
    return device.measured(device.open);
  };
}

/// As after every exchange of rows.
Future<Future<Sample> Function()> _wakeFullStore(Bench bench) async {
  final device = await bench.fullDevice();
  return () => device.measured(() async {
    for (var i = 0; i < bench.load.newFiles; i++) {
      await device.files.wake();
    }
  });
}

/// Everything at once, each time from a new device.
Future<Future<Sample> Function()> _evictFullStore(Bench bench) async => () async {
  final device = await bench.fullDevice();
  final ids = device.files.localFiles;
  return device.measured(() async {
    final evicted = await device.files.evict(ids);
    if (evicted.length != bench.load.storedFiles) throw StateError('Only ${evicted.length} are evicted');
  });
};

Future<Future<Sample> Function()> _receiveLocally(Bench bench) async {
  final count = bench.load.storedFiles;
  final digest = '${sha256.convert(bench.tiny)}';
  return () async {
    final device = await bench.localDevice();
    device.transport.hold();
    await device.files.insert([
      for (var i = 0; i < count; i++)
        OfflineFile(
          id: const Uuid().v7obj(),
          contentType: 'application/octet-stream',
          byteSize: bench.tiny.length,
          sha256: digest,
          uploadedAt: DateTime.now().toUtc(),
        ),
    ]);
    await device.until((status) => status.downloads == count);
    return device.transferred((status) => status.downloads == 0);
  };
}

/// From the first call until another device has all files. Their rows are there before.
Future<Sample> _receive(Bench bench, int count, Uint8List bytes) async {
  final account = await bench.account();
  await bench.send(await bench.device(account), count, bytes);
  final reader = await bench.device(account);
  reader.transport.hold();
  await reader.sync();
  await reader.until((status) => status.downloads == count);
  return reader.transferred((status) => status.downloads == 0);
}

/// Each upload adds up what the space has.
Future<Future<Sample> Function()> _sendToFullSpace(Bench bench) async {
  final account = await bench.account();
  await bench.server.call(fillSpace, (account, bench.load.storedFiles));
  final device = await bench.device(account);
  await device.sync();
  return () => bench.send(device, bench.load.newFiles, bench.small);
}

/// As when a store is opened.
Future<Future<Sample> Function()> _askFullSpace(Bench bench) async {
  final account = await bench.account();
  final ids = await bench.server.call(fillSpace, (account, bench.load.storedFiles));
  final device = await bench.device(account);
  return () => device.measured(() async {
    final confirmed = await device.transport.confirmed(ids);
    if (confirmed.length != ids.length) throw StateError('Only ${confirmed.length} are confirmed');
  });
}

/// With every other file to mark.
Future<Future<Sample> Function()> _maintainFullSpace(Bench bench) async {
  final account = await bench.account();
  await bench.server.call(fillSpace, (account, bench.load.storedFiles));
  return () async {
    await bench.server.call(clearMarks, account);
    final watch = Stopwatch()..start();
    await bench.server.call(maintain, null);
    final time = (watch..stop()).elapsed;
    final marks = await bench.server.call(countMarks, account);
    if (marks != bench.load.storedFiles ~/ 2) throw StateError('$marks files are marked');
    return (time: time, calls: const <String, int>{});
  };
}
