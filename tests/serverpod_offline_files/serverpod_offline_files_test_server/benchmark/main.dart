import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';
import 'package:serverpod_offline_files_server/serverpod_offline_files_server.dart' show OfflineFilesConfig;

import '../test/support/test_server.dart';
import 'src/report.dart';
import 'src/scenarios.dart';

final _parser = ArgParser()
  ..addOption('save', valueHelp: 'file', help: 'Write the report there, to compare a later run with.')
  ..addOption('compare', valueHelp: 'file', help: 'Compare with that report, and exit with 1 if something got worse.')
  ..addOption('tolerance', valueHelp: 'part', defaultsTo: '0.25', help: 'How much slower is still fine.')
  ..addOption('samples', valueHelp: 'number', defaultsTo: '7', help: 'How often to measure each scenario.')
  ..addOption('only', valueHelp: 'text', defaultsTo: '', help: 'Only the scenarios with this in their name.')
  ..addFlag('help', abbr: 'h', negatable: false);

/// Measures the module, with a server and a database of its own.
Future<void> main(List<String> arguments) async {
  final String? save;
  final Report? before;
  final double tolerance;
  final int samples;
  final List<String> names;
  try {
    final options = _parser.parse(arguments);
    if (options.flag('help')) {
      stdout.writeln(_parser.usage);
      return;
    }
    save = options.option('save');
    // Before measuring, which takes a while.
    before = switch (options.option('compare')) {
      final file? => Report.fromJson(jsonDecode(await File(file).readAsString()) as Map<String, Object?>),
      null => null,
    };
    tolerance = double.parse(options.option('tolerance')!);
    samples = int.parse(options.option('samples')!);
    if (samples < 1) throw const FormatException('At least one sample is needed');
    names = [...scenarios.keys.where((name) => name.contains(options.option('only')!))];
    if (names.isEmpty) throw const FormatException('No scenario has that in its name');
    // Throws if the two cannot be compared at all.
    if (before != null) compare(before, Report.here(load: const Load(), measurements: const []));
  } on Object catch (error) {
    stderr.writeln('$error\n\n${_parser.usage}');
    exit(64);
  }

  final report = Report.here(load: const Load(), measurements: await _measure(names, samples));
  stdout.writeln('\n$report');
  if (save != null) {
    await File(save).create(recursive: true);
    await File(save).writeAsString('${const JsonEncoder.withIndent('  ').convert(report)}\n');
  }
  if (before == null) exit(0);
  final changes = compare(before, report, tolerance: tolerance);
  stdout.writeln('\n${formatChanges(changes)}');
  final compared = {for (final change in changes) change.after.name};
  for (final name in names) {
    if (!compared.contains(name)) stdout.writeln('Not measured before: $name');
  }
  exit(changes.any((change) => change.isRegression) ? 1 : 0);
}

/// With an empty database, as one that has grown over many runs would be slower.
Future<List<Measurement>> _measure(List<String> names, int samples) async {
  final directory = await Directory.systemTemp.createTemp('offline_files_');
  try {
    final server = await TestServer.start(
      files: const OfflineFilesConfig(references: fileReferences),
      dataPath: '${directory.path}/pg',
    );
    try {
      final bench = Bench(server, const Load());
      return [
        for (final name in names) await _announced(name, () => measure(name, bench, samples: samples)),
      ];
    } finally {
      await server.stop();
    }
  } finally {
    await directory.delete(recursive: true);
  }
}

Future<T> _announced<T>(String name, Future<T> Function() action) {
  stderr.writeln('Measuring: $name');
  return action();
}
