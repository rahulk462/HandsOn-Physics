import 'dart:math' as math;
import 'dart:ui';

import '../features/lab/waves_lab.dart';
import '../features/learn/lesson.dart';
import '../models/experiment_mode.dart';
import '../models/physics_state.dart';
import '../models/vec2.dart';
import '../state/telemetry_buffer.dart';
import '../state/theory_check.dart';
import 'experiment.dart';
import 'preview.dart';

/// A string shaken at one end into loops: wavelength, frequency and the
/// speed of a wave on a string. Measured on a photo, not with the tracker.
class Waves extends Experiment {
  const Waves()
    : super(
        mode: ExperimentMode.waves,
        description: 'Freeze a standing wave. Measure its speed.',
        equation: 'v = fλ = √(F_T / μ)',
        conditions: 'L = 0.70 m · 2 loops · f = 1.5 Hz',
        concepts: 'Waves / superposition / resonance',
        question: 'What sets how fast a wave runs along a string?',
        lesson: _lesson,
        stillTime: 0.05,
        trajectoryEnd: 1 / _f,
        movingScenery: true,
        method: 'Photo measurement / SI units',
        nextStep: 'Next: photograph the loops and mark the nodes.',
        lab: WavesLab.new,
        howItWorks: const [
          HowItWorks(
            'The wavelength',
            'You tap every node on the photo, including the two fixed ends. '
                'The app lines them up along the string and divides the '
                'distance from the first to the last by the number of gaps. '
                'Each gap is half a wavelength, so the wavelength is twice '
                'that. Using every node averages out a slightly misplaced '
                'tap.',
          ),
          HowItWorks(
            'The frequency',
            'A camera photo cannot tell how fast the string shakes, so you '
                'enter it. Read it off a wave driver, measure a sounding '
                'string in the sound lab, or tap the button once for every '
                'shake. Tapping times the gaps between your taps and uses '
                'the middle one, so one late tap does not spoil it.',
          ),
          HowItWorks(
            'Measured against predicted',
            'The measured wave speed is the frequency times the wavelength. '
                'The predicted speed comes from the string alone: the square '
                'root of the tension over the mass per metre. The tension is '
                'the weight of the hanging mass, mg.',
          ),
        ],
      );

  static const _f = 1.5; // Hz
  static const _amplitude = 0.08;
  static const _loops = 2;
  static const _left = Vec2(0.08, 0.33);
  static const _length = 0.70;

  /// A bead taped to the string at the first antinode.
  static double get _beadX => _length / (2 * _loops);

  static double _shape(double x, double t) =>
      _amplitude *
      math.sin(_loops * math.pi * x / _length) *
      math.cos(2 * math.pi * _f * t);

  @override
  PreviewWorld preview(double t, double m) {
    final w = 2 * math.pi * _f;
    final y = _shape(_beadX, t);
    final velocity = Vec2(0, -_amplitude * w * math.sin(w * t));
    final acceleration = Vec2(0, -w * w * y);
    final weight = m * previewGravity;
    return PreviewWorld(
      position: _left + Vec2(_beadX, y),
      velocity: velocity,
      acceleration: acceleration,
      forces: [
        ForceVector('gravity', Vec2(0, -weight)),
        // The string's pull is whatever, with the weight, gives m a.
        ForceVector('tension', acceleration * m + Vec2(0, weight)),
      ],
      energy: EnergyState(
        kinetic: 0.5 * m * velocity.dot(velocity),
        potential: 0.5 * m * w * w * y * y,
        thermal: 0,
      ),
      extras: {'wavelength_m': 2 * _length / _loops, 'frequency_hz': _f},
    );
  }

  @override
  PreviewScenery scenery(double t) => PreviewScenery(
    solids: [
      // The clamp at the far end, and the hand or driver at this end.
      _block(_left, 0.03, 0.06),
      _block(_left + const Vec2(_length, 0), 0.03, 0.06),
    ],
    lines: [
      [
        for (var i = 0; i <= 80; i++)
          _left + Vec2(_length * i / 80, _shape(_length * i / 80, t)),
      ],
      // The other end of the swing, faint in real life as a blur.
      [
        for (var i = 0; i <= 80; i++)
          _left + Vec2(_length * i / 80, -_shape(_length * i / 80, 0)),
      ],
    ],
  );

  static List<Vec2> _block(Vec2 c, double w, double h) => [
    c + Vec2(-w / 2, -h / 2),
    c + Vec2(w / 2, -h / 2),
    c + Vec2(w / 2, h / 2),
    c + Vec2(-w / 2, h / 2),
  ];

  @override
  void paintSymbol(Canvas canvas, Paint pen, Paint fill) {
    final up = Path()..moveTo(4, 20);
    final down = Path()..moveTo(4, 20);
    for (var x = 4.0; x <= 36; x += 1) {
      final y = 9 * math.sin(2 * math.pi * (x - 4) / 32);
      up.lineTo(x, 20 - y);
      down.lineTo(x, 20 + y);
    }
    canvas
      ..drawPath(up, pen)
      ..drawPath(down, pen)
      ..drawCircle(const Offset(4, 20), 2.5, fill)
      ..drawCircle(const Offset(36, 20), 2.5, fill);
  }

  @override
  TheoryCheck checkTheory({
    required bool slidingBody,
    required PhysicsState? latest,
    required Iterable<TelemetrySample> samples,
  }) => wavesCheck();
}

