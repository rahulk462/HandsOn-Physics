import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'audio_input.dart';

/// Outside a browser there is no microphone, so two tones 4 Hz apart
/// stand in: a 440 Hz pitch that beats four times a second.
AudioInput createPlatformAudioInput() => TestToneInput();

/// Made-up microphone samples, for tests and desktop debug builds.
class TestToneInput implements AudioInput {
  TestToneInput({this.tones = const [440, 444], this.block = 4096});

  final List<double> tones;
  final int block;
  Timer? _timer;
  int _sample = 0;
  void Function(Float32List samples)? _onSamples;
  List<double> _playing = const [];

  @override
  String get name => 'test tones';

  @override
  double get sampleRate => 48000;

  @override
  bool get isRunning => _timer != null;

  @override
  set onSamples(void Function(Float32List samples)? callback) =>
      _onSamples = callback;

  @override
  Future<void> start() async {
    _timer ??= Timer.periodic(
      Duration(microseconds: (block / sampleRate * 1e6).round()),
      (_) => emit(),
    );
  }

  /// Sends the next block straight away, for tests.
  void emit() {
    final out = Float32List(block);
    for (var i = 0; i < block; i++) {
      final t = (_sample + i) / sampleRate;
      var v = 0.0;
      for (final f in tones) {
        v += 0.3 * math.sin(2 * math.pi * f * t);
      }
      out[i] = v;
    }
    _sample += block;
    _onSamples?.call(out);
  }

  @override
  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
    _playing = const [];
  }

  @override
  Future<void> playTones(List<double> hz) async => _playing = hz;

  @override
  bool get playingTones => _playing.isNotEmpty;
}
