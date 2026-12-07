import 'dart:math' as math;
import 'dart:ui';

import '../features/lab/sound_lab.dart';
import '../features/learn/lesson.dart';
import '../models/experiment_mode.dart';
import '../models/physics_state.dart';
import '../models/vec2.dart';
import '../state/sound_analysis.dart';
import '../state/telemetry_buffer.dart';
import '../state/theory_check.dart';
import 'experiment.dart';
import 'preview.dart';

/// Sound through the microphone: pitch and resonance, beats and the
/// Doppler effect. Everything is worked out in the browser.
class Sound extends Experiment {
  const Sound()
    : super(
        mode: ExperimentMode.sound,
        description: 'Hear pitch, beats and the Doppler shift.',
        equation: 'f′ = f · v / (v − v_s)',
        conditions: 'sound slowed 1000× to be seen · v_s = 0.4 v',
        concepts: 'Sound / resonance / beats / Doppler',
        question: 'Why does a passing siren change its note?',
        lesson: _lesson,
        stillTime: 2.2,
        trajectoryEnd: _travel,
        movingScenery: true,
        method: 'Microphone in the browser / Fourier analysis',
        nextStep: 'Next: allow the microphone. Nothing is recorded or sent.',
        lab: SoundLab.new,
        howItWorks: const [
          HowItWorks(
            'Listening',
            'The browser hands the app the microphone signal, about 48,000 '
                'samples a second. Nothing is sent to the backend or saved. '
                'Echo cancelling and noise removal are turned off, because '
                'they would change the very tones being measured.',
          ),
          HowItWorks(
            'The loudest frequency',
            'Ten times a second the app takes the last third of a second of '
                'sound and splits it into its frequencies with a Fourier '
                'transform. The tallest peak is the pitch. A curve through '
                'the peak and its neighbours places it between the '
                'transform\'s steps of about 3 Hz, so a steady tone is good '
                'to a fraction of a hertz.',
          ),
          HowItWorks(
            'Beats',
            'Two tones a few hertz apart are only told apart over a longer '
                'stretch, so the app uses about one and a half seconds for '
                'them. Separately, it follows how loud the sound is every 5 '
                'ms over three seconds and finds how often that loudness '
                'repeats. That is the beat frequency it compares with the '
                'gap between the two tones.',
          ),
          HowItWorks(
            'The Doppler shift',
            'With the source still, you save its pitch. While it moves, the '
                'difference from that pitch is the shift. The source speed '
                'comes from f′ = f v / (v − v_s), with the speed of sound v '
                'from the air temperature. A shift up means it is coming '
                'toward you.',
          ),
          HowItWorks(
            'Measured against predicted',
            'For pitch, the app predicts the lowest note an air column of '
                'your length should ring at: v / 2L when open at both ends, v '
                '/ 4L when closed at one. For beats it predicts the gap '
                'between the two tones it heard.',
          ),
        ],
      );

  /// The preview slows sound right down so its wavefronts can be seen.
  static const _c = 0.3;
  static const _vs = 0.12;
  static const _start = Vec2(0.28, 0.33);
  static const _travel = 2.8;
  static const _every = 0.25;
  static const _maxRadius = 0.26;
  static const _listener = Vec2(0.78, 0.33);

  static double _loop(double t) => previewLoop(t, _travel, hold: 0);

  @override
  PreviewWorld preview(double t, double m) {
    final s = _loop(t);
    final weight = m * previewGravity;
    const velocity = Vec2(_vs, 0);
    return PreviewWorld(
      position: _start + velocity * s,
      velocity: velocity,
      acceleration: Vec2.zero,
      forces: [
        ForceVector('gravity', Vec2(0, -weight)),
        ForceVector('normal', Vec2(0, weight)),
      ],
      energy: EnergyState(
        kinetic: 0.5 * m * _vs * _vs,
        potential: 0,
        thermal: 0,
      ),
      extras: {'heard_over_rest': _c / (_c - _vs)},
    );
  }

