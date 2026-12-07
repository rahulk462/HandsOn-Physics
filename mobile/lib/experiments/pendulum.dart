import 'dart:math' as math;
import 'dart:ui';

import '../features/learn/lesson.dart';
import '../models/experiment_mode.dart';
import '../models/physics_state.dart';
import '../models/vec2.dart';
import '../state/telemetry_buffer.dart';
import '../state/theory_check.dart';
import 'experiment.dart';
import 'preview.dart';

/// A bob on a string: oscillation, tension and energy exchange.
class Pendulum extends Experiment {
  const Pendulum()
    : super(
        mode: ExperimentMode.pendulum,
        description: 'Watch energy move through a swing.',
        equation: 'T − mg cos θ = mv²/L',
        conditions: 'L = 0.45 m · release = 35° · no damping',
        concepts: 'Oscillation / tension / energy',
        question: 'Where does a swing gain speed?',
        lesson: _lesson,
        stillTime: 0.18,
        trajectoryEnd: 1.4,
        howItWorks: const [
          HowItWorks(
            'The swing angle and length',
            'The backend finds the pivot by fitting a circle to the path '
                'the bob traces, so it needs a swing or two first. The '
                'string length L is the distance from that pivot to the bob, '
                'and the swing angle θ is measured from straight down, '
                'positive to the right.',
          ),
          HowItWorks(
            'Tension',
            'Tension is worked out from the measured speed and angle: the '
                'string has to hold up part of the weight, mg cos θ, and '
                'also pull the bob round its circle, mv²/L. That is why the '
                'tension arrow is longest at the bottom of the swing, where '
                'the bob is fastest.',
          ),
          HowItWorks(
            'What the graph should look like',
            'Pick position. The solid horizontal line is a wave. The time '
                'from one peak to the next is the period. Velocity is also a '
                'wave, but its peaks come a quarter swing later, at the '
                'bottom of the swing.',
          ),
          HowItWorks(
            'How the period is measured',
            'The app counts how often the bob crosses the middle of its '
                'swing. Two crossings make one period, and it averages over '
                'whole swings. It compares that with 2π √(L / g), which is '
                'very close for swings smaller than about 20°.',
          ),
        ],
      );

  static const _g = previewGravity;

  /// A pendulum released from 35° on a 0.45 m string.
  ///
  /// At 35° the small-angle formula is visibly wrong (energy drifts by a
  /// few percent), so one full swing is integrated exactly once with RK4
  /// and looked up by time.
  @override
  PreviewWorld preview(double t, double m) {
    final (:theta, :thetaDot) = _PendulumTable.instance.at(t);
    const pivot = _PendulumTable.pivot;
    const length = _PendulumTable.length;
    final thetaDdot = -(_g / length) * math.sin(theta);

    final tangent = Vec2(math.cos(theta), math.sin(theta));
    final towardPivot = Vec2(-math.sin(theta), math.cos(theta));
    final position = pivot + Vec2(math.sin(theta), -math.cos(theta)) * length;
    final velocity = tangent * (length * thetaDot);
    final acceleration =
        tangent * (length * thetaDdot) +
        towardPivot * (length * thetaDot * thetaDot);

    final weight = m * _g;
    final tension = m * (_g * math.cos(theta) + length * thetaDot * thetaDot);

    return PreviewWorld(
      position: position,
      velocity: velocity,
      acceleration: acceleration,
      forces: [
        ForceVector('gravity', Vec2(0, -weight)),
        ForceVector('tension', towardPivot * tension),
      ],
      energy: EnergyState(
        kinetic: 0.5 * m * velocity.dot(velocity),
        potential: weight * length * (1 - math.cos(theta)),
        thermal: 0,
      ),
      extras: {'theta_deg': theta * 180 / math.pi, 'length_m': length},
    );
  }

  @override
  PreviewScenery scenery(double t) {
    const pivot = _PendulumTable.pivot;
    return PreviewScenery(
      ceiling: [(pivot - const Vec2(0.12, 0), pivot + const Vec2(0.12, 0))],
      pivot: pivot,
    );
  }

