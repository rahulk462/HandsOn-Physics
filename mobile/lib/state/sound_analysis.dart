import 'dart:math' as math;
import 'dart:typed_data';

/// Pure sound measurements, worked out in the browser from microphone
/// samples. Nothing here touches the microphone, so it can be tested with
/// made-up signals.

/// Speed of sound in air at [celsius], m/s.
double speedOfSound(double celsius) => 331.3 + 0.606 * celsius;

/// Fundamental of an air column [lengthM] long, Hz: v / 2L open at both
/// ends, v / 4L closed at one end.
double tubeFundamental(double lengthM, {required bool closed, double? c}) =>
    (c ?? speedOfSound(20)) / ((closed ? 4 : 2) * lengthM);

/// Speed of a source moving toward a still listener that hears [heardHz]
/// from a source that sounds [restHz] when still, m/s. Negative when it
/// moves away. From f' = f c / (c − v).
double dopplerSourceSpeed(double restHz, double heardHz, {double? c}) =>
    (c ?? speedOfSound(20)) * (1 - restHz / heardHz);

/// The nearest note to [hz] and how far off it is, such as `A4 +3`.
({String note, int cents}) nearestNote(double hz) {
  const names = [
    'C',
    'C♯',
    'D',
    'E♭',
    'E',
    'F',
    'F♯',
    'G',
    'G♯',
    'A',
    'B♭',
    'B',
  ];
  final semitones = 12 * math.log(hz / 440) / math.ln2 + 57; // from C0
  final nearest = semitones.round();
  final cents = ((semitones - nearest) * 100).round();
  final octave = (nearest / 12).floor();
  return (note: '${names[nearest % 12]}$octave', cents: cents);
}

/// In-place radix-2 FFT of [re] + i[im]. Both must be the same power of
/// two long.
void fft(Float64List re, Float64List im) {
  final n = re.length;
  assert(n == im.length && n > 0 && n & (n - 1) == 0);
  for (var i = 1, j = 0; i < n; i++) {
    var bit = n >> 1;
    for (; j & bit != 0; bit >>= 1) {
      j ^= bit;
    }
    j ^= bit;
    if (i < j) {
      final tr = re[i], ti = im[i];
      re[i] = re[j];
      im[i] = im[j];
      re[j] = tr;
      im[j] = ti;
    }
  }
  for (var size = 2; size <= n; size <<= 1) {
    final half = size >> 1;
    final angle = -2 * math.pi / size;
    final wr = math.cos(angle), wi = math.sin(angle);
    for (var start = 0; start < n; start += size) {
      var cr = 1.0, ci = 0.0;
      for (var k = 0; k < half; k++) {
        final a = start + k, b = a + half;
        final tr = re[b] * cr - im[b] * ci;
        final ti = re[b] * ci + im[b] * cr;
        re[b] = re[a] - tr;
        im[b] = im[a] - ti;
        re[a] += tr;
        im[a] += ti;
        final next = cr * wr - ci * wi;
        ci = cr * wi + ci * wr;
        cr = next;
      }
    }
  }
}

/// The loudness of each frequency in [samples], whose length must be a
/// power of two. A Hann window keeps a pure tone in a few bins.
class Spectrum {
  Spectrum(Float32List samples, this.sampleRate)
    : size = samples.length,
      magnitudes = _magnitudes(samples);

  final double sampleRate;
  final int size;

  /// One value per bin from 0 Hz up to half the sample rate.
  final Float64List magnitudes;

  double get binHz => sampleRate / size;

  static Float64List _magnitudes(Float32List samples) {
    final n = samples.length;
    final re = Float64List(n), im = Float64List(n);
    for (var i = 0; i < n; i++) {
      final w = 0.5 - 0.5 * math.cos(2 * math.pi * i / (n - 1));
      re[i] = samples[i] * w;
    }
    fft(re, im);
    final out = Float64List(n ~/ 2);
    for (var i = 0; i < out.length; i++) {
      out[i] = math.sqrt(re[i] * re[i] + im[i] * im[i]) * 4 / n;
    }
    return out;
  }

  /// The loudest bins between [minHz] and [maxHz], loudest first, at most
  /// [count] of them, each at least [separationHz] from the others and at
  /// least [relative] as loud as the loudest. Empty when nothing stands
  /// out from the background.
  List<double> peaks({
    double minHz = 60,
    double maxHz = 5000,
    int count = 1,
    double separationHz = 0,
    double relative = 0.25,
  }) {
    final lo = math.max(1, (minHz / binHz).ceil());
    final hi = math.min(magnitudes.length - 2, (maxHz / binHz).floor());
    if (hi <= lo) return const [];
    final inRange = magnitudes.sublist(lo, hi + 1).toList()..sort();
    final floor = inRange[inRange.length ~/ 2];
    final found = <(int, double)>[];
    var loudest = 0.0;
    final minGap = math.max(3, (separationHz / binHz).ceil());
    final order = [for (var i = lo; i <= hi; i++) i]
      ..sort((a, b) => magnitudes[b].compareTo(magnitudes[a]));
    for (final i in order) {
      final m = magnitudes[i];
      // Quieter than about −100 dB, or barely above the background.
      if (m < 1e-5 || m < floor * 8) break;
      if (loudest > 0 && m < loudest * relative) break;
      if (m < magnitudes[i - 1] || m < magnitudes[i + 1]) continue;
      if (found.any((f) => (f.$1 - i).abs() < minGap)) continue;
      if (found.isEmpty) loudest = m;
      found.add((i, _interpolate(i)));
      if (found.length == count) break;
    }
    return [for (final f in found) f.$2];
  }

