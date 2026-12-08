import 'package:flutter_test/flutter_test.dart';
import 'package:hands_on_physics/experiments/catalog.dart';
import 'package:hands_on_physics/features/learn/lesson.dart';
import 'package:hands_on_physics/models/experiment_mode.dart';

void main() {
  test('every mode has exactly one experiment, shown or archived', () {
    final all = [...experiments, ...archivedExperiments];
    for (final mode in ExperimentMode.values) {
      expect(
        all.where((e) => e.mode == mode),
        hasLength(1),
        reason: mode.wireName,
      );
    }
    expect(all, hasLength(ExperimentMode.values.length));
  });

  test('archived experiments are hidden but still open', () {
    expect(archivedExperiments.map((e) => e.mode), [
      ExperimentMode.waves,
      ExperimentMode.optics,
    ]);
    for (final e in archivedExperiments) {
      expect(experiments, isNot(contains(e)));
      expect(Lesson.all, isNot(contains(e.lesson)));
      expect(experimentFor(e.mode), same(e));
      expect(Lesson.forMode(e.mode), same(e.lesson));
    }
  });

  test('two-object experiments match their mode', () {
    for (final e in experiments) {
      expect(e.twoObjects, e.mode.twoObjects, reason: e.label);
    }
  });

  test('each experiment leads into its own lesson', () {
    for (final e in experiments) {
      expect(e.lesson.mode, e.mode);
      expect(e.lesson.number, e.number);
      expect(Lesson.forMode(e.mode), same(e.lesson));
    }
  });

  test('numbers follow catalog order', () {
    expect(experiments.map((e) => e.number), [
      for (var i = 1; i <= experiments.length; i++)
        i.toString().padLeft(2, '0'),
    ]);
  });

  test('previews stay inside the scene', () {
    for (final e in experiments) {
      for (var t = 0.0; t < 4; t += 0.05) {
        final p = e.preview(t, 0.1).position;
        expect(p.y, inInclusiveRange(-0.05, 0.7), reason: '${e.label} at $t');
        expect(p.x, inInclusiveRange(-0.05, 1.4), reason: '${e.label} at $t');
      }
    }
  });

  test('every experiment explains how it works, in house style', () {
    for (final e in experiments) {
      expect(e.howItWorks, isNotEmpty, reason: e.label);
      for (final note in e.allHowItWorks) {
        for (final text in [note.title, note.text]) {
          expect(text, isNot(contains('—')), reason: text);
          expect(text, isNot(contains('·')), reason: text);
          expect(text, isNot(contains('!')), reason: text);
        }
        expect(note.title[0], note.title[0].toUpperCase());
      }
    }
  });
}