  @override
  void paintSymbol(Canvas canvas, Paint pen, Paint fill) {
    canvas.drawLine(const Offset(9, 5), const Offset(31, 5), pen);
    canvas.drawLine(const Offset(20, 5), const Offset(32, 29), pen);
    canvas.drawArc(const Rect.fromLTWH(-6, -21, 52, 52), .9, 1.3, false, pen);
    canvas.drawCircle(const Offset(32, 29), 4, fill);
  }

  @override
  TheoryCheck checkTheory({
    required bool slidingBody,
    required PhysicsState? latest,
    required Iterable<TelemetrySample> samples,
  }) {
    final length = latest?.extras['length_m'];
    return TheoryCheck(
      symbol: 'T',
      quantity: 'Period of one swing',
      model: 'T = 2π √(L / g)',
      unit: 's',
      spokenUnit: 'seconds',
      measured: swingPeriod(samples),
      predicted: length == null || length <= 0
          ? null
          : 2 * math.pi * math.sqrt(length / standardGravity),
      waitingFor: 'Let it swing back and forth twice.',
    );
  }
}

/// One period of an undamped pendulum, sampled every millisecond.
class _PendulumTable {
  _PendulumTable._() {
    const dt = _dt;
    const k = previewGravity / length;
    double f(double th) => -k * math.sin(th); // angular acceleration

    var th = amplitude;
    var w = 0.0;
    var wasRising = false;
    while (true) {
      _theta.add(th);
      _thetaDot.add(w);
      // RK4 step for th' = w, w' = f(th).
      final k1t = w, k1w = f(th);
      final k2t = w + k1w * dt / 2, k2w = f(th + k1t * dt / 2);
      final k3t = w + k2w * dt / 2, k3w = f(th + k2t * dt / 2);
      final k4t = w + k3w * dt, k4w = f(th + k3t * dt);
      th += (k1t + 2 * k2t + 2 * k3t + k4t) * dt / 6;
      w += (k1w + 2 * k2w + 2 * k3w + k4w) * dt / 6;
      // One period ends when the bob is back at the start, turning around.
      if (w > 0) wasRising = true;
      if (wasRising && w <= 0) break;
    }
  }

  static final instance = _PendulumTable._();

  static const pivot = Vec2(0.42, 0.6);
  static const length = 0.45;
  static const amplitude = 35 * math.pi / 180;
  static const _dt = 0.001;

  final List<double> _theta = [];
  final List<double> _thetaDot = [];

  ({double theta, double thetaDot}) at(double t) {
    final period = _theta.length * _dt;
    final x = (t % period) / _dt;
    final i = x.floor() % _theta.length;
    final j = (i + 1) % _theta.length;
    final f = x - x.floor();
    return (
      theta: _theta[i] + (_theta[j] - _theta[i]) * f,
      thetaDot: _thetaDot[i] + (_thetaDot[j] - _thetaDot[i]) * f,
    );
  }
}

