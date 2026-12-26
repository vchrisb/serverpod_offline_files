/// Runs the processes of the load benchmark, and measures them from outside.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'load_processes.dart';

class const LoadOptions({
  /// Each device sends that many, and receives those of the other device of its account.
  required final int files,
  required final int size,

  /// One alone would be busy before the server is.
  required final int processes,
  required final Duration timeout,
}) {
  Map<String, int> toJson() => {'files': files, 'size': size, 'processes': processes};
}

/// The calls of one name in a phase.
class const LoadCalls({required final List<int> microseconds, required final int failed}) {
  /// In milliseconds, for a [part] of the calls that succeeded, or null without any.
  double? percentile(double part) {
    if (microseconds.isEmpty) return null;
    final sorted = [...microseconds]..sort();
    return sorted[((sorted.length - 1) * part).round()] / 1000;
  }

  Map<String, Object?> toJson() => {
    'succeeded': microseconds.length,
    'failed': failed,
    'medianMs': percentile(0.5),
    'p99Ms': percentile(0.99),
  };
}

/// What a phase took, from its start until the last device was done.
class const LoadResult({
  required final LoadPhase phase,
  required final Duration time,

  /// Files for a transfer, and devices for all else.
  required final int count,
  required final Map<String, LoadCalls> calls,

  /// Processors in use on average, by group of processes. Empty where `ps` is missing.
  required final Map<String, double> processors,
  required final Map<String, int> megabytes,
}) {
  double get perSecond => count / (time.inMicroseconds / Duration.microsecondsPerSecond);

  int get failedCalls => calls.values.fold(0, (sum, calls) => sum + calls.failed);

  Map<String, Object?> toJson() => {
    'phase': phase.label,
    'seconds': time.inMilliseconds / 1000,
    'perSecond': perSecond,
    'calls': calls,
    'processors': processors,
    'megabytes': megabytes,
  };
}

/// All phases with one number of devices, or those before the [failure].
class LoadStep(final int devices, final LoadOptions options) {
  final List<LoadResult> results = [];
  String? failure;

  Map<String, Object?> toJson() => {
    'devices': devices,
    'options': options,
    'results': results,
    'failure': failure,
  };
}

/// Measures one number of devices after the other, each with an empty database, up to the first that fails.
/// Leaves nothing behind, also when interrupted.
Future<void> runLoad(List<int> steps, LoadOptions options, {required void Function(LoadStep step) onStep}) async {
  final interrupted = Completer<Never>();
  // It may come when nothing waits for it.
  interrupted.future.ignore();
  final signals = [
    for (final signal in [ProcessSignal.sigint, if (!Platform.isWindows) ProcessSignal.sigterm])
      signal.watch().listen((_) {
        if (!interrupted.isCompleted) interrupted.completeError(StateError('Interrupted'));
      }),
  ];
  try {
    for (final devices in steps) {
      final step = LoadStep(devices, options);
      try {
        await _runStep(step, interrupted.future);
      } on Object catch (error) {
        step.failure = '$error';
      }
      onStep(step);
      if (step.failure != null || interrupted.isCompleted) return;
    }
  } finally {
    for (final signal in signals) {
      await signal.cancel();
    }
  }
}

