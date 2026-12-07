import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/logging/debug_log.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/tokens.dart';
import '../../experiments/sound.dart';
import '../../services/audio/audio_input.dart';
import '../../state/sound_analysis.dart';
import '../experiment/widgets/telemetry_panel.dart';
import 'lab_widgets.dart';

enum SoundTask { pitch, beats, doppler }

/// Listens through the microphone: the loudest frequency, beats between
/// two close tones and the Doppler shift of a moving source. Can play the
/// tones too, so one device can be the source and another the listener.
class SoundLab extends StatefulWidget {
  const SoundLab({super.key, this.audio});

  /// The microphone; the platform's when null.
  final AudioInput? audio;

  @override
  State<SoundLab> createState() => _SoundLabState();
}

class _SoundLabState extends State<SoundLab> {
  /// About a third of a second at 48 kHz: fine enough for a Doppler shift
  /// of a hertz, quick enough to follow a moving source.
  static const _pitchSize = 16384;

  /// About 1.4 s, so two tones a few hertz apart show as two peaks.
  static const _beatSize = 65536;
  static const _beatSeconds = 3.0;
  static const _historySeconds = 10.0;
  static const _tick = Duration(milliseconds: 100);

  late final AudioInput _audio = widget.audio ?? createAudioInput();
  late SampleRing _ring = SampleRing(1 << 18);
  final _clock = Stopwatch();
  Timer? _timer;
  int _ticks = 0;
  String? _error;
  bool _starting = false;

  SoundTask _task = SoundTask.pitch;
  Spectrum? _spectrum;
  double? _pitch;
  final List<(double, double)> _history = [];
  List<double> _tones = const [];
  double? _beat;
  double? _restPitch;

  // Inputs.
  double _celsius = 20;
  double? _tubeCm;
  bool _closedTube = false;
  double? _tone1 = 440, _tone2 = 444;
  bool _twoTones = false;

