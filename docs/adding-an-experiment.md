# Adding an experiment

The app keeps everything it knows about an experiment in one file under
`mobile/lib/experiments/`. Each new one (circular motion and the rolling
race were added this way) follows these steps.

## In the app (`mobile/`)

1. Add a value to `ExperimentMode` in `lib/models/experiment_mode.dart`.
   Its wire name is the `mode` string the backend receives, such as
   `circular_motion`.
2. Copy `lib/experiments/free_fall.dart` to a new file and fill it in:
   - the home screen copy (`description`, `equation`, `conditions`,
     `concepts`, `question`),
   - `lesson`, the learn page (`Lesson` from `lib/features/learn/lesson.dart`),
   - `preview` and `scenery`, a looping simulation for the home screen
     and learn page, in metres with y up,
   - `paintSymbol`, a 40 x 40 line drawing for the experiment list,
   - `checkTheory`, what the model predicts next to what the run measured,
   - `howItWorks`, how its readouts, arrows and theory check are worked
     out, in words a student can follow (the shared notes in
     `how_it_works.dart` are added around them),
   - `twoObjects: true` if setup should ask for two objects.
   - `lab`, only for an experiment that does not track an object: a widget
     for its own screen (`lib/features/lab/`), which home and the learn
     page open instead of setup. Sound, waves and optics work this way and
     need no backend mode. `movingScenery: true` redraws `scenery` every
     frame, and `PreviewScenery.lines` draws strings, rays or wavefronts.
3. Add it to `experiments` in `lib/experiments/catalog.dart`. Its place in
   that list is its number on the home screen.
4. Run `dart format lib test`, `flutter analyze` and `flutter test`.
   `test/experiments/catalog_test.dart` checks that every mode has exactly
   one experiment, a lesson and a preview that stays on screen.

Readouts that only make sense for one experiment (the ramp's angle, the
pendulum's length) still live in `telemetry_panel.dart`. Add yours there
if the backend sends new `extras`. A choice the student makes during the
run, such as the ramp's block or ball and the rolling race's shape, also
goes there, with a field in `ExperimentSettings` and `SessionConfig` so
the backend hears about it.

## In the backend

1. Add the wire name to `EXPERIMENT_MODES` in
   `backend/cv_engine/pipeline.py`.
2. Teach `physics_engine/models.py` which forces act in the new mode, and
   `physics_engine/session.py` any mode-specific smoothing.
3. Document the mode and any new `extras` in `docs/protocol.md`.
