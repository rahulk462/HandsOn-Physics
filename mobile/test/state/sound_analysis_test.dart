import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hands_on_physics/state/sound_analysis.dart';

Float32List tones(
  List<double> hz,
  int n, {
  double rate = 48000,
  double noise = 0,
}) {
  final random = math.Random(1);
  return Float32List.fromList([
    for (var i = 0; i < n; i++)
      hz.fold(0.0, (s, f) => s + 0.3 * math.sin(2 * math.pi * f * i / rate)) +
          noise * (random.nextDouble() - 0.5),
  ]);
}

void main() {
  test('the loudest frequency is found between bins', () {
    for (final f in [220.0, 440.0, 1234.5, 3000.0]) {
      final s = Spectrum(tones([f], 16384, noise: 0.05), 48000);
      expect(s.peak(), closeTo(f, 0.3), reason: '$f Hz');
    }
  });

  test('silence has no pitch', () {
    expect(Spectrum(Float32List(16384), 48000).peak(), isNull);
  });

  test('two tones 4 Hz apart show as two peaks in a long window', () {
    final s = Spectrum(tones([440, 444], 65536), 48000);
    final peaks = s.peaks(count: 2, separationHz: 1.5, relative: 0.3)..sort();
    expect(peaks, hasLength(2));
    expect(peaks[0], closeTo(440, 0.3));
    expect(peaks[1], closeTo(444, 0.3));
  });

  test('beats are timed from the loudness', () {
    expect(
      beatFrequency(tones([440, 444], 144000, noise: 0.02), 48000),
      closeTo(4, 0.1),
    );
    expect(
      beatFrequency(tones([500, 502.5], 144000), 48000),
      closeTo(2.5, 0.1),
    );
    expect(beatFrequency(tones([440], 144000), 48000), isNull);
  });

  test('notes, tubes and the Doppler shift', () {
    expect(nearestNote(440), (note: 'A4', cents: 0));
    expect(nearestNote(261.63).note, 'C4');
    expect(nearestNote(446).cents, 23);
    expect(speedOfSound(20), closeTo(343.4, 0.1));
    expect(tubeFundamental(0.3, closed: false, c: 343), closeTo(571.7, 0.1));
    expect(tubeFundamental(0.3, closed: true, c: 343), closeTo(285.8, 0.1));
    // 3000 Hz heard as 3013.2 Hz: coming toward you at about 1.5 m/s.
    expect(dopplerSourceSpeed(3000, 3013.2, c: 343), closeTo(1.5, 0.01));
    expect(dopplerSourceSpeed(3000, 2987, c: 343), lessThan(0));
  });

  test('the ring keeps the newest samples in order', () {
    final ring = SampleRing(5);
    expect(ring.latest(1), isNull);
    ring.add(Float32List.fromList([1, 2, 3, 4]));
    ring.add(Float32List.fromList([5, 6, 7]));
    expect(ring.latest(3), [5, 6, 7]);
    expect(ring.latest(5), [3, 4, 5, 6, 7]);
    expect(ring.latest(6), isNull);
  });
}