  @override
  void dispose() {
    _timer?.cancel();
    _audio.onSamples = null;
    unawaited(_audio.stop());
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _starting = true;
      _error = null;
    });
    try {
      _audio.onSamples = (samples) => _ring.add(samples);
      await _audio.start();
      if (!mounted) return;
      // Room for a few seconds whatever the sample rate.
      final need = (_audio.sampleRate * (_beatSeconds + 1)).ceil();
      if (_ring.capacity < need) _ring = SampleRing(need);
      _clock
        ..reset()
        ..start();
      _history.clear();
      _timer = Timer.periodic(_tick, (_) => _analyse());
      log.i('Sound lab listening (${_audio.name})');
    } on AudioUnavailableException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Future<void> _stop() async {
    _timer?.cancel();
    _timer = null;
    _audio.onSamples = null;
    await _audio.stop();
    if (mounted) setState(() {});
    log.i('Sound lab stopped listening');
  }

  void _analyse() {
    final rate = _audio.sampleRate;
    final samples = _ring.latest(_pitchSize);
    if (samples == null) return;
    final spectrum = Spectrum(samples, rate);
    final pitch = spectrum.peak(minHz: 60, maxHz: 5000);
    final now = _clock.elapsedMicroseconds / 1e6;
    if (pitch != null) _history.add((now, pitch));
    _history.removeWhere((p) => now - p.$1 > _historySeconds);

    if (_task == SoundTask.beats && _ticks % 5 == 0) {
      final long = _ring.latest(_beatSize);
      _tones = long == null
          ? const []
          : (Spectrum(
              long,
              rate,
            ).peaks(count: 2, separationHz: 1.5, relative: 0.3)..sort());
      final envelope = _ring.latest((rate * _beatSeconds).round());
      _beat = envelope == null ? null : beatFrequency(envelope, rate);
    }
    _ticks++;
    setState(() {
      _spectrum = spectrum;
      _pitch = pitch;
    });
  }

  /// The middle of the last second of pitches, steadier than one reading.
  double? get _steadyPitch {
    if (_history.isEmpty) return null;
    final end = _history.last.$1;
    final recent = [
      for (final (t, f) in _history)
        if (end - t <= 1) f,
    ]..sort();
    return recent[recent.length ~/ 2];
  }

  @override
  Widget build(BuildContext context) {
    final listening = _audio.isRunning && _timer != null;
    final pitch = _pitch;
    final note = pitch == null ? null : nearestNote(pitch);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LabSection(
          title: 'Listen',
          hint:
              'Hold the microphone near the sound. Phones and laptops have '
              'it at the bottom edge or beside the camera.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FilledButton.icon(
                onPressed: _starting
                    ? null
                    : listening
                    ? _stop
                    : _start,
                icon: Icon(
                  listening ? AppIcons.microphoneSlash : AppIcons.microphone,
                  size: 18,
                ),
                label: Text(listening ? 'Stop listening' : 'Start listening'),
              ),
              if (_error case final error?)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.sm),
                  child: Text(
                    error,
                    style: AppType.body.copyWith(
                      color: AppColors.instrumentAccentDark,
                    ),
                  ),
                ),
              const SizedBox(height: AppSpace.md),
              ReadoutRow([
                LabReadout(
                  label: 'Loudest frequency',
                  value: pitch,
                  unit: 'Hz',
                  decimals: 1,
                  large: true,
                ),
                if (note != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpace.md),
                    child: Text(
                      'Nearest note ${note.note}, '
                      '${note.cents >= 0 ? '+' : '−'}${note.cents.abs()} cents',
                      style: AppType.body.copyWith(
                        color: AppColors.inkMutedDark,
                      ),
                    ),
                  ),
              ]),
              const SizedBox(height: AppSpace.md),
              SizedBox(
                height: 140,
                child: CustomPaint(
                  size: Size.infinite,
                  painter: SpectrumPainter(
                    spectrum: _spectrum,
                    marks: _task == SoundTask.beats ? _tones : [?pitch],
                  ),
                ),
              ),
            ],
          ),
        ),
        LabSection(
          title: 'Investigate',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<SoundTask>(
                segments: const [
                  ButtonSegment(value: SoundTask.pitch, label: Text('Pitch')),
                  ButtonSegment(value: SoundTask.beats, label: Text('Beats')),
                  ButtonSegment(
                    value: SoundTask.doppler,
                    label: Text('Doppler'),
                  ),
                ],
                selected: {_task},
                showSelectedIcon: false,
                onSelectionChanged: (s) => setState(() => _task = s.first),
              ),
              const SizedBox(height: AppSpace.md),
              switch (_task) {
                SoundTask.pitch => _pitchTask(),
                SoundTask.beats => _beatsTask(),
                SoundTask.doppler => _dopplerTask(),
              },
            ],
          ),
        ),
        LabSection(
          title: 'Play a tone',
          hint:
              'Use a second phone or laptop as the source. Two tones a few '
              'hertz apart make beats.',
          child: _toneGenerator(),
        ),
      ],
    );
  }

  Widget _temperature() => NumberField(
    label: 'Air temperature',
    unit: '°C',
    initial: _celsius,
    helper: 'Speed of sound ${speedOfSound(_celsius).toStringAsFixed(0)} m/s',
    onChanged: (c) => setState(() => _celsius = c ?? 20),
  );

  Widget _pitchTask() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'Blow across a bottle or tube, or hum into a cardboard tube, and '
        'compare its note with the air column it should resonate at.',
        style: AppType.body.copyWith(color: AppColors.inkMutedDark),
      ),
      const SizedBox(height: AppSpace.md),
      SegmentedButton<bool>(
        segments: const [
          ButtonSegment(value: false, label: Text('Open at both ends')),
          ButtonSegment(value: true, label: Text('Closed at one end')),
        ],
        selected: {_closedTube},
        showSelectedIcon: false,
        onSelectionChanged: (s) => setState(() => _closedTube = s.first),
      ),
      const SizedBox(height: AppSpace.sm),
      FieldRow([
        NumberField(
          label: 'Length of the air column',
          unit: 'cm',
          onChanged: (cm) => setState(() => _tubeCm = cm),
        ),
        _temperature(),
      ]),
      const SizedBox(height: AppSpace.md),
      TheoryCard(
        check: soundPitchCheck(
          measuredHz: _steadyPitch,
          lengthCm: _tubeCm,
          closed: _closedTube,
          celsius: _celsius,
        ),
      ),
    ],
  );

  Widget _beatsTask() {
    final tones = _tones;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Play two tones a few hertz apart, from two devices or the tone '
          'player below. The loudness rises and falls.',
          style: AppType.body.copyWith(color: AppColors.inkMutedDark),
        ),
        const SizedBox(height: AppSpace.md),
        ReadoutRow([
          LabReadout(
            label: 'Lower tone',
            value: tones.length == 2 ? tones[0] : null,
            unit: 'Hz',
            decimals: 1,
          ),
          LabReadout(
            label: 'Higher tone',
            value: tones.length == 2 ? tones[1] : null,
            unit: 'Hz',
            decimals: 1,
          ),
          LabReadout(label: 'Beats heard', value: _beat, unit: 'Hz'),
        ]),
        const SizedBox(height: AppSpace.md),
        TheoryCard(
          check: soundBeatCheck(
            beatHz: _beat,
            tonesHz: tones.length == 2 ? (tones[0], tones[1]) : null,
          ),
        ),
      ],
    );
  }

  Widget _dopplerTask() {
    final rest = _restPitch;
    final now = _pitch;
    final c = speedOfSound(_celsius);
    final speed = rest == null || now == null
        ? null
        : dopplerSourceSpeed(rest, now, c: c);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Play a steady high tone, 2000 Hz or more, on a second phone. '
          'Hold it still and set the rest pitch, then walk it toward and '
          'away from this device, or swing it on a string.',
          style: AppType.body.copyWith(color: AppColors.inkMutedDark),
        ),
        const SizedBox(height: AppSpace.md),
        Row(
          children: [
            OutlinedButton(
              onPressed: _steadyPitch == null
                  ? null
                  : () => setState(() => _restPitch = _steadyPitch),
              child: const Text('Set rest pitch'),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(child: _temperature()),
          ],
        ),
        const SizedBox(height: AppSpace.md),
        ReadoutRow([
          LabReadout(label: 'Rest pitch', value: rest, unit: 'Hz', decimals: 1),
          LabReadout(
            label: 'Shift',
            value: rest == null || now == null ? null : now - rest,
            unit: 'Hz',
            decimals: 1,
          ),
          LabReadout(
            label: 'Source speed, toward you',
            value: speed,
            unit: 'm/s',
          ),
        ]),
        const SizedBox(height: AppSpace.md),
        SizedBox(
          height: 120,
          child: CustomPaint(
            size: Size.infinite,
            painter: PitchTracePainter(
              history: List.of(_history),
              rest: rest,
              span: _historySeconds,
            ),
          ),
        ),
      ],
    );
  }

  Widget _toneGenerator() {
    final playing = _audio.playingTones;
    List<double> tones() => [
      ?_tone1,
      if (_twoTones) ?_tone2,
    ].where((f) => f > 20 && f < 20000).toList();
    Future<void> replay() async {
      if (_audio.playingTones) await _audio.playTones(tones());
      if (mounted) setState(() {});
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldRow([
          NumberField(
            label: 'Tone',
            unit: 'Hz',
            initial: _tone1,
            onChanged: (f) {
              _tone1 = f;
              replay();
            },
          ),
          if (_twoTones)
            NumberField(
              label: 'Second tone',
              unit: 'Hz',
              initial: _tone2,
              onChanged: (f) {
                _tone2 = f;
                replay();
              },
            ),
        ]),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: const Text('Add a second tone'),
          value: _twoTones,
          onChanged: (v) {
            _twoTones = v ?? false;
            replay();
          },
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () async {
              await _audio.playTones(playing ? const [] : tones());
              if (mounted) setState(() {});
            },
            icon: Icon(
              playing ? AppIcons.square : AppIcons.speakerHigh,
              size: 18,
            ),
            label: Text(playing ? 'Stop the tone' : 'Play the tone'),
          ),
        ),
      ],
    );
  }
}

