import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import '../../core/logging/debug_log.dart';
import 'audio_input.dart';

AudioInput createPlatformAudioInput() => WebAudioInput();

/// The browser microphone through the Web Audio API.
///
/// A ScriptProcessorNode hands over every block of samples without gaps,
/// which beats and pitch over time need. It is deprecated but works in
/// every browser students use, unlike an AudioWorklet, which needs a
/// separate script file.
class WebAudioInput implements AudioInput {
  web.AudioContext? _context;
  web.MediaStream? _stream;
  web.ScriptProcessorNode? _processor;
  web.MediaStreamAudioSourceNode? _source;
  web.GainNode? _mute;
  final List<web.OscillatorNode> _oscillators = [];
  web.GainNode? _toneGain;
  void Function(Float32List samples)? _onSamples;

  @override
  String get name => 'browser microphone';

  @override
  bool get isRunning => _stream != null;

  @override
  double get sampleRate => _context?.sampleRate ?? 48000;

  @override
  set onSamples(void Function(Float32List samples)? callback) =>
      _onSamples = callback;

  web.AudioContext _ensureContext() {
    final context = _context ??= web.AudioContext();
    if (context.state == 'suspended') context.resume();
    return context;
  }

  @override
  Future<void> start() async {
    if (_stream != null) return;
    if (!web.window.isSecureContext) {
      throw const AudioUnavailableException(
        'The microphone only works on a secure page. Open the app over '
        'https or from localhost.',
      );
    }
    final web.MediaStream stream;
    try {
      // Echo cancelling and noise suppression would change the very
      // tones being measured.
      stream = await web.window.navigator.mediaDevices
          .getUserMedia(
            web.MediaStreamConstraints(
              audio: {
                'echoCancellation': false,
                'noiseSuppression': false,
                'autoGainControl': false,
              }.jsify()!,
            ),
          )
          .toDart;
    } catch (error, stack) {
      log.w('Microphone failed to open', error, stack);
      final text = error.toString();
      throw AudioUnavailableException(
        text.contains('NotAllowed') || text.contains('Permission')
            ? 'Microphone access is blocked. Allow it in the browser\'s '
                  'site settings, then try again.'
            : text.contains('NotFound')
            ? 'No microphone found. Plug one in or use a phone.'
            : 'The microphone could not be opened. Close other apps using '
                  'it and try again.',
      );
    }
    final context = _ensureContext();
    final source = context.createMediaStreamSource(stream);
    final processor = context.createScriptProcessor(4096, 1, 1);
    processor.onaudioprocess = ((web.AudioProcessingEvent event) {
      final samples = event.inputBuffer.getChannelData(0).toDart;
      _onSamples?.call(Float32List.fromList(samples));
    }).toJS;
    // The processor only runs while connected to the speakers, so it goes
    // through a silent gain.
    final mute = context.createGain()..gain.value = 0;
    source.connect(processor);
    processor.connect(mute);
    mute.connect(context.destination);
    _stream = stream;
    _source = source;
    _processor = processor;
    _mute = mute;
    log.i('Microphone open at ${context.sampleRate} Hz');
  }

  @override
  Future<void> stop() async {
    await playTones(const []);
    _processor?.onaudioprocess = null;
    _processor?.disconnect();
    _source?.disconnect();
    _mute?.disconnect();
    for (final track
        in _stream?.getTracks().toDart ?? <web.MediaStreamTrack>[]) {
      track.stop();
    }
    if (_stream != null) log.i('Microphone closed');
    _stream = null;
    _processor = null;
    _source = null;
    _mute = null;
  }

  @override
  bool get playingTones => _oscillators.isNotEmpty;

  @override
  Future<void> playTones(List<double> hz) async {
    for (final o in _oscillators) {
      o.stop();
      o.disconnect();
    }
    _oscillators.clear();
    if (hz.isEmpty) return;
    final context = _ensureContext();
    final gain = _toneGain ??= (context.createGain()
      ..connect(context.destination));
    gain.gain.value = 0.25 / hz.length;
    for (final f in hz) {
      final o = context.createOscillator()
        ..type = 'sine'
        ..frequency.value = f;
      o.connect(gain);
      o.start();
      _oscillators.add(o);
    }
    log.i('Playing tones ${hz.join(', ')} Hz');
  }
}
