/// Devices that synchronize with the server of a test, each with a database of its own.
library;

import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:serverpod_offline_files_test_client/serverpod_offline_files_test_client.dart';
import 'package:serverpod_offline_sync_client/serverpod_offline_sync_client.dart';
import 'package:test/test.dart';

class Device._(
  final Client client,
  final String databasePath,
  final UuidValue account,
  var OfflineSyncDatabaseSession session,
) {
  /// A new device of [account], which can reach the server on [port], for the running test.
  static Future<Device> open(UuidValue account, {required int port}) async {
    final device = await create(account, port: port);
    addTearDown(device.close);
    return device;
  }

  /// Like [open], for whoever calls [close].
  static Future<Device> create(UuidValue account, {required int port}) async {
    final directory = await Directory.systemTemp.createTemp('serverpod_offline_files_test_device_');
    final databasePath = path.join(directory.path, 'account.db');
    final client = Client('http://localhost:$port/')..authKeyProvider = _Token(account);
    return Device._(client, databasePath, account, await _openDatabase(client, databasePath, account));
  }

  /// Removes the device with all that is on it.
  Future<void> close() async {
    await session.close();
    client.close();
    await Directory(path.dirname(databasePath)).delete(recursive: true);
  }

  static Future<OfflineSyncDatabaseSession> _openDatabase(Client client, String databasePath, UuidValue account) =>
      client.createSyncSession(databasePath, isDebugMode: true, persistentUserId: account);

  /// Closes the app and opens it again.
  Future<void> restart() async {
    await session.close();
    session = await _openDatabase(client, databasePath, account);
  }

  Future<void> sync() => client.offlineSync.syncOnce(session);
}

class const _Token(final UuidValue account) implements ClientAuthKeyProvider {
  @override
  Future<String?> get authHeaderValue async => 'Bearer $account';
}
