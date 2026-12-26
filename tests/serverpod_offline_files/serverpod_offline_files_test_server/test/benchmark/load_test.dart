/// Runs the program itself, as it starts more processes of its own. Each compiles it first, which takes long in CI.
@Timeout(Duration(minutes: 3))
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:test/test.dart';

void main() {
  // For all temporary files of the program.
  late Directory temporary;

  setUp(() async => temporary = await Directory.systemTemp.createTemp('load_'));
  tearDown(() => temporary.delete(recursive: true));

  Future<Process> start(List<String> arguments) => Process.start(
    Platform.resolvedExecutable,
    ['run', 'benchmark/load.dart', ...arguments],
    environment: {'TMPDIR': temporary.path},
  );

  test('all devices send and receive their files, and nothing is left', () async {
    final report = File(path.join(temporary.path, 'report.json'));
    final process = await start([
      '--devices=4',
      '--files=2',
      '--size=1024',
      '--processes=2',
      '--save=${report.path}',
    ]);
    final output = process.stdout.transform(utf8.decoder).join();
    final errors = process.stderr.transform(utf8.decoder).join();
    expect(await process.exitCode, 0, reason: '${await output}\n${await errors}');

    final steps = (jsonDecode(await report.readAsString()) as List<Object?>).cast<Map<String, Object?>>();
    expect([for (final step in steps) (step['devices'], step['failure'])], [(4, null)]);
    final calls = {
      for (final result in (steps.single['results']! as List<Object?>).cast<Map<String, Object?>>())
        for (final MapEntry(:key, :value) in (result['calls']! as Map<String, Object?>).entries)
          key: (value! as Map<String, Object?>)['succeeded'],
    };
    expect(calls, containsPair('confirmUpload', 8));
    expect(calls, containsPair('download', 8));
    expect(await output, contains('| 4 | download |'));
    expect([for (final file in temporary.listSync()) path.basename(file.path)], ['report.json']);
  });

  test('nothing is left after an interruption', () async {
    final process = await start(['--devices=4', '--files=50', '--processes=2']);
    final output = process.stdout.transform(utf8.decoder).join();
    // The server and the devices run by then.
    await process.stderr
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .firstWhere((line) => line.endsWith('upload'));
    process.kill();
    expect(await process.exitCode, isNot(0));
    expect(await output, contains('Interrupted'));
    expect(temporary.listSync(), isEmpty);
  }, testOn: '!windows');
}
