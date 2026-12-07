import 'dart:math' as math;

import 'telemetry_buffer.dart';

/// Standard gravity, the same value the backend uses.
const double standardGravity = 9.81;

/// One measured quantity next to what the textbook model predicts for it.
///
/// Worked out in the browser from what the backend already sends, so a
/// student sees straight away whether the run agrees with theory.
class TheoryCheck {
  const TheoryCheck({
    required this.symbol,
    required this.quantity,
    required this.model,
    required this.unit,
    required this.spokenUnit,
    this.measured,
    this.predicted,
    this.waitingFor = '',
  });

  /// Textbook symbol of the compared quantity, such as `a` or `T`.
  final String symbol;
  final String quantity;

  /// The prediction as a formula, such as `a = g sin θ`.
  final String model;
  final String unit;
  final String spokenUnit;
  final double? measured;
  final double? predicted;

  /// What the student should do while either number is missing.
  final String waitingFor;

  bool get ready => measured != null && predicted != null;

  /// How far the measurement is from the prediction, in percent.
  double? get percentOff {
    final m = measured, p = predicted;
    if (m == null || p == null || p == 0) return null;
    return (m - p).abs() / p.abs() * 100;
  }
}

/// Below this speed the object counts as at rest, in m/s.
const double _movingSpeed = 0.1;

/// Fewest moving samples worth averaging.
const int _minSamples = 3;

/// Mean downward acceleration while the object is falling, in m/s².
double? fallingAcceleration(Iterable<TelemetrySample> samples) {
  final values = [
    for (final s in samples)
      if (s.velocity case final v? when v.y < -_movingSpeed)
        if (s.acceleration case final a?) -a.y,
  ];
  return _mean(values);
}

/// Mean size of the acceleration along the direction of travel, in m/s².
///
/// Uses the size so a ball rolled up the ramp and back counts both ways.
double? alongPathAcceleration(Iterable<TelemetrySample> samples) {
  final values = [
    for (final s in samples)
      if (s.velocity case final v? when v.length > _movingSpeed)
        if (s.acceleration case final a?) a.dot(v.normalized).abs(),
  ];
  return _mean(values);
}

/// Time for one full swing, from how often the object crosses the middle
/// of its horizontal range. Null until it has crossed three times.
double? swingPeriod(Iterable<TelemetrySample> samples) {
  final list = samples.toList(growable: false);
  if (list.length < 2 * _minSamples) return null;
  final centre =
      list.map((s) => s.position.x).reduce((a, b) => a + b) / list.length;
  final amplitude = list
      .map((s) => (s.position.x - centre).abs())
      .reduce(math.max);
  if (amplitude < 0.02) return null;

  // A band around the centre stops tracking jitter counting as a crossing.
  final band = 0.2 * amplitude;
  final crossings = <double>[];
  var side = 0;
  for (final s in list) {
    final offset = s.position.x - centre;
    final now = offset > band
        ? 1
        : offset < -band
        ? -1
        : 0;
    if (now == 0) continue;
    if (side != 0 && now != side) crossings.add(s.t);
    side = now;
  }
  // Crossings alternate direction, and the band shifts each direction's
  // timing the opposite way, so measure over whole swings only.
  final halves = (crossings.length - 1) ~/ 2 * 2;
  if (halves < 2) return null;
  return (crossings[halves] - crossings[0]) / (halves / 2);
}

double? _mean(List<double> values) {
  if (values.length < _minSamples) return null;
  return values.reduce((a, b) => a + b) / values.length;
}
