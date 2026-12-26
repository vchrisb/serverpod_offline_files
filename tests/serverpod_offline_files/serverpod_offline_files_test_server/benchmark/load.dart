import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';

import 'src/load_processes.dart';
import 'src/load_run.dart';

final _parser = ArgParser()
  ..addOption('devices', valueHelp: 'numbers', defaultsTo: '100,500,1000', help: 'How many, one step after the other.')
  ..addOption('files', valueHelp: 'number', defaultsTo: '4', help: 'How many each device sends, and receives.')
  ..addOption('size', valueHelp: 'bytes', defaultsTo: '20480', help: 'Of each file.')
  ..addOption('processes', valueHelp: 'number', defaultsTo: '8', help: 'How many the devices are spread over.')
  ..addOption('timeout', valueHelp: 'minutes', defaultsTo: '10', help: 'When to give up on a phase.')
  ..addOption('save', valueHelp: 'file', help: 'Write the results there, with the times of the calls.')
  ..addFlag('help', abbr: 'h', negatable: false);

/// Measures the server with many devices at once. It and the devices are processes of their own, which
/// start here too.
Future<void> main(List<String> arguments) async {
  if (arguments.firstOrNull == childArgument) return runChild(arguments.skip(1).toList());

  final List<int> steps;
  final LoadOptions options;
  final String? save;
  try {
    final parsed = _parser.parse(arguments);
    if (parsed.flag('help')) {
      stdout.writeln(_parser.usage);
      return;
    }
    int number(String name) {
      final value = int.parse(parsed.option(name)!);
      return value > 0 ? value : throw FormatException('--$name must be positive');
    }

    steps = [for (final count in parsed.option('devices')!.split(',')) int.parse(count)];
    if (steps.any((count) => count < 2 || count.isOdd)) {
      throw const FormatException('Two devices share an account, so --devices takes even numbers');
    }
    options = LoadOptions(
      files: number('files'),
      size: number('size'),
      processes: number('processes'),
      timeout: Duration(minutes: number('timeout')),
    );
    save = parsed.option('save');
  } on FormatException catch (error) {
    stderr.writeln('${error.message}\n\n${_parser.usage}');
    exit(64);
  }

  final results = <LoadStep>[];
  await runLoad(steps, options, onStep: results.add);
  stdout.writeln('\n${formatSteps(results)}');
  if (save != null) {
    await File(save).create(recursive: true);
    await File(save).writeAsString('${const JsonEncoder.withIndent('  ').convert(results)}\n');
  }
  exit(results.length < steps.length || results.any((step) => step.failure != null) ? 1 : 0);
}
