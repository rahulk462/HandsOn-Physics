import 'package:flutter/widgets.dart';

import '../features/learn/lesson.dart';
import '../models/experiment_mode.dart';
import '../models/physics_state.dart';
import '../state/telemetry_buffer.dart';
import '../state/theory_check.dart';
import 'how_it_works.dart';
import 'preview.dart';

export 'how_it_works.dart';

/// Everything the app knows about one experiment, in one place.
///
/// Each experiment is a subclass in its own file in this folder, listed
/// once in `catalog.dart`. Screens ask the catalog instead of switching on
/// [ExperimentMode], so adding an experiment means adding one file here
/// (plus the backend's mode). See `docs/adding-an-experiment.md`.
abstract class Experiment {
  const Experiment({
    required this.mode,
    required this.description,
    required this.equation,
    required this.conditions,
    required this.concepts,
    required this.question,
    required this.lesson,
    required this.stillTime,
    required this.trajectoryEnd,
    required this.howItWorks,
    this.twoObjects = false,
    this.lab,
    this.movingScenery = false,
    this.method = 'Camera tracking / SI measurements',
    this.nextStep = 'Next: select your object and calibrate the camera.',
  });

  /// The id the backend knows this experiment by.
  final ExperimentMode mode;

  /// One line for the home screen, such as "Follow a flight. Reveal gravity."
  final String description;

  /// The model's headline equation, shown on the home screen.
  final String equation;

  /// The simplifications the home preview assumes.
  final String conditions;

  /// The AP Physics ideas it covers, separated by slashes.
  final String concepts;

  /// The question a student answers by running it.
  final String question;

  /// Its learn page.
  final Lesson lesson;

  /// A moment in each preview loop that shows every arrow clearly, seconds.
  final double stillTime;

  /// How much of the preview loop the home diagram traces, seconds.
  final double trajectoryEnd;

  /// How this experiment's readouts, arrows and check are worked out. The
  /// learn page shows them between [measuringNotes] and [readingNotes].
  final List<HowItWorks> howItWorks;

  /// Every note on how it works, in the order the learn page shows them.
  List<HowItWorks> get allHowItWorks => [
    ...measuringNotes,
    ...howItWorks,
    ...readingNotes,
  ];

  /// Two tracked objects, so setup asks for both and the scene is wider.
  final bool twoObjects;

  /// Its own lab screen, for experiments measured without the tracker
  /// (a microphone, or marks on a photo). Null for tracked experiments,
  /// which go through setup and the camera overlay instead.
  final Widget Function()? lab;

  /// Whether [scenery] changes with time, so previews redraw it.
  final bool movingScenery;

  /// How it measures, for the home screen.
  final String method;

  /// What starting it leads to, under the home screen's start button.
  final String nextStep;

  String get label => mode.label;

  /// The simulated, physically consistent state at time [t] (seconds,
  /// looping), for previews. World metres with y up.
  PreviewWorld preview(double t, double massKg);

  /// The apparatus at time [t], drawn behind the preview.
  PreviewScenery scenery(double t);

  /// Draws the experiment's small symbol on a 40 x 40 canvas.
  void paintSymbol(Canvas canvas, Paint pen, Paint fill);

  /// What the model predicts next to what this run measured.
  TheoryCheck checkTheory({
    required bool slidingBody,
    required PhysicsState? latest,
    required Iterable<TelemetrySample> samples,
  });
}