/// The spectrum on a logarithmic frequency axis from 50 Hz to 5 kHz, in
/// decibels, with the measured peaks marked.
class SpectrumPainter extends CustomPainter {
  SpectrumPainter({required this.spectrum, required this.marks});

  final Spectrum? spectrum;
  final List<double> marks;

  static const _lo = 50.0, _hi = 5000.0;

  @override
  void paint(Canvas canvas, Size size) {
    final axis = Paint()
      ..color = AppColors.ruleDark
      ..strokeWidth = 1;
    double x(double hz) =>
        size.width * math.log(hz / _lo) / math.log(_hi / _lo);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = AppColors.graphiteDeep,
    );
    for (final hz in const <double>[100, 200, 500, 1000, 2000]) {
      canvas.drawLine(Offset(x(hz), 0), Offset(x(hz), size.height), axis);
      final label = TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: hz >= 1000 ? '${hz ~/ 1000}k' : '${hz.round()}',
          style: AppType.caption.copyWith(color: AppColors.inkMutedDark),
        ),
      )..layout();
      label.paint(canvas, Offset(x(hz) + 3, size.height - label.height - 2));
    }
    final s = spectrum;
    if (s == null) return;
    final path = Path();
    var started = false;
    const floorDb = -100.0;
    for (
      var i = math.max(1, (_lo / s.binHz).floor());
      i < s.magnitudes.length && i * s.binHz <= _hi;
      i++
    ) {
      final db = 20 * math.log(s.magnitudes[i] + 1e-9) / math.ln10;
      final y = size.height * (db / floorDb).clamp(0.0, 1.0);
      final p = Offset(x(i * s.binHz), y);
      if (started) {
        path.lineTo(p.dx, p.dy);
      } else {
        path.moveTo(p.dx, p.dy);
        started = true;
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.vellum
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    final mark = Paint()
      ..color = AppColors.instrumentAccentDark
      ..strokeWidth = 1.5;
    for (final hz in marks) {
      if (hz < _lo || hz > _hi) continue;
      canvas.drawLine(Offset(x(hz), 0), Offset(x(hz), size.height), mark);
    }
  }

  @override
  bool shouldRepaint(SpectrumPainter old) =>
      old.spectrum != spectrum || old.marks != marks;
}

