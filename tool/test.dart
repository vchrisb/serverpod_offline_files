import 'src/run.dart';

const _filesTests = 'tests/serverpod_offline_files/serverpod_offline_files_test_server';
const _demo = 'examples/offline_files';
const _packages = [
  'tests/serverpod_offline_files/serverpod_offline_files_test_client',
  _filesTests,
  'packages/serverpod_offline_files_client',
  'packages/serverpod_offline_files_server',
  '$_demo/attachment_demo_client',
  '$_demo/attachment_demo_server',
];

/// Analyzes the packages and runs their tests, and those of the demo, with an embedded PostgreSQL.
/// Needs what tool/bootstrap.dart makes.
Future<void> main() => runScript(() async {
  for (final package in _packages) {
    await run('dart', ['analyze', '--fatal-infos'], directory: package);
  }
  await run('dart', ['test'], directory: 'packages/serverpod_offline_files_client');
  await run('dart', ['test'], directory: _filesTests);
  await run('flutter', ['test', '--enable-impeller', 'test_server'], directory: '$_demo/attachment_demo_flutter');
});