Future<void> _runStep(LoadStep step, Future<Never> interrupted) async {
  final options = step.options;
  // PostgreSQL has a socket in there, whose path may not have much more than 100 characters.
  final directory = await Directory.systemTemp.createTemp('files_load_');
  final deviceDirectory = await Directory('${directory.path}/devices').create();
  final dataPath = '${directory.path}/pg';
  _Child? server;
  final workers = <_Child>[];
  try {
    server = await _Child.start(['server', dataPath, '${step.devices ~/ 2}']);
    final ready = await Future.any([server.answer(), interrupted]);
    final accounts = (ready['accounts']! as List<Object?>).cast<String>();
    final processes = options.processes < step.devices ? options.processes : step.devices;
    for (var i = 0; i < processes; i++) {
      workers.add(
        await _Child.start(
          ['devices', '${ready['port']}', '${options.files}', '${options.size}'],
          temporary: deviceDirectory,
        ),
      );
    }
    for (final phase in LoadPhase.values) {
      stderr.writeln('${step.devices} devices: ${phase.label}');
      final usage = _Usage(server.pid, {for (final worker in workers) worker.pid}, dataPath);
      final lowMemory = Completer<Never>();
      final watch = Stopwatch()..start();
      final sampler = Timer.periodic(const Duration(seconds: 1), (_) {
        usage.sample();
        if (_isMemoryLow() && !lowMemory.isCompleted) {
          lowMemory.completeError(StateError('This computer runs out of memory'));
        }
      });
      final List<Map<String, Object?>> answers;
      try {
        for (final (i, worker) in workers.indexed) {
          worker.tell({
            'phase': phase.name,
            if (phase == LoadPhase.open)
              'accounts': [for (var device = i; device < step.devices; device += processes) accounts[device ~/ 2]],
          });
        }
        answers = await Future.any([
          Future.wait([for (final worker in workers) worker.answer()]),
          lowMemory.future,
          interrupted,
        ]).timeout(options.timeout, onTimeout: () => throw StateError('"${phase.label}" takes too long'));
      } finally {
        sampler.cancel();
      }
      final time = (watch..stop()).elapsed;
      usage.sample();
      for (final answer in answers) {
        if (answer['failure'] case final failure?) throw StateError('"${phase.label}" failed: $failure');
      }
      final isTransfer = phase == LoadPhase.upload || phase == LoadPhase.download;
      step.results.add(
        LoadResult(
          phase: phase,
          time: time,
          count: isTransfer ? step.devices * options.files : step.devices,
          calls: _mergeCalls(answers),
          processors: usage.processors(time),
          megabytes: usage.megabytes,
        ),
      );
    }
  } finally {
    // The server last, as devices would go on trying to reach it.
    await Future.wait([for (final worker in workers) worker.stop()]);
    await server?.stop();
    await directory.delete(recursive: true);
  }
}

Map<String, LoadCalls> _mergeCalls(List<Map<String, Object?>> answers) {
  final microseconds = <String, List<int>>{};
  final failures = <String, int>{};
  for (final answer in answers) {
    final calls = answer['calls']! as Map<String, Object?>;
    for (final MapEntry(key: name, :value) in (calls['microseconds']! as Map<String, Object?>).entries) {
      (microseconds[name] ??= []).addAll((value! as List<Object?>).cast());
    }
    for (final MapEntry(key: name, :value) in (calls['failures']! as Map<String, Object?>).entries) {
      failures.update(name, (count) => count + (value! as int), ifAbsent: () => value! as int);
    }
  }
  return {
    for (final name in {...microseconds.keys, ...failures.keys})
      name: LoadCalls(microseconds: microseconds[name] ?? const [], failed: failures[name] ?? 0),
  };
}

/// This program again, as another process.
class _Child._(final Process _process, final StreamIterator<String> _answers, final List<String> _output) {
  static Future<_Child> start(List<String> arguments, {Directory? temporary}) async {
    final script = Platform.script.toFilePath();
    final process = await Process.start(
      Platform.resolvedExecutable,
      // Compiled, the executable is the program itself.
      [
        if (script.endsWith('.dart')) ...['run', script],
        childArgument,
        ...arguments,
      ],
      environment: temporary == null ? null : {'TMPDIR': temporary.path, 'TEMP': temporary.path, 'TMP': temporary.path},
    );
    // Writing to one that has ended already.
    process.stdin.done.ignore();
    final output = <String>[];
    void keep(String line) {
      output.add(line);
      if (output.length > 20) output.removeAt(0);
    }

    Stream<String> lines(Stream<List<int>> bytes) =>
        bytes.transform(const Utf8Decoder(allowMalformed: true)).transform(const LineSplitter());
    lines(process.stderr).listen(keep);
    final answers = lines(process.stdout).where((line) {
      if (line.startsWith(answerMark)) return true;
      keep(line);
      return false;
    });
    return _Child._(process, StreamIterator(answers), output);
  }

  int get pid => _process.pid;

  void tell(Map<String, Object?> command) => _process.stdin.writeln(jsonEncode(command));

  Future<Map<String, Object?>> answer() async {
    if (await _answers.moveNext()) {
      return jsonDecode(_answers.current.substring(answerMark.length)) as Map<String, Object?>;
    }
    throw StateError('A process ended with ${await _process.exitCode}:\n${_output.join('\n')}');
  }

  /// It ends with its stdin. One that does not is killed.
  Future<void> stop() async {
    unawaited(_process.stdin.close().catchError((Object _) {}));
    await _process.exitCode.timeout(
      const Duration(seconds: 30),
      onTimeout: () {
        _process.kill(ProcessSignal.sigkill);
        return _process.exitCode;
      },
    );
  }
}

/// Processor time and memory of the server, its database and the devices, as `ps` has them.
class _Usage(final int _server, final Set<int> _devices, final String _dataPath) {
  this : _before = {} {
    _before.addAll(sample());
  }

