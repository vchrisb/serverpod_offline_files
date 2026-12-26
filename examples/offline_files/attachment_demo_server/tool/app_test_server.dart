import 'dart:io';

import 'package:attachment_demo_server/server.dart';
import 'package:serverpod/serverpod.dart';

/// Runs a server with an empty database until its input ends, on the port given or on a free one, for the
/// tests in `attachment_demo_flutter/test_server`.
Future<void> main(List<String> args) async {
  var port = args.isEmpty ? 0 : int.parse(args.single);
  if (port == 0) {
    // Links to files have the port, so it has to be known before.
    final free = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    port = free.port;
    await free.close();
  }
  final directory = await Directory.systemTemp.createTemp('attachment_demo_');
  final pod = await run(
    ['--mode', 'test', '--apply-migrations'],
    configOverride: (config) => config.copyWith(
      apiServer: ServerConfig(port: port, publicHost: 'localhost', publicPort: port, publicScheme: 'http'),
      database: PostgresDatabaseConfig.embedded(
        dataPath: '${directory.path}/pg',
        name: 'attachment_demo_test',
        maxConnectionCount: DatabaseConfig.defaultMaxConnectionCount,
      ),
    ),
  );
  stdout.writeln('port $port');
  await stdin.drain<void>();
  await pod.shutdown(exitProcess: false);
  await directory.delete(recursive: true);
  exit(0);
}
