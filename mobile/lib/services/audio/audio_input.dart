import 'dart:typed_data';

import 'audio_input_stub.dart'
    if (dart.library.js_interop) 'web_audio_input.dart'
    as platform;

/// The microphone, as a stream of samples, and a speaker that can play
/// steady tones.
///
/// On the web this is the Web Audio API. Elsewhere (tests, desktop debug
/// builds) a made-up pair of tones stands in, as the test video does for
/// the camera.
abstract class AudioInput {
  /// What the debug log calls it.
  String get name;

  /// Opens the microphone. Throws [AudioUnavailableException] when the
  /// browser refuses or has none.
  Future<void> start();

  /// Closes the microphone and stops any tones. Safe to call more than
  /// once.
  Future<void> stop();

  bool get isRunning;

  /// Samples a second, once started.
  double get sampleRate;

  /// Called with each new block of samples, oldest first, between -1 and 1.
  set onSamples(void Function(Float32List samples)? callback);

  /// Plays a steady sine tone at each of [hz] together, replacing any
  /// playing now. An empty list stops them.
  Future<void> playTones(List<double> hz);

  bool get playingTones;
}

class AudioUnavailableException implements Exception {
  const AudioUnavailableException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// The platform microphone.
AudioInput createAudioInput() => platform.createPlatformAudioInput();