  @override
  PreviewScenery scenery(double t) {
    final s = _loop(t);
    return PreviewScenery(
      ground: [(const Vec2(0.02, 0.305), const Vec2(0.85, 0.305))],
      solids: [
        // The listening microphone.
        [
          _listener + const Vec2(0, -0.02),
          _listener + const Vec2(0.03, -0.02),
          _listener + const Vec2(0.03, 0.03),
          _listener + const Vec2(0, 0.03),
        ],
      ],
      lines: [
        // Each wavefront spreads from where the source was when it left.
        for (
          var emitted = (s / _every).floor() * _every;
          emitted >= 0;
          emitted -= _every
        )
          if (_c * (s - emitted) case final r when r > 0.005 && r < _maxRadius)
            [
              for (var i = 0; i <= 48; i++)
                _start +
                    Vec2(_vs * emitted, 0) +
                    Vec2(
                          math.cos(2 * math.pi * i / 48),
                          math.sin(2 * math.pi * i / 48),
                        ) *
                        r,
            ],
      ],
    );
  }

  @override
  void paintSymbol(Canvas canvas, Paint pen, Paint fill) {
    canvas.drawCircle(const Offset(10, 20), 4, fill);
    for (final r in [9.0, 15.0, 21.0]) {
      canvas.drawArc(
        Rect.fromCircle(center: const Offset(10, 20), radius: r),
        -0.7,
        1.4,
        false,
        pen,
      );
    }
  }

  @override
  TheoryCheck checkTheory({
    required bool slidingBody,
    required PhysicsState? latest,
    required Iterable<TelemetrySample> samples,
  }) => soundPitchCheck();
}

/// The lowest note of an air column next to the one heard.
TheoryCheck soundPitchCheck({
  double? measuredHz,
  double? lengthCm,
  bool closed = false,
  double celsius = 20,
}) => TheoryCheck(
  symbol: 'f',
  quantity: 'Lowest note of the air column',
  model: closed ? 'f = v / 4L' : 'f = v / 2L',
  unit: 'Hz',
  spokenUnit: 'hertz',
  measured: measuredHz,
  predicted: lengthCm == null || lengthCm <= 0
      ? null
      : tubeFundamental(
          lengthCm / 100,
          closed: closed,
          c: speedOfSound(celsius),
        ),
  waitingFor: measuredHz == null
      ? 'Start listening and make the tube ring.'
      : 'Enter the length of the air column.',
);

/// The beats heard next to the gap between the two tones.
TheoryCheck soundBeatCheck({double? beatHz, (double, double)? tonesHz}) =>
    TheoryCheck(
      symbol: 'f_beat',
      quantity: 'Beats a second',
      model: 'f_beat = |f_1 − f_2|',
      unit: 'Hz',
      spokenUnit: 'hertz',
      measured: beatHz,
      predicted: tonesHz == null ? null : (tonesHz.$2 - tonesHz.$1).abs(),
      waitingFor: 'Play two tones a few hertz apart near the microphone.',
    );

