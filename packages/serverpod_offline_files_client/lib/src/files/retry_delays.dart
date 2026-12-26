import 'dart:math';

/// How long to wait after failures: twice as long each time, and never at the same time as all other
/// devices.
class RetryDelays {
  /// From [first] up to [longest]. Tests supply [random] to get the same delays each time.
  RetryDelays({
    this.first = const Duration(seconds: 2),
    this.longest = const Duration(minutes: 5),
    Random? random,
  }) : _random = random ?? Random();

  /// The full delay after the first failure. The actual one is between half of it and all of it.
  final Duration first;

  /// The limit of the full delay, however many failures there were.
  final Duration longest;

  final Random _random;

  /// After the failure with the number [failures], from 1.
  Duration after(int failures) {
    final full = min(first.inMicroseconds * pow(2, min(failures - 1, 30)), longest.inMicroseconds);
    return Duration(microseconds: (full * (0.5 + _random.nextDouble() / 2)).round());
  }
}