/// Pitch over the last few seconds, centred on the rest pitch, so a
/// Doppler shift shows as a rise and fall.
class PitchTracePainter extends CustomPainter {
  PitchTracePainter({
    required this.history,
    required this.rest,
    required this.span,
  });

  final List<(double, double)> history;
  final double? rest;
  final double span;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = AppColors.graphiteDeep,
    );
    if (history.isEmpty) return;
    final end = history.last.$1;
    final centre = rest ?? history.last.$2;
    // Wide enough for a brisk walk at a few kilohertz.
    final range = math.max(5.0, centre * 0.02);
    final rule = Paint()
      ..color = AppColors.ruleDark
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(0, size.height / 2),
      Offset(size.width, size.height / 2),
      rule,
    );
    final label = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: '± ${range.toStringAsFixed(0)} Hz',
        style: AppType.caption.copyWith(color: AppColors.inkMutedDark),
      ),
    )..layout();
    label.paint(canvas, const Offset(4, 2));
    final path = Path();
    for (final (i, (t, f)) in history.indexed) {
      final p = Offset(
        size.width * (1 - (end - t) / span),
        size.height / 2 * (1 - ((f - centre) / range).clamp(-1.0, 1.0)),
      );
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.vellum
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(PitchTracePainter old) => true;
}
