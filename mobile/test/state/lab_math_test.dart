import 'package:flutter_test/flutter_test.dart';
import 'package:hands_on_physics/experiments/optics.dart';
import 'package:hands_on_physics/experiments/waves.dart';
import 'package:hands_on_physics/state/lab_math.dart';
import 'package:hands_on_physics/state/tap_tempo.dart';

void main() {
  test('the ruler sets the scale', () {
    const marks = PhotoMarks(
      rulerA: Offset(100, 100),
      rulerB: Offset(400, 500),
      rulerM: 0.5,
    );
    expect(marks.pxPerM, 1000);
    expect(marks.metres(const Offset(0, 0), const Offset(300, 400)), 0.5);
    expect(const PhotoMarks(rulerA: Offset.zero).pxPerM, isNull);
  });

  test('marks for one role replace, for many add up', () {
    var marks = const PhotoMarks();
    marks = marks.withPoint('lens', const Offset(1, 1), many: false);
    marks = marks.withPoint('lens', const Offset(2, 2), many: false);
    expect(marks.of('lens'), [const Offset(2, 2)]);
    marks = marks.withPoint('node', const Offset(1, 1), many: true);
    marks = marks.withPoint('node', const Offset(2, 2), many: true);
    expect(marks.of('node'), hasLength(2));
    expect(marks.withRuler(metres: 0.3).cleared().points, isEmpty);
  });

  test('wavelength is twice the mean node gap, in any order', () {
    // Four nodes, three loops, 0.6 m apart end to end on a tilted string.
    final nodes = [
      const Offset(0, 0),
      const Offset(480, 360),
      const Offset(160, 120),
      const Offset(320, 240),
    ];
    // 600 px from end to end is 0.6 m, so each loop is 0.2 m.
    expect(wavelengthFromNodes(nodes, 1000), closeTo(0.4, 1e-9));
    expect(wavelengthFromNodes(nodes.take(1).toList(), 1000), isNull);
    expect(wavelengthFromNodes(nodes, null), isNull);
  });

  test('wave speed on a string', () {
    expect(stringWaveSpeed(0.98, 0.0025), closeTo(19.8, 0.01));
    final check = wavesCheck(
      frequencyHz: 50,
      wavelengthM: 0.4,
      tensionN: 0.98,
      muKgPerM: 0.0025,
    );
    expect(check.measured, closeTo(20, 1e-9));
    expect(check.percentOff, closeTo(1.0, 0.1));
    expect(wavesCheck(frequencyHz: 50).ready, isFalse);
  });

  test('the thin lens equation both ways', () {
    expect(focalLength(0.3, 0.15), closeTo(0.1, 1e-9));
    expect(imageDistance(0.1, 0.3), closeTo(0.15, 1e-9));
    expect(imageDistance(0.1, 0.2), closeTo(0.2, 1e-9));
    expect(imageDistance(0.1, 0.05), closeTo(-0.1, 1e-9));
    expect(imageDistance(0.1, 0.1), isNull);
    expect(focalLength(null, 0.1), isNull);
    final check = opticsCheck(objectCm: 30, imageCm: 16, focalCm: 10);
    expect(check.predicted, closeTo(15, 1e-9));
    expect(check.percentOff, closeTo(6.7, 0.1));
  });

  test('tapping along gives the frequency and ignores one bad tap', () {
    final tempo = TapTempo();
    expect(tempo.tap(0), isNull);
    expect(tempo.tap(0.5), isNull);
    expect(tempo.tap(1.0), closeTo(2, 1e-9));
    tempo.tap(1.8); // late
    tempo.tap(2.0);
    expect(tempo.tap(2.5), closeTo(2, 1e-9));
    // A long pause starts again.
    expect(tempo.tap(10), isNull);
    expect(tempo.taps, 1);
  });
}