  final Map<String, double> _before;
  Map<String, double> _seconds = {};

  /// The most there was at once.
  final Map<String, int> megabytes = {};

  /// Without what connections of the database had used that are closed by now.
  Map<String, double> processors(Duration time) => {
    for (final MapEntry(key: group, value: seconds) in _seconds.entries)
      group: ((seconds - (_before[group] ?? 0)) / (time.inMicroseconds / Duration.microsecondsPerSecond)).clamp(
        0,
        double.infinity,
      ),
  };

  Map<String, double> sample() {
    if (Platform.isWindows) return const {};
    final parents = <int, int>{};
    final own = <int, ({double seconds, int kilobytes})>{};
    final groups = <int, String>{};
    final output = Process.runSync('ps', ['-axo', 'pid=,ppid=,time=,rss=,command=']).stdout as String;
    for (final line in const LineSplitter().convert(output)) {
      final [pid, parent, time, memory, ...command] = line.trim().split(RegExp(r'\s+'));
      final id = int.parse(pid);
      parents[id] = int.parse(parent);
      own[id] = (seconds: _parseTime(time), kilobytes: int.parse(memory));
      if (command.isNotEmpty && command.first.endsWith('postgres') && command.contains(_dataPath)) {
        groups[id] = 'database';
      }
    }
    groups[_server] = 'server';
    for (final id in _devices) {
      groups[id] = 'devices';
    }
    // `dart run` and PostgreSQL start further processes.
    String? groupOf(int? id) => id == null || id == 0 ? null : groups[id] ?? groupOf(parents[id]);
    final seconds = <String, double>{};
    final kilobytes = <String, int>{};
    for (final MapEntry(key: id, value: usage) in own.entries) {
      final group = groupOf(id);
      if (group == null) continue;
      seconds.update(group, (sum) => sum + usage.seconds, ifAbsent: () => usage.seconds);
      kilobytes.update(group, (sum) => sum + usage.kilobytes, ifAbsent: () => usage.kilobytes);
    }
    for (final MapEntry(key: group, :value) in kilobytes.entries) {
      final now = value ~/ 1024;
      if (now > (megabytes[group] ?? 0)) megabytes[group] = now;
    }
    return _seconds = seconds;
  }

  /// `[[days-]hours:]minutes:seconds`.
  static double _parseTime(String time) {
    final parts = time.split('-');
    final days = parts.length == 2 ? int.parse(parts.first) : 0;
    return days * Duration.secondsPerDay + parts.last.split(':').fold(0, (sum, part) => sum * 60 + double.parse(part));
  }
}

/// Whether the system asks programs to use less, or has hardly any left. Other programs would suffer.
bool _isMemoryLow() {
  if (Platform.isMacOS) {
    final level = Process.runSync('sysctl', ['-n', 'kern.memorystatus_vm_pressure_level']).stdout as String;
    // 1 is normal, 2 a warning and 4 critical.
    return (int.tryParse(level.trim()) ?? 1) > 1;
  }
  if (Platform.isLinux) {
    final info = File('/proc/meminfo').readAsStringSync();
    int? kilobytes(String name) => switch (RegExp('^$name: +([0-9]+)', multiLine: true).firstMatch(info)) {
      final match? => int.parse(match[1]!),
      null => null,
    };
    if ((kilobytes('MemAvailable'), kilobytes('MemTotal')) case (final available?, final total?)) {
      return available < total / 20;
    }
  }
  return false;
}

String formatSteps(List<LoadStep> steps) => [
  '| Devices | Phase | Time | Per second | Failed calls | Server | Database | Devices use |',
  '| --- | --- | --- | --- | --- | --- | --- | --- |',
  for (final step in steps)
    for (final result in step.results)
      '| ${step.devices} | ${result.phase.label} | ${(result.time.inMilliseconds / 1000).toStringAsFixed(1)} s '
          '| ${result.perSecond.round()} | ${result.failedCalls} | ${_formatUsage(result, 'server')} '
          '| ${_formatUsage(result, 'database')} | ${_formatUsage(result, 'devices')} |',
  for (final step in steps)
    if (step.failure case final failure?) '\n${step.devices} devices failed: $failure',
].join('\n');

String _formatUsage(LoadResult result, String group) => switch ((result.processors[group], result.megabytes[group])) {
  (final processors?, final megabytes?) => '${processors.toStringAsFixed(2)} CPU, $megabytes MB',
  _ => '-',
};
