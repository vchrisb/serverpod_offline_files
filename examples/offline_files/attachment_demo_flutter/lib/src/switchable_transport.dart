import 'dart:io';
import 'dart:typed_data';

import 'package:attachment_demo_client/attachment_demo_client.dart';
import 'package:serverpod_offline_files_client/serverpod_offline_files_client.dart';

/// Pretends to have no connection when told so. Only the demo needs it: without one of its own, the
/// module uses a [ServerpodOfflineFilesTransport].
class SwitchableTransport(ServerpodClientShared client) implements OfflineFilesTransport {
  final OfflineFilesTransport _transport = ServerpodOfflineFilesTransport(client);

  bool isOnline = true;

  void _check() {
    if (!isOnline) throw const SocketException('The demo is offline');
  }

  @override
  Future<OfflineFileUpload> createUpload(UuidValue fileId) async {
    _check();
    return _transport.createUpload(fileId);
  }

  @override
  Future<void> upload(String description, Uint8List bytes) async {
    _check();
    return _transport.upload(description, bytes);
  }

  @override
  Future<void> confirmUpload(UuidValue fileId) async {
    _check();
    return _transport.confirmUpload(fileId);
  }

  @override
  Future<OfflineFileDownload> createDownload(UuidValue fileId) async {
    _check();
    return _transport.createDownload(fileId);
  }

  @override
  Stream<List<int>> download(String url) async* {
    _check();
    await for (final bytes in _transport.download(url)) {
      _check();
      yield bytes;
    }
  }

  @override
  Future<Set<UuidValue>> confirmed(Set<UuidValue> fileIds) async {
    _check();
    return _transport.confirmed(fileIds);
  }

  @override
  void close() => _transport.close();
}
