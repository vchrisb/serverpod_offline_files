/// Transports that hold transfers back until a measurement starts, and one that needs no server.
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