  /// The loudest frequency, Hz, or null in silence.
  double? peak({double minHz = 60, double maxHz = 5000}) {
    final p = peaks(minHz: minHz, maxHz: maxHz);
    return p.isEmpty ? null : p.first;
  }

  /// A peak's frequency between bins, from a parabola through the log
  /// loudness of it and its neighbours. Good to a small part of a bin for
  /// a steady tone.
  double _interpolate(int i) {
    final a = math.log(magnitudes[i - 1] + 1e-12);
    final b = math.log(magnitudes[i] + 1e-12);
    final c = math.log(magnitudes[i + 1] + 1e-12);
    final denom = a - 2 * b + c;
    final shift = denom == 0 ? 0.0 : 0.5 * (a - c) / denom;
    return (i + shift.clamp(-0.5, 0.5)) * binHz;
  }
}

/// How many times a second the loudness of [samples] rises and falls, for
/// two tones close together. Null when the loudness does not pulse.
///
/// The loudness is the root mean square over 5 ms blocks. Its repeat time
/// is the lag where the loudness best matches itself, between 0.5 and 25
/// beats a second.
double? beatFrequency(Float32List samples, double sampleRate) {
  final block = math.max(1, (sampleRate * 0.005).round());
  final rate = sampleRate / block;
  final count = samples.length ~/ block;
  if (count < 40) return null;
  final env = Float64List(count);
  for (var b = 0; b < count; b++) {
    var sum = 0.0;
    for (var i = b * block; i < (b + 1) * block; i++) {
      sum += samples[i] * samples[i];
    }
    env[b] = math.sqrt(sum / block);
  }
  final mean = env.reduce((a, b) => a + b) / count;
  if (mean < 1e-4) return null;
  for (var i = 0; i < count; i++) {
    env[i] -= mean;
  }
  final energy = env.fold(0.0, (s, v) => s + v * v);
  // Steady sound has almost no swing in loudness.
  if (math.sqrt(energy / count) < 0.08 * mean) return null;

  double corr(int lag) {
    var s = 0.0;
    for (var i = 0; i + lag < count; i++) {
      s += env[i] * env[i + lag];
    }
    return s / energy * count / (count - lag);
  }

  final minLag = math.max(2, (rate / 25).floor());
  final maxLag = math.min(count ~/ 2, (rate / 0.5).ceil());
  if (maxLag <= minLag + 1) return null;
  final values = [for (var lag = 0; lag <= maxLag + 1; lag++) corr(lag)];
  // Skip the first hump, where the loudness only matches itself because
  // it has barely moved.
  var lag = minLag;
  while (lag < maxLag && values[lag] > 0) {
    lag++;
  }
  var top = 0.0;
  for (var l = lag; l <= maxLag; l++) {
    top = math.max(top, values[l]);
  }
  if (top < 0.3) return null;
  // Every multiple of the beat period matches too, so take the first lag
  // that matches nearly as well as the best.
  var best = -1;
  for (var l = math.max(lag, 1); l <= maxLag; l++) {
    if (values[l] >= 0.85 * top &&
        values[l] >= values[l - 1] &&
        values[l] >= values[l + 1]) {
      best = l;
      break;
    }
  }
  if (best <= 0) return null;
  final a = values[best - 1], b = values[best], c = values[best + 1];
  final denom = a - 2 * b + c;
  final shift = denom == 0 ? 0.0 : (0.5 * (a - c) / denom).clamp(-0.5, 0.5);
  return rate / (best + shift);
}

/// The last few seconds of microphone samples, oldest first.
class SampleRing {
  SampleRing(this.capacity) : _data = Float32List(capacity);

  final int capacity;
  final Float32List _data;
  int _written = 0;

  /// Every sample ever added.
  int get written => _written;

  void add(Float32List chunk) {
    for (final v in chunk) {
      _data[_written % capacity] = v;
      _written++;
    }
  }

  /// The newest [count] samples, oldest first, or null until there are
  /// that many.
  Float32List? latest(int count) {
    if (count > capacity || count > _written) return null;
    final out = Float32List(count);
    final start = _written - count;
    for (var i = 0; i < count; i++) {
      out[i] = _data[(start + i) % capacity];
    }
    return out;
  }
}