const _lesson = Lesson(
  id: 'pendulum',
  number: '03',
  mode: ExperimentMode.pendulum,
  title: 'Pendulum',
  summary: 'Watch tension, gravity and energy trade places in every swing.',
  why:
      'Pendulums kept the world on time for nearly three centuries, because '
      'a swing takes about the same time whether it is wide or narrow. They '
      'are also the clearest picture of energy changing form: height becomes '
      'speed and speed becomes height, over and over.',
  idea: [
    'The bob moves on a circle around the pivot. Two forces act on it: its '
        'weight, straight down, and the tension in the string, pulling toward '
        'the pivot.',
    'Split the weight along the string and across it. The part across it, '
        'mg sin θ, pulls the bob back toward the bottom. That restoring force '
        'is what makes it swing.',
    'Along the string, tension does more than hold up the weight. It also '
        'supplies the inward pull that keeps the bob on its circle, mv²/L. So '
        'tension is largest at the bottom, where the bob is fastest.',
    'For small swings, the time for one full swing depends only on the '
        'string length and g. Mass and the width of the swing barely matter.',
    'Energy trades back and forth: all potential at the ends, all kinetic at '
        'the bottom. A little is lost to the air and the pivot each swing, so '
        'the swing slowly shrinks.',
  ],
  arrows: [
    ArrowNote(
      VectorKind.velocity,
      'Velocity',
      'Along the arc. Longest at the bottom, and zero at each end of the '
          'swing.',
    ),
    ArrowNote(
      VectorKind.acceleration,
      'Acceleration',
      'Never zero. At the ends it points along the arc, back toward the '
          'middle. At the bottom it points straight up at the pivot, because '
          'the bob is turning.',
    ),
    ArrowNote(
      VectorKind.netForce,
      'Net force',
      'Follows the acceleration. At the bottom it is the extra tension that '
          'keeps the bob on its circle.',
    ),
    ArrowNote(
      VectorKind.component,
      'Forces',
      'Weight straight down, and tension along the string. Their sum is the '
          'net force.',
    ),
  ],
  forces: [
    ForceNote(
      'Weight',
      'W = mg',
      'Straight down, always the same size. Its part across the string '
          'drives the swing.',
    ),
    ForceNote(
      'Tension',
      'F_T = mg cos θ + mv²/L',
      'Along the string, toward the pivot. It changes through the swing: '
          'smallest at the ends, largest at the bottom.',
    ),
    ForceNote(
      'Restoring force',
      'mg sin θ',
      'The part of the weight across the string. The further out the bob, '
          'the harder it pulls back to the middle.',
    ),
    ForceNote(
      'Damping',
      'F_{drag}',
      'Air drag and friction at the pivot take a little energy every swing, '
          'so the swing narrows over time.',
    ),
  ],
  equations: [
    LessonEquation(
      'T = 2π √(L / g)',
      'The period for small swings, up to about 20°.',
      [
        SymbolNote('T', 'Period, the time for one full swing there and back'),
        SymbolNote('L', 'Length from the pivot to the centre of the bob'),
      ],
    ),
    LessonEquation(
      'F_T − mg cos θ = mv²/L',
      'Along the string, tension minus the weight component is the inward '
          'force that keeps the bob on its circle.',
      [
        SymbolNote('F_T', 'Tension in the string, in newtons'),
        SymbolNote('θ', 'Angle of the string from straight down'),
      ],
    ),
    LessonEquation(
      'mgh = ½mv²',
      'The height the bob drops turns into speed at the bottom.',
      [SymbolNote('h', 'Height of the release point above the bottom')],
    ),
  ],
  equipment: [
    'A string 30 cm to 1 m long',
    'A small, heavy bob, such as a nut, a key ring or a fishing weight',
    'Something solid to tie it to that will not move',
    'A ruler to set the scale and measure the string',
  ],
  steps: [
    'Hang the bob and let it settle. Measure from the pivot to the centre of '
        'the bob.',
    'Put the phone square to the swing, with the pivot and the whole swing '
        'in the picture.',
    'Hold the ruler in the plane of the swing to set the scale.',
    'Mark the bob and confirm the box.',
    'Pull it aside 15° to 20° and let go without pushing. Start the '
        'experiment and let it swing at least twice.',
  ],
  expect: [
    'A 0.45 m string gives a period near 1.35 s. The app works out the '
        'pivot and string length from the swing itself.',
    'The theory check times whole swings, so give it at least two.',
    'Wide swings run a little slow. At 30° the real period is almost 2 '
        'percent longer than the formula.',
  ],
  mistakes: [
    Mistake(
      'Measuring only the string.',
      'L runs from the pivot to the centre of the bob. Leaving out half the '
          'bob makes the predicted period too short.',
    ),
    Mistake(
      'Thinking a heavier bob swings faster.',
      'Mass cancels, just as in free fall. Only the length and g set the '
          'period.',
    ),
    Mistake(
      'Thinking tension equals the weight.',
      'Only when it hangs still. While swinging, tension is larger at the '
          'bottom and smaller at the ends.',
    ),
    Mistake(
      'Thinking the acceleration is zero at the bottom.',
      'The speed stops changing there for an instant, but the direction does '
          'not. The acceleration points up at the pivot.',
    ),
    Mistake(
      'Releasing with a push or a twist.',
      'A push adds energy, and a twist sends the bob round in an oval that '
          'the camera sees as a shorter swing.',
    ),
  ],
);
