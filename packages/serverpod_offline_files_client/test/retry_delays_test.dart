import 'dart:math';

import 'package:serverpod_offline_files_client/serverpod_offline_files_client.dart';
import 'package:test/test.dart';

void main() {
  test('grow with each failure, up to the longest', () {
    final delays = RetryDelays(random: Random(1));
    for (final (failures, seconds) in [(1, 2), (2, 4), (3, 8), (8, 256), (9, 300), (1000, 300)]) {
      final delay = delays.after(failures);
      expect(delay, lessThanOrEqualTo(Duration(seconds: seconds)));
      expect(delay, greaterThanOrEqualTo(Duration(seconds: seconds) ~/ 2));
    }
  });

  test('differ', () {
    final delays = RetryDelays();
    expect({for (var i = 0; i < 10; i++) delays.after(5)}, hasLength(greaterThan(1)));
  });
}
