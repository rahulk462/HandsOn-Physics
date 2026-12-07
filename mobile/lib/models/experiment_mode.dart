/// The experiments the app supports.
///
/// [wireName] is the exact string used in `docs/protocol.md`.
enum ExperimentMode {
  freeFall('free_fall', 'Free fall'),
  ramp('ramp', 'Inclined ramp'),
  pendulum('pendulum', 'Pendulum'),
  collision('collision', 'Collision', twoObjects: true),
  momentum('momentum', 'Momentum', twoObjects: true),
  energy('energy', 'Energy'),
  circularMotion('circular_motion', 'Circular motion'),
  rotation('rotation', 'Rolling race'),
  waves('waves', 'Standing waves'),
  sound('sound', 'Sound'),
  optics('optics', 'Lenses and mirrors');

  const ExperimentMode(this.wireName, this.label, {this.twoObjects = false});

  final String wireName;
  final String label;

  /// Setup marks two objects and the backend follows both. The experiment's
  /// own `twoObjects` matches it (checked in the catalog test).
  final bool twoObjects;

  static ExperimentMode fromWire(String value) =>
      ExperimentMode.values.firstWhere(
        (m) => m.wireName == value,
        orElse: () => ExperimentMode.ramp,
      );
}
