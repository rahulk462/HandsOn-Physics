/// The shapes the rolling race compares, each with its I / (mR²).
///
/// [wireName] is the `rolling_shape` string in `docs/protocol.md`.
enum RollingShape {
  hoop('hoop', 'Hoop or ring', 'Hoop', 1.0, '1'),
  cylinder('cylinder', 'Solid disk or can', 'Disk', 0.5, '1/2'),
  sphere('sphere', 'Solid ball', 'Ball', 0.4, '2/5'),
  shell('shell', 'Hollow ball', 'Hollow ball', 2 / 3, '2/3');

  const RollingShape(
    this.wireName,
    this.label,
    this.shortLabel,
    this.inertiaFactor,
    this.fraction,
  );

  final String wireName;
  final String label;

  /// For the shape picker, where space is tight.
  final String shortLabel;

  /// I / (mR²): how much of its mass sits far from the axle.
  final double inertiaFactor;

  /// [inertiaFactor] as a textbook fraction, such as `1/2`.
  final String fraction;

  /// The fraction of g sin θ it rolls down a slope with, 1 / (1 + I/mR²).
  double get accelerationFactor => 1 / (1 + inertiaFactor);

  static RollingShape fromWire(String? value) => RollingShape.values.firstWhere(
    (s) => s.wireName == value,
    orElse: () => cylinder,
  );
}
