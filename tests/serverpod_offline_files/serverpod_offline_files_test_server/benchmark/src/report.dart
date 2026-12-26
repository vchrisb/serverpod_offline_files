/// What a run of the benchmarks has measured, and how it compares to an earlier one.
library;

import 'dart:ffi' show Abi;
import 'dart:io';

/// How much the scenarios transfer and store.
class const Load({
  /// For transfers of many files.
  final int smallFiles = 200,
  final int smallFileSize = 20 * 1024,

  /// For transfers of many bytes.
  final int largeFiles = 10,
  final int largeFileSize = 5 * 1024 * 1024,

  /// What a store or a space has already.
  final int storedFiles = 2000,

  /// What is added to those.
  final int newFiles = 20,
}) {
  Map<String, int> toJson() => {
    'smallFiles': smallFiles,
    'smallFileSize': smallFileSize,
    'largeFiles': largeFiles,
    'largeFileSize': largeFileSize,
    'storedFiles': storedFiles,
    'newFiles': newFiles,
  };
}

/// One scenario, measured several times.
class const Measurement({
  required final String name,
  required final List<double> milliseconds,

  /// How often the transport was called in one sample. Unlike the time, it does not depend on the computer.
  required final Map<String, int> calls,
}) {
  factory fromJson(Map<String, Object?> json) => Measurement(
    name: json['name']! as String,
    milliseconds: [for (final time in json['milliseconds']! as List<Object?>) (time! as num).toDouble()],
    calls: (json['calls']! as Map<String, Object?>).cast(),
  );

  List<double> get _sorted => [...milliseconds]..sort();

  double get fastest => _sorted.first;

  double get slowest => _sorted.last;

  double get median {
    final sorted = _sorted;
    final middle = sorted.length ~/ 2;
    return sorted.length.isOdd ? sorted[middle] : (sorted[middle - 1] + sorted[middle]) / 2;
  }

  Map<String, Object?> toJson() => {'name': name, 'milliseconds': milliseconds, 'calls': calls};
}

class const Report({
  /// The kind of computer. Times of another one cannot be compared.
  required final String machine,
  required final String dart,
  required final Map<String, int> load,
  required final List<Measurement> measurements,
}) {
  factory here({required Load load, required List<Measurement> measurements}) => Report(
    machine: '${Abi.current()}, ${Platform.numberOfProcessors} processors',
    dart: Platform.version.split(' ').first,
    load: load.toJson(),
    measurements: measurements,
  );

  factory fromJson(Map<String, Object?> json) => Report(
    machine: json['machine']! as String,
    dart: json['dart']! as String,
    load: (json['load']! as Map<String, Object?>).cast(),
    measurements: [
      for (final measurement in json['measurements']! as List<Object?>)
        Measurement.fromJson(measurement! as Map<String, Object?>),
    ],
  );

  Map<String, Object?> toJson() => {
    'machine': machine,
    'dart': dart,
    'load': load,
    'measurements': [for (final measurement in measurements) measurement.toJson()],
  };

  @override
  String toString() => [
    '$machine, Dart $dart',
    '',
    '| Scenario | Median | Fastest | Slowest | Calls |',
    '| --- | --- | --- | --- | --- |',
    for (final measurement in measurements)
      '| ${measurement.name} | ${_format(measurement.median)} | ${_format(measurement.fastest)} '
          '| ${_format(measurement.slowest)} | ${_formatCalls(measurement.calls)} |',
  ].join('\n');
}

/// How one scenario changed.
class const Change(final Measurement before, final Measurement after, {required final double tolerance}) {
  /// 0.1 if it takes a tenth longer.
  double get slowdown => after.median / before.median - 1;

  /// Whether the median is beyond the tolerance, and not only because of a few slow samples.
  bool get isSlower => slowdown > tolerance && after.fastest > before.median;

  /// Any more is a change of the protocol or of the scheduling, and never noise.
  bool get hasMoreCalls => after.calls.entries.any((call) => call.value > (before.calls[call.key] ?? 0));

  bool get isRegression => isSlower || hasMoreCalls;

  @override
  String toString() {
    final percent = (slowdown * 100).round();
    final verdict = [
      if (isSlower) 'slower',
      if (hasMoreCalls) 'more calls: ${_formatCalls(before.calls)} before, ${_formatCalls(after.calls)} now',
      if (!isRegression) 'ok',
    ].join(', ');
    return '| ${after.name} | ${_format(before.median)} | ${_format(after.median)} '
        '| ${percent > 0 ? '+' : ''}$percent% | $verdict |';
  }
}

/// What both reports have, in the order of [after]. Throws an [ArgumentError] if they cannot be compared.
List<Change> compare(Report before, Report after, {double tolerance = 0.25}) {
  if (before.machine != after.machine) {
    throw ArgumentError('Measured on another kind of computer: ${before.machine}, and now ${after.machine}');
  }
  final names = {...before.load.keys, ...after.load.keys};
  if (names.any((name) => before.load[name] != after.load[name])) {
    throw ArgumentError('Measured with another load: ${before.load}, and now ${after.load}');
  }
  final earlier = {for (final measurement in before.measurements) measurement.name: measurement};
  return [
    for (final measurement in after.measurements)
      if (earlier[measurement.name] case final before?) Change(before, measurement, tolerance: tolerance),
  ];
}

String formatChanges(List<Change> changes) => [
  '| Scenario | Before | Now | Change | |',
  '| --- | --- | --- | --- | --- |',
  ...changes,
].join('\n');

String _format(double milliseconds) => '${milliseconds.toStringAsFixed(milliseconds < 100 ? 1 : 0)} ms';

String _formatCalls(Map<String, int> calls) =>
    calls.isEmpty ? '-' : calls.entries.map((call) => '${call.value} ${call.key}').join(', ');