const _lesson = Lesson(
  id: 'sound',
  number: '08',
  mode: ExperimentMode.sound,
  title: 'Sound',
  summary:
      'Measure pitch with the microphone, make two tones beat, and hear the '
      'Doppler shift of a moving source.',
  why:
      'Every sound is a pressure wave in the air. Musicians tune by '
      'listening for beats, doctors measure blood flow with the Doppler '
      'shift, and police radar and weather radar use the same idea with '
      'radio waves.',
  idea: [
    'A sound source pushes the air back and forth. Squashed and stretched '
        'regions travel outward at about 343 m/s. The number passing each '
        'second is the frequency, which we hear as pitch.',
    'An air column resonates when a whole number of half or quarter '
        'wavelengths fit in it. Open at both ends, its lowest note has λ = '
        '2L. Closed at one end, λ = 4L.',
    'Two tones close in frequency drift in and out of step. In step they '
        'add and the sound is loud, out of step they cancel. The loudness '
        'pulses |f_1 − f_2| times a second.',
    'A moving source catches up with the waves it sent ahead, so they '
        'bunch up in front and spread out behind. A listener in front hears '
        'a higher pitch, one behind hears a lower one.',
  ],
  arrows: [
    ArrowNote(
      VectorKind.velocity,
      'Velocity',
      'Of the source. The wavefronts bunch up on the side it is heading '
          'toward.',
    ),
    ArrowNote(
      VectorKind.acceleration,
      'Acceleration',
      'Zero in the preview: the source moves at a steady speed, so the '
          'shifted pitch stays steady too.',
    ),
    ArrowNote(
      VectorKind.netForce,
      'Net force',
      'Zero for a source at a steady speed. A sound wave moves energy, not '
          'the air itself.',
    ),
    ArrowNote(
      VectorKind.component,
      'Forces',
      'The source\'s weight, balanced by the track. The pressure of a sound '
          'wave is far too small to draw.',
    ),
  ],
  forces: [
    ForceNote(
      'Pressure',
      'ΔP',
      'A sound wave is a small, fast change in air pressure. The microphone '
          'turns that push on its diaphragm into a signal.',
    ),
  ],
  equations: [
    LessonEquation(
      'v = fλ',
      'Sound in air moves at about 343 m/s at 20 °C, whatever its pitch.',
      [
        SymbolNote('v', 'Speed of sound, 331 + 0.6 T m/s at T °C'),
        SymbolNote('λ', 'Wavelength, the distance between squashed regions'),
      ],
    ),
    LessonEquation(
      'f_1 = v / 2L',
      'Lowest note of a tube open at both ends. Closed at one end it is v / '
          '4L.',
      [SymbolNote('L', 'Length of the air column')],
    ),
    LessonEquation(
      'f_{beat} = |f_1 − f_2|',
      'How many times a second two close tones swell and fade.',
    ),
    LessonEquation(
      'f′ = f v / (v − v_s)',
      'The pitch heard from a source moving toward you at v_s. Use v + v_s '
          'when it moves away.',
      [SymbolNote('v_s', 'Speed of the source')],
    ),
  ],
  equipment: [
    'A phone, laptop or Chromebook with a microphone',
    'A second device to play tones, or a tuning fork or instrument',
    'A bottle, straw or cardboard tube for resonance',
    'A tape measure',
  ],
  steps: [
    'Open the sound lab and allow the microphone.',
    'Pitch: blow across the top of a bottle or tube. Measure its air column '
        'and compare the note with v / 4L or v / 2L.',
    'Beats: play 440 Hz and 444 Hz together and count the pulses.',
    'Doppler: play 2000 Hz or higher on a second phone. Hold it still and '
        'set the rest pitch, then walk it toward and away from the '
        'microphone.',
  ],
  expect: [
    'A 30 cm tube open at both ends rings near 570 Hz.',
    'A walk at 1.5 m/s shifts 3000 Hz by about 13 Hz.',
    'A real tube rings a little lower than predicted, because the air '
        'vibrating just past each open end adds to its length.',
  ],
  mistakes: [
    Mistake(
      'Thinking louder means higher.',
      'Loudness is the size of the pressure swing. Pitch is how often it '
          'repeats.',
    ),
    Mistake(
      'Thinking the Doppler pitch keeps rising as the source gets closer.',
      'At a steady speed the pitch is steady: high while it approaches, '
          'then a drop as it passes.',
    ),
    Mistake(
      'Measuring the tube on the outside.',
      'Measure the air inside, from the open end to the bottom or the far '
          'end.',
    ),
    Mistake(
      'Leaving noise removal on.',
      'Video call apps filter tones out. Close them before you measure.',
    ),
  ],
);
