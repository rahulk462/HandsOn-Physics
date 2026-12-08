import '../models/experiment_mode.dart';
import '../models/physics_state.dart';
import '../state/telemetry_buffer.dart';
import '../state/theory_check.dart';
import 'circular_motion.dart';
import 'collision.dart';
import 'energy.dart';
import 'experiment.dart';
import 'free_fall.dart';
import 'momentum.dart';
import 'optics.dart';
import 'pendulum.dart';
import 'ramp.dart';
import 'rotation.dart';
import 'sound.dart';
import 'waves.dart';

export 'experiment.dart';

/// Every experiment, in the order the home screen lists them.
///
/// To add one, write its file in this folder and add it here. Its number
/// on the home screen is its place in this list.
const List<Experiment> experiments = [
  FreeFall(),
  Ramp(),
  Pendulum(),
  Collision(),
  Momentum(),
  Energy(),
  CircularMotion(),
  Rotation(),
  Sound(),
];

/// Experiments taken off the home screen, the lessons and the experiment
/// picker. Their code, lesson and lab screen are kept so they can come
/// back: move one into [experiments] and renumber the lessons to restore it.
const List<Experiment> archivedExperiments = [Waves(), Optics()];

/// The experiment for [mode], archived or not.
Experiment experimentFor(ExperimentMode mode) => experiments
    .followedBy(archivedExperiments)
    .firstWhere((e) => e.mode == mode);

extension ExperimentCatalog on Experiment {
  /// Two digits, such as `01`, from its place in [experiments].
  String get number =>
      (experiments.indexOf(this) + 1).toString().padLeft(2, '0');
}

/// Compares the latest run with the model for [mode].
TheoryCheck theoryCheck({
  required ExperimentMode mode,
  required bool slidingBody,
  required PhysicsState? latest,
  required Iterable<TelemetrySample> samples,
}) => experimentFor(mode)
    .checkTheory(slidingBody: slidingBody, latest: latest, samples: samples);
