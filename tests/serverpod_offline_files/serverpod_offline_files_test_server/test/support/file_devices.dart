/// Devices with files.
library;

import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:path/path.dart' as path;
import 'package:serverpod_offline_files_client/serverpod_offline_files_client.dart';
import 'package:serverpod_offline_files_test_client/serverpod_offline_files_test_client.dart';
import 'package:test/test.dart';

import 'devices.dart';

/// The files of a [device], on a connection that can be told to fail.
class FileDevice._(
  final Device device,
  final Directory directory,
  var OfflineFiles files,
  var TestTransport transport,
) {
  static Future<FileDevice> open(UuidValue account, {required int port, RetryDelays? delays}) async {
    final device = await Device.open(account, port: port);
    final directory = Directory(path.join(path.dirname(device.databasePath), 'files'));
    final transport = TestTransport(device.client);
    final result = FileDevice._(device, directory, await _open(device, directory, transport, delays), transport);
    // Before the device closes its database.
    addTearDown(() => result.files.close());
    return result;
  }

  static Future<OfflineFiles> _open(
    Device device,
    Directory directory,
    TestTransport transport, [
    RetryDelays? delays,
  ]) => device.client.offlineFiles.open(
    device.session,
    userId: device.account,
    transport: transport,
    directory: directory,
    delays: delays ?? RetryDelays(first: const Duration(milliseconds: 50), longest: const Duration(milliseconds: 200)),
  );

  /// Closes the app and opens it again, with [transport] or with one that works.
  Future<void> restart({TestTransport? transport, Future<void> Function()? meanwhile}) async {
    await files.close();
    await meanwhile?.call();
    await device.restart();
    this.transport = transport ?? TestTransport(device.client);
    files = await _open(device, directory, this.transport);
  }

  Future<void> sync() => device.client.offlineFiles.syncOnce(device.session);

  Future<OfflineFile> add(Uint8List bytes) => files.add(bytes, contentType: 'image/webp');

  File fileOf(UuidValue id, [String extension = '']) => File(path.join(directory.path, '${id.uuid}$extension'));

  /// Waits until [test] is true for the status, but not forever.
  Future<void> until(bool Function(OfflineFilesStatus status) test) async {
    if (test(files.status)) return;
    await files.statusChanges
        .firstWhere(test)
        .timeout(const Duration(seconds: 10), onTimeout: () => fail('Still ${files.status}'));
  }

  /// Sends the rows and files, and fetches those of other devices.
  Future<void> finish() async {
    await sync();
    await until((status) => status.uploads == 0);
    await sync();
    await until((status) => status.isDone);
  }
}

/// Goes to the server, unless a test does something else in between.
class TestTransport(ServerpodClientShared client, {UuidValue? space}) implements OfflineFilesTransport {
  final OfflineFilesTransport _transport = ServerpodOfflineFilesTransport(client, space: space);

  bool isOffline = false;

  /// What was called, with the file.
  final List<(String, UuidValue)> calls = [];

  /// Instead of the calls themselves.
  Future<void> Function(Future<void> Function() upload)? onUpload;
  Future<void> Function(Future<void> Function() confirm)? onConfirm;
  Stream<List<int>> Function(Stream<List<int>> bytes)? onDownload;

  /// Before the answer of the server to what it has arrives.
  Future<void> Function()? onConfirmed;

  /// Files whose confirmation always takes too long.
  final Set<UuidValue> tooSlow = {};

  int count(String call) => calls.where((entry) => entry.$1 == call).length;

  Future<void> _check() async {
    if (isOffline) throw const SocketException('Offline on purpose');
  }

  @override
  Future<OfflineFileUpload> createUpload(UuidValue fileId) async {
    calls.add(('createUpload', fileId));
    await _check();
    return _transport.createUpload(fileId);
  }

  @override
  Future<void> upload(String description, Uint8List bytes) async {
    await _check();
    Future<void> upload() => _transport.upload(description, bytes);
    await (onUpload == null ? upload() : onUpload!(upload));
  }

  @override
  Future<void> confirmUpload(UuidValue fileId) async {
    calls.add(('confirmUpload', fileId));
    await _check();
    if (tooSlow.contains(fileId)) throw TimeoutException('Too slow on purpose');
    Future<void> confirm() => _transport.confirmUpload(fileId);
    await (onConfirm == null ? confirm() : onConfirm!(confirm));
  }

  @override
  Future<OfflineFileDownload> createDownload(UuidValue fileId) async {
    calls.add(('createDownload', fileId));
    await _check();
    return _transport.createDownload(fileId);
  }

  @override
  Stream<List<int>> download(String url) {
    final bytes = _transport.download(url);
    return onDownload == null ? bytes : onDownload!(bytes);
  }

  @override
  Future<Set<UuidValue>> confirmed(Set<UuidValue> fileIds) async {
    await _check();
    final confirmed = await _transport.confirmed(fileIds);
    await onConfirmed?.call();
    return confirmed;
  }

  @override
  void close() => _transport.close();
}

/// Something that is [length] long and never the same.
Uint8List randomBytes([int length = 20 * 1024]) {
  final random = Random();
  return Uint8List.fromList([for (var i = 0; i < length; i++) random.nextInt(256)]);
}