/// The waves lab's theory check, from what the student measured.
TheoryCheck wavesCheck({
  double? frequencyHz,
  double? wavelengthM,
  double? tensionN,
  double? muKgPerM,
}) => TheoryCheck(
  symbol: 'v',
  quantity: 'Speed of the wave along the string',
  model: 'v = √(F_T / μ)',
  unit: 'm/s',
  spokenUnit: 'metres per second',
  measured: frequencyHz == null || wavelengthM == null
      ? null
      : frequencyHz * wavelengthM,
  predicted:
      tensionN == null || muKgPerM == null || tensionN <= 0 || muKgPerM <= 0
      ? null
      : math.sqrt(tensionN / muKgPerM),
  waitingFor: frequencyHz == null || wavelengthM == null
      ? 'Mark the nodes and enter the frequency.'
      : 'Enter the hanging mass and the string\'s mass per metre.',
);

const _lesson = Lesson(
  id: 'waves',
  number: '09',
  mode: ExperimentMode.waves,
  title: 'Standing waves',
  summary:
      'Shake a string into loops, freeze it in a photo and find how fast a '
      'wave runs along it.',
  why:
      'Every guitar, violin and piano works by standing waves on strings, '
      'and the same idea explains organ pipes, microwave ovens and the '
      'energy levels of atoms. A standing wave is two waves running opposite '
      'ways along the same string, adding up so that some points never move '
      'at all.',
  idea: [
    'A wave carries energy along the string, but each bit of string only '
        'moves up and down. How fast the wave runs depends on the string, '
        'not on how hard you shake: v = √(F_T / μ).',
    'When a wave reaches a fixed end it reflects. The reflected wave and '
        'the one still arriving overlap, and their displacements add. This '
        'is superposition.',
    'At just the right frequencies the two add into a standing wave. Nodes '
        'never move. Antinodes, halfway between, swing the most.',
    'Neighbouring nodes are half a wavelength apart, and a string fixed at '
        'both ends must fit a whole number of loops: L = nλ / 2.',
    'Speed, frequency and wavelength are tied together by v = fλ. Shake '
        'faster and the loops get shorter, because the speed stays the same.',
  ],
  arrows: [
    ArrowNote(
      VectorKind.velocity,
      'Velocity',
      'Of one bead on the string, straight up or down. Fastest as it passes '
          'through the middle, zero at the top and bottom of its swing.',
    ),
    ArrowNote(
      VectorKind.acceleration,
      'Acceleration',
      'Always points back toward the middle, and is biggest at the ends of '
          'the swing. This is simple harmonic motion, like a mass on a '
          'spring.',
    ),
    ArrowNote(
      VectorKind.netForce,
      'Net force',
      'Follows the acceleration. The bent string on either side pulls the '
          'bead back toward the straight line.',
    ),
    ArrowNote(
      VectorKind.component,
      'Forces',
      'The bead\'s weight, and the pull of the string. Their sum is the net '
          'force.',
    ),
  ],
  forces: [
    ForceNote(
      'Tension',
      'F_T = m_{hang}g',
      'Along the string. A mass hanging over a pulley sets it, so it is the '
          'hanging weight.',
    ),
    ForceNote(
      'Restoring force',
      'F_{net} = −ky',
      'Where the string bends, the tension on each side points a little '
          'toward the middle. Together they pull each bit of string back.',
    ),
  ],
  equations: [
    LessonEquation(
      'v = fλ',
      'True for every wave: it moves one wavelength in each period.',
      [
        SymbolNote('f', 'Frequency, shakes a second, in hertz'),
        SymbolNote('λ', 'Wavelength, twice the gap between nodes'),
      ],
    ),
    LessonEquation(
      'v = √(F_T / μ)',
      'The speed on a string, set by its tension and its mass per metre.',
      [
        SymbolNote('F_T', 'Tension in the string, in newtons'),
        SymbolNote('μ', 'Mass per metre of the string, in kg/m'),
      ],
    ),
    LessonEquation(
      'f_n = nv / 2L',
      'The frequencies that make a standing wave on a string fixed at both '
          'ends.',
      [
        SymbolNote('n', 'Number of loops, 1, 2, 3 and so on'),
        SymbolNote('L', 'Length of string between the fixed ends'),
      ],
    ),
  ],
  equipment: [
    'A string or elastic cord 1 to 2 m long',
    'Something to shake it: a wave driver, a phone on a motor, or a hand',
    'A pulley or smooth rod and a hanging mass, to set the tension',
    'A kitchen scale and a ruler, to find the string\'s mass per metre',
  ],
  steps: [
    'Weigh a measured length of string and divide, to get its mass per '
        'metre.',
    'Tie one end to the driver, run it over the pulley and hang the mass.',
    'Change the frequency until the string makes clear, steady loops.',
    'Put a ruler beside the string and take a photo square to it. The '
        'loops blur, which makes the nodes easy to see.',
    'Mark the ruler and every node, then enter the frequency and the '
        'string details.',
  ],
  expect: [
    'Light string under the weight of 100 g usually carries waves at 10 to '
        '30 m/s.',
    'Doubling the frequency doubles the number of loops. Four times the '
        'hanging mass doubles the speed.',
    'Results within 10 percent are good. A heavy knot or a stretchy cord '
        'changes μ along the string.',
  ],
  mistakes: [
    Mistake(
      'Taking a whole loop as the wavelength.',
      'One loop is half a wavelength. The wavelength is node to node to '
          'node.',
    ),
    Mistake(
      'Thinking a faster shake makes a faster wave.',
      'Frequency changes the wavelength, not the speed. Only the tension '
          'and the string change the speed.',
    ),
    Mistake(
      'Weighing the hanging mass in grams and using it as the tension.',
      'Tension is a force: F_T = mg, with m in kilograms.',
    ),
    Mistake(
      'Photographing at an angle.',
      'The ruler and string must be square to the camera, or the node gaps '
          'come out short.',
    ),
  ],
);
