import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'src/run.dart';

const _serverpodVersion = '4.2.0';

/// Generates the code of Serverpod, and makes passwords for the local databases. Run it after a checkout and
/// after a change to a model or an endpoint. Commit what it changes in packages/.
Future<void> main() => runScript(() async {
  await run('flutter', ['pub', 'get']);
  await _checkServerpodVersion();
  // The module first, as the code of the others uses it.
  await run('serverpod', ['generate'], directory: 'packages/serverpod_offline_files_server');
  await run('serverpod', ['generate'], directory: 'tests/serverpod_offline_files/serverpod_offline_files_test_server');
  await run('serverpod', ['generate'], directory: 'examples/offline_files/attachment_demo_server');
  await _createPasswords('examples/offline_files/attachment_demo_server');
  await _createPasswords('tests/serverpod_offline_files/serverpod_offline_files_test_server');
});

/// Another version would generate code the packages do not fit.
Future<void> _checkServerpodVersion() async {
  final result = await Process.run('serverpod', ['version'], runInShell: Platform.isWindows);
  if (!'${result.stdout}'.contains(_serverpodVersion)) {
    throw StateError('Install the Serverpod CLI $_serverpodVersion: dart install serverpod_cli $_serverpodVersion');
  }
}

/// Random ones, for the servers on this computer only. Keeps those there are, and adds what is missing.
Future<void> _createPasswords(String server) async {
  final random = Random.secure();
  String password() => base64UrlEncode([for (var i = 0; i < 24; i++) random.nextInt(256)]);
  final file = File('$server/config/passwords.yaml');
  final lines = file.existsSync()
      ? await file.readAsLines()
      : ['# Made by tool/bootstrap.dart. Not for a server others can reach.'];
  for (final mode in const ['development', 'test']) {
    if (!lines.contains('$mode:')) lines.addAll(['', '$mode:']);
    final start = lines.indexOf('$mode:') + 1;
    // Up to the next one that is not indented.
    final end = lines.indexWhere((line) => line.isNotEmpty && !line.startsWith(' '), start);
    final section = lines.sublist(start, end < 0 ? null : end);
    lines.insertAll(start, [
      for (final name in const ['database', 'serviceSecret', 'emailSecretHashPepper', 'serverSideSessionKeyHashPepper'])
        if (!section.any((line) => line.trimLeft().startsWith('$name:'))) "  $name: '${password()}'",
    ]);
  }
  await file.writeAsString('${lines.join('\n').trimRight()}\n');
}
