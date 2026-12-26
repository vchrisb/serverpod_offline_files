/// Transports that hold transfers back until a measurement starts, one that times each call, and one that
/// needs no server.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:serverpod_offline_files_client/serverpod_offline_files_client.dart';
import 'package:serverpod_offline_files_test_client/serverpod_offline_files_test_client.dart';

/// Counts the calls, and lets transfers wait between [hold] and [release].
class MeteredTransport(final OfflineFilesTransport _transport) implements OfflineFilesTransport {
  final Map<String, int> _calls = {};
  Completer<void>? _gate;

  /// Those since the last time, by name.
  Map<String, int> takeCalls() {
    final calls = {..._calls};
    _calls.clear();
    return calls;
  }

  void hold() => _gate ??= Completer();

  void release() {
    _gate?.complete();
    _gate = null;
  }

  void _count(String call) => _calls.update(call, (count) => count + 1, ifAbsent: () => 1);

  @override
  Future<OfflineFileUpload> createUpload(UuidValue fileId) async {
    _count('createUpload');
    await _gate?.future;
    return _transport.createUpload(fileId);
  }

  @override
  Future<void> upload(String description, Uint8List bytes) {
    _count('upload');
    return _transport.upload(description, bytes);
  }

  @override
  Future<void> confirmUpload(UuidValue fileId) {
    _count('confirmUpload');
    return _transport.confirmUpload(fileId);
  }

  @override
  Future<OfflineFileDownload> createDownload(UuidValue fileId) async {
    _count('createDownload');
    await _gate?.future;
    return _transport.createDownload(fileId);
  }

  @override
  Stream<List<int>> download(String url) {
    _count('download');
    return _transport.download(url);
  }

  @override
  Future<Set<UuidValue>> confirmed(Set<UuidValue> fileIds) {
    _count('confirmed');
    return _transport.confirmed(fileIds);
  }

  @override
  void close() => _transport.close();
}

/// How long calls took, and how many failed.
class CallLog() {
  final Map<String, List<int>> _microseconds = {};
  final Map<String, int> _failures = {};

  Future<T> time<T>(String name, Future<T> Function() call) async {
    final watch = Stopwatch()..start();
    try {
      final result = await call();
      (_microseconds[name] ??= []).add(watch.elapsedMicroseconds);
      return result;
    } on Object {
      _failures.update(name, (count) => count + 1, ifAbsent: () => 1);
      rethrow;
    }
  }

  /// Those since the last time.
  Map<String, Object?> take() {
    final result = {
      'microseconds': {..._microseconds},
      'failures': {..._failures},
    };
    _microseconds.clear();
    _failures.clear();
    return result;
  }
}

/// Notes each call in [log], including those that are tried again later.
class TimedTransport(final OfflineFilesTransport _transport, final CallLog log) implements OfflineFilesTransport {
  @override
  Future<OfflineFileUpload> createUpload(UuidValue fileId) =>
      log.time('createUpload', () => _transport.createUpload(fileId));

  @override
  Future<void> upload(String description, Uint8List bytes) =>
      log.time('upload', () => _transport.upload(description, bytes));

  @override
  Future<void> confirmUpload(UuidValue fileId) => log.time('confirmUpload', () => _transport.confirmUpload(fileId));

  @override
  Future<OfflineFileDownload> createDownload(UuidValue fileId) =>
      log.time('createDownload', () => _transport.createDownload(fileId));

  /// Collects the bytes first, to time all of them.
  @override
  Stream<List<int>> download(String url) => Stream.fromFuture(
    log.time('download', () => _transport.download(url).toList()),
  ).expand((chunks) => chunks);

  @override
  Future<Set<UuidValue>> confirmed(Set<UuidValue> fileIds) =>
      log.time('confirmed', () => _transport.confirmed(fileIds));

  @override
  void close() => _transport.close();
}

/// Answers at once, so that only the work of the device is left. Every file has the same [bytes].
class InstantTransport(final Uint8List bytes, final String sha256) implements OfflineFilesTransport {
  final Set<UuidValue> _confirmed = {};

  @override
  Future<OfflineFileUpload> createUpload(UuidValue fileId) async => OfflineFileUpload(description: '');

  @override
  Future<void> upload(String description, Uint8List bytes) async {}

  @override
  Future<void> confirmUpload(UuidValue fileId) async => _confirmed.add(fileId);

  @override
  Future<OfflineFileDownload> createDownload(UuidValue fileId) async =>
      OfflineFileDownload(url: '', byteSize: bytes.length, sha256: sha256);

  @override
  Stream<List<int>> download(String url) => Stream.value(bytes);

  @override
  Future<Set<UuidValue>> confirmed(Set<UuidValue> fileIds) async => fileIds.intersection(_confirmed);

  @override
  void close() {}
}
