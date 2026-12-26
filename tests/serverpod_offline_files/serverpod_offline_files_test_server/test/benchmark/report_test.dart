import 'dart:convert';

import 'package:test/test.dart';

import '../../benchmark/src/report.dart';

Measurement _measurement(List<double> milliseconds, {String name = 'send', Map<String, int> calls = const {}}) =>
    Measurement(name: name, milliseconds: milliseconds, calls: calls);

Report _report(List<Measurement> measurements, {String machine = 'a', Load load = const Load()}) =>
    Report(machine: machine, dart: '3.14.4', load: load.toJson(), measurements: measurements);

Change _change(Measurement before, Measurement after) => compare(_report([before]), _report([after])).single;

void main() {
  test('the median is the middle, or between the two in the middle', () {
    expect(_measurement([9, 1, 2]).median, 2);
    expect(_measurement([9, 1, 2, 4]).median, 3);
  });

  test('a report survives being saved', () {
    final report = _report([
      _measurement([1.5, 2], calls: {'upload': 3}),
    ]);
    final saved = jsonEncode(report);
    expect(jsonEncode(Report.fromJson(jsonDecode(saved) as Map<String, Object?>)), saved);
  });

  test('slower than the tolerance is a regression, and less is not', () {
    final before = _measurement([100, 101, 102]);
    expect(_change(before, _measurement([120, 121, 122])).isRegression, isFalse);
    expect(_change(before, _measurement([130, 131, 132])).isRegression, isTrue);
    expect(_change(before, _measurement([50, 51, 52])).isRegression, isFalse);
  });

  test('a few slow samples are no regression', () {
    expect(_change(_measurement([100, 101, 102]), _measurement([100, 150, 160])).isRegression, isFalse);
  });

  test('more calls are a regression however fast they are', () {
    final before = _measurement([100], calls: {'upload': 2});
    expect(_change(before, _measurement([50], calls: {'upload': 3})).isRegression, isTrue);
    expect(_change(before, _measurement([50], calls: {'upload': 2, 'confirmed': 1})).isRegression, isTrue);
    expect(_change(before, _measurement([100], calls: {'upload': 1})).isRegression, isFalse);
  });

  test('a scenario only one report has is left out', () {
    final changes = compare(
      _report([
        _measurement([1], name: 'old'),
        _measurement([1]),
      ]),
      _report([
        _measurement([1]),
        _measurement([1], name: 'new'),
      ]),
    );
    expect([for (final change in changes) change.after.name], ['send']);
  });

  test('another computer or another load cannot be compared', () {
    expect(() => compare(_report([]), _report([], machine: 'b')), throwsArgumentError);
    expect(() => compare(_report([]), _report([], load: const Load(smallFiles: 1))), throwsArgumentError);
  });
}
