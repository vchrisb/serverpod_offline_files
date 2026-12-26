/// A server for tests with devices.
library;

import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:serverpod_cloud_storage_s3_compat/serverpod_cloud_storage_s3_compat.dart';
import 'package:serverpod_offline_files_server/serverpod_offline_files_server.dart';
import 'package:serverpod_offline_files_test_server/src/generated/protocol.dart' show Attachment;
import 'package:serverpod_offline_files_test_server/src/generated/serverpod.dart';
import 'package:serverpod_offline_sync_server/serverpod_offline_sync_server.dart' show SpaceUuidFilter;
import 'package:test/test.dart';

/// The server with an embedded PostgreSQL, in an isolate of its own. *Why not `withServerpod`:*
/// Serverpod has one encoder for SQL per isolate, so a server with PostgreSQL and a device with
/// SQLite do not get along in the same one.
///
/// The database is kept between runs, so each test takes a new account.
class TestServer._(final int port, final SendPort _commands) {
  /// With [dataPath], the database is there instead, and the server logs no calls.
  static Future<TestServer> start({OfflineFilesConfig files = testFilesConfig, String? dataPath}) async {
    final ready = ReceivePort();
    await Isolate.spawn(_serve, (ready.sendPort, files, dataPath), onError: ready.sendPort);
    final first = await ready.first;
    if (first case (final int port, final SendPort commands)) return TestServer._(port, commands);
    throw StateError('The server did not start: $first');
  }

  /// Runs [action] in the server's isolate. Both it and [argument] are sent there, so it has to be
  /// a static function.
  Future<R> call<A, R>(Future<R> Function(Session session, A argument) action, A argument) async {
    final result = await _send((session) => action(session, argument));
    return result as R;
  }

  Future<void> stop() => _send(null);

  Future<Object?> _send(Future<Object?> Function(Session session)? action) async {
    final answer = ReceivePort();
    _commands.send((action, answer.sendPort));
    return switch (await answer.first) {
      (final Object? value, null) => value,
      (_, final String error) => throw StateError(error),
      final other => throw StateError('$other'),
    };
  }

  /// An account that may sign in, for the running test.
  Future<UuidValue> newAccount() async {
    final account = const Uuid().v7obj();
    await let(account);
    return account;
  }

  /// Lets [account] in again after [revoke].
  Future<void> let(UuidValue account) => call(_let, account);

  /// Signs [account] out everywhere, and does not let it in any more.
  Future<void> revoke(UuidValue account) => call(_revoke, account);
}

/// Small, to reach them in a test.
const testMaxFileSize = 200 * 1024;
const testMaxSpaceSize = 500 * 1024;

const testFilesConfig = OfflineFilesConfig(
  maxFileSize: testMaxFileSize,
  maxSpaceSize: testMaxSpaceSize,
  references: fileReferences,
);

/// The accounts the server lets in. A device's token is the id of its account.
final Set<String> _accounts = {};

Future<void> _let(Session session, UuidValue account) async => _accounts.add(account.uuid);

Future<void> _revoke(Session session, UuidValue account) async {
  _accounts.remove(account.uuid);
  await session.messages.authenticationRevoked(account.uuid, RevokedAuthenticationUser());
}

Future<Set<UuidValue>> fileReferences(Session session, UuidValue space, Transaction transaction) async {
  final rows = await Attachment.db.find(session, where: (t) => t.spaceEquals(space), transaction: transaction);
  return {for (final row in rows) row.fileId};
}

Future<void> _serve((SendPort, OfflineFilesConfig, String?) arguments) async {
  final (ready, files, dataPath) = arguments;
  // Links to files have the port, so it has to be known before.
  final free = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final port = free.port;
  await free.close();
  final pod = Serverpod(
    ['--mode', 'test', '--apply-migrations'],
    configOverride: (config) => config.copyWith(
      apiServer: ServerConfig(port: port, publicHost: 'localhost', publicPort: port, publicScheme: 'http'),
      database: dataPath == null
          ? null
          : PostgresDatabaseConfig.embedded(
              dataPath: dataPath,
              name: 'serverpod_offline_files_benchmark',
              maxConnectionCount: DatabaseConfig.defaultMaxConnectionCount,
            ),
      sessionLogs: dataPath == null ? null : config.sessionLogs.copyWith(consoleEnabled: false),
    ),
    authenticationHandler: (session, token) async {
      final account = token.split(' ').last;
      return _accounts.contains(account) ? AuthenticationInfo(account, <Scope>{}, authId: account) : null;
    },
  );
  S3CompatCloudStorage? storage;
  if (files.storageId == 'test-s3') {
    storage = S3CompatCloudStorage(
      storageId: files.storageId,
      accessKey: 'localtest',
      secretKey: 'localtestonly',
      bucket: 'offline-files',
      region: 'us-east-1',
      public: false,
      endpoints: CustomEndpointConfig(
        baseUri: Uri(scheme: 'http', host: '127.0.0.1', port: s3Port!, path: '/'),
      ),
      uploadStrategy: PresignedPutUploadStrategy(),
    );
    pod.addCloudStorage(storage);
  }
  pod.configureOfflineFiles(files);
  await pod.start(runInGuardedZone: false);
  final commands = ReceivePort();
  ready.send((port, commands.sendPort));
  await for (final command in commands) {
    final (action, answer) = command as (Future<Object?> Function(Session session)?, SendPort);
    if (action == null) {
      commands.close();
      await pod.shutdown(exitProcess: false);
      storage?.close();
      answer.send((null, null));
      return;
    }
    final session = await pod.createSession(enableLogging: false);
    try {
      answer.send((await action(session), null));
    } catch (error) {
      answer.send((null, '$error'));
    } finally {
      await session.close();
    }
  }
}

/// A disposable, loopback-only S3 service. Leave unset for database storage.
final s3Port = switch (Platform.environment['OFFLINE_FILES_S3_PORT']) {
  null => null,
  final value => int.parse(value),
};
const s3LinkDuration = Duration(seconds: 4);

/// The server for all tests of the file that calls this.
TestServer Function() useTestServer() {
  late TestServer server;
  setUpAll(() async {
    if (s3Port == null) {
      server = await TestServer.start();
    } else {
      // Maintenance must never see reservations from another storage backend.
      final directory = await Directory.systemTemp.createTemp('offline-files-s3-');
      addTearDown(() => directory.delete(recursive: true));
      server = await TestServer.start(
        dataPath: directory.path,
        files: const OfflineFilesConfig(
          storageId: 'test-s3',
          linkDuration: s3LinkDuration,
          maxFileSize: testMaxFileSize,
          maxSpaceSize: testMaxSpaceSize,
          references: fileReferences,
        ),
      );
    }
    addTearDown(server.stop);
  });
  return () => server;
}
