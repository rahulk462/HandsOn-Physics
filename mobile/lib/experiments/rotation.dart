import 'dart:math' as math;
import 'dart:ui';

import '../features/learn/lesson.dart';
import '../models/experiment_mode.dart';
import '../models/physics_state.dart';
import '../models/rolling_shape.dart';
import '../models/vec2.dart';
import '../state/telemetry_buffer.dart';
import '../state/theory_check.dart';
import 'experiment.dart';
import 'preview.dart';

/// Hoops, disks and balls rolling down one ramp: rotational inertia and
/// rotational kinetic energy.
class Rotation extends Experiment {
  const Rotation()
    : super(
        mode: ExperimentMode.rotation,
        description: 'Race a hoop, a disk and a ball.',
        equation: 'a = g sin θ / (1 + I/mR²)',
        conditions: 'Solid disk · θ = 20° · rolls without slipping',
        concepts: 'Rotational inertia / torque / rolling energy',
        question: 'Why does a ball beat a hoop downhill?',
        lesson: _lesson,
        stillTime: 0.42,
        trajectoryEnd: .7,
        howItWorks: const [
          HowItWorks(
            'Choosing the shape',
            'Pick hoop, disk, ball or hollow ball at the top of the panel. '
                'The shape sets I/mR², how much of the mass sits far from '
                'the axle: 1 for a hoop, 1/2 for a solid disk or full can, '
                '2/5 for a solid ball and 2/3 for a hollow ball.',
          ),
          HowItWorks(
            'The ramp angle',
            'As on the ramp experiment, the backend works out θ from the '
                'direction the object rolls once it has moved a few '
                'centimetres. Keep the camera level and square to the ramp.',
          ),
          HowItWorks(
            'Measured inertia',
            'Rolling without slipping, a = g sin θ / (1 + I/mR²). Turned '
                'around, the measured acceleration gives I/mR² = g sin θ / a '
                'minus 1. That is the measured inertia readout, so you can '
                'tell a hoop from a disk by how it rolls.',
          ),
          HowItWorks(
            'Friction and torque',
            'Gravity is split into parts along and into the ramp, as on the '
                'ramp experiment. The friction arrow is the force along the '
                'ramp left over once mg sin θ is taken from the measured ma. '
                'It points up the slope, and its torque is what spins the '
                'object up.',
          ),
          HowItWorks(
            'Spin energy',
            'The camera cannot see the object spin, so the spin energy is '
                'worked out from the speed. Rolling without slipping means '
                'ω = v/R, so ½Iω² is I/mR² times ½mv². The energy bar adds it '
                'as its own part, and the total should stay the same.',
          ),
          HowItWorks(
            'How the prediction is made',
            'The check averages the acceleration along the direction of '
                'travel while the object rolls, and compares it with '
                'g sin θ / (1 + I/mR²) for the shape you picked.',
          ),
        ],
      );

  static const _g = previewGravity;
  static const _angle = 20 * math.pi / 180;
  static const _length = 0.62; // metres of travel before looping
  static const _start = Vec2(0.08, 0.5);
  static const _shape = RollingShape.cylinder;

  /// A solid disk rolling from rest down a 20° ramp without slipping.
  @override
  PreviewWorld preview(double t, double m) {
    const theta = _angle;
    final down = Vec2(math.cos(theta), -math.sin(theta));
    final outward = Vec2(math.sin(theta), math.cos(theta));
    final beta = _shape.inertiaFactor;

    final a = _g * math.sin(theta) / (1 + beta);
    final tEnd = math.sqrt(2 * _length / a);
    final local = previewLoop(t, tEnd, hold: 0.5);
    final moving = local < tEnd;
    final tt = math.min(local, tEnd);

    final s = 0.5 * a * tt * tt;
    final speed = moving ? a * tt : 0.0;
    final position = _start + down * s;

    final weight = m * _g;
    // Static friction supplies the torque that spins the disk up.
    final grip = moving
        ? m * (_g * math.sin(theta) - a)
        : weight * math.sin(theta);
    final bottomY = _start.y - _length * math.sin(theta);
    final vEnd = a * tEnd;
    // At the end stop the rolling energy turns into heat.
    final stopLoss = moving ? 0.0 : 0.5 * m * vEnd * vEnd * (1 + beta);

    return PreviewWorld(
      position: position,
      velocity: down * speed,
      acceleration: moving ? down * a : Vec2.zero,
      forces: [
        ForceVector('gravity', Vec2(0, -weight)),
        ForceVector('friction', -down * grip),
        ForceVector('gravity_parallel', down * (weight * math.sin(theta))),
        ForceVector(
          'gravity_perpendicular',
          -outward * (weight * math.cos(theta)),
        ),
      ],
      energy: EnergyState(
        kinetic: 0.5 * m * speed * speed,
        rotational: beta * 0.5 * m * speed * speed,
        potential: weight * (position.y - bottomY),
        thermal: stopLoss,
      ),
      extras: {
        'angle_deg': 20,
        'inertia_factor': beta,
        'inertia_factor_measured': beta,
      },
    );
  }

  @override
  PreviewScenery scenery(double t) {
    const r = previewObjectRadiusM;
    final down = Vec2(math.cos(_angle), -math.sin(_angle));
    final outward = Vec2(math.sin(_angle), math.cos(_angle));
    final surface = _start - outward * r;
    final top = surface - down * 0.04;
    final bottom = surface + down * (_length + 0.04);
    final corner = Vec2(top.x, bottom.y);
    return PreviewScenery(
      solids: [
        [top, bottom, corner],
      ],
      ground: [(Vec2(0, bottom.y), Vec2(bottom.x + 0.12, bottom.y))],
    );
  }

  @override
  void paintSymbol(Canvas canvas, Paint pen, Paint fill) {
    canvas.drawPath(
      Path()
        ..moveTo(4, 14)
        ..lineTo(36, 33)
        ..lineTo(4, 33)
        ..close(),
      pen,
    );
    // A wheel with spokes, rolling down.
    const hub = Offset(17, 13);
    canvas.drawCircle(hub, 7, pen);
    canvas.drawLine(hub - const Offset(5, 5), hub + const Offset(5, 5), pen);
    canvas.drawLine(hub - const Offset(5, -5), hub + const Offset(5, -5), pen);
    canvas.drawCircle(hub, 1.5, fill);
  }

  @override
  TheoryCheck checkTheory({
    required bool slidingBody,
    required PhysicsState? latest,
    required Iterable<TelemetrySample> samples,
  }) {
    final angle = latest?.extras['angle_deg']?.abs();
    final shape = shapeFor(latest?.extras['inertia_factor']);
    return TheoryCheck(
      symbol: 'a',
      quantity: 'Acceleration down the ramp',
      model: 'a = g sin θ / (1 + ${shape.fraction})',
      unit: 'm/s²',
      spokenUnit: 'metres per second squared',
      measured: alongPathAcceleration(samples),
      predicted: angle == null
          ? null
          : shape.accelerationFactor *
                standardGravity *
                math.sin(angle * math.pi / 180),
      waitingFor: 'Let it roll down the ramp from rest.',
    );
  }

  /// The shape whose I/mR² the backend echoed, a disk until it has.
  static RollingShape shapeFor(double? inertiaFactor) {
    if (inertiaFactor == null) return RollingShape.cylinder;
    return RollingShape.values.reduce(
      (best, s) =>
          (s.inertiaFactor - inertiaFactor).abs() <
              (best.inertiaFactor - inertiaFactor).abs()
          ? s
          : best,
    );
  }
}

const _lesson = Lesson(
  id: 'rotation',
  number: '08',
  mode: ExperimentMode.rotation,
  title: 'Rolling race',
  summary: 'Race shapes down a ramp and meet rotational inertia.',
  why:
      'Let a hoop, a disk and a ball go together from the top of a ramp and '
      'the ball always wins, whatever their masses and sizes. The reason is '
      'rotational inertia: a rolling object has to spin up as well as speed '
      'up, and some shapes are much harder to spin than others.',
  idea: [
    'A rolling object both moves and spins. Rolling without slipping ties '
        'the two together: the spin rate is ω = v/R.',
    'Rotational inertia, I, is the spinning version of mass. It depends on '
        'where the mass sits. Mass far from the axle, as in a hoop, makes I '
        'large. For any shape, I = βmR², where β is a number set by the '
        'shape alone.',
    'Static friction at the contact point pushes up the slope. Its torque, '
        'τ = fR, spins the object up. Because the contact point does not '
        'slide, this friction takes no energy away.',
    'Energy is shared: mgh = ½mv² + ½Iω². The more the shape stores as '
        'spin, the less is left for forward speed. So a = g sin θ / (1 + β).',
    'Mass and radius cancel. Only the shape matters, which is why a small '
        'marble and a bowling ball tie, and why a hoop always comes last.',
  ],
  arrows: [
    ArrowNote(
      VectorKind.velocity,
      'Velocity',
      'Down the slope, growing steadily, more slowly than a sliding block '
          'would.',
    ),
    ArrowNote(
      VectorKind.acceleration,
      'Acceleration',
      'Down the slope and constant. Longest for a solid ball, shortest for a '
          'hoop.',
    ),
    ArrowNote(
      VectorKind.netForce,
      'Net force',
      'Down the slope: mg sin θ minus the friction that spins the object.',
    ),
    ArrowNote(
      VectorKind.component,
      'Components and friction',
      'The two parts of the weight, and static friction pointing up the '
          'slope at the contact point.',
    ),
  ],
  forces: [
    ForceNote(
      'Weight along the slope',
      'W_∥ = mg sin θ',
      'Drives the object down the ramp, the same for every shape of the same '
          'mass.',
    ),
    ForceNote(
      'Weight into the slope',
      'W_⊥ = mg cos θ',
      'Presses the object into the ramp. The ramp pushes back just as hard, '
          'so nothing moves that way.',
    ),
    ForceNote(
      'Static friction',
      'f_s = β/(1 + β) mg sin θ',
      'Up the slope, at the contact point. Its torque spins the object. A '
          'hoop needs the most, half of mg sin θ.',
    ),
  ],
  equations: [
    LessonEquation(
      'a = g sin θ / (1 + β)',
      'Rolling without slipping down a slope.',
      [
        SymbolNote('β', 'I/mR², set by the shape: 1, 1/2, 2/5 or 2/3'),
        SymbolNote('θ', 'Angle of the ramp from level'),
      ],
    ),
    LessonEquation(
      'mgh = ½mv² + ½Iω²',
      'The height lost becomes forward motion and spin.',
      [
        SymbolNote('I', 'Rotational inertia, in kg m²'),
        SymbolNote('ω', 'Spin rate, in radians per second'),
      ],
    ),
    LessonEquation('v = ωR', 'Rolling without slipping.', [
      SymbolNote('R', 'Radius of the rolling object'),
    ]),
    LessonEquation(
      'τ = Iα',
      'Newton\'s second law for spinning. Here the torque is fR.',
      [
        SymbolNote('τ', 'Torque, in newton metres'),
        SymbolNote('α', 'Angular acceleration, a / R'),
      ],
    ),
  ],
  equipment: [
    'A board or shelf about 1 m long, propped up as a ramp',
    'Things to roll: a ring or roll of tape, a full can of soup, a solid '
        'ball such as a marble, and a tennis ball',
    'A ruler to set the scale',
  ],
  steps: [
    'Prop the ramp at 10° to 20°.',
    'Put the phone to the side, square to the ramp, so the ramp runs across '
        'the picture.',
    'Hold the ruler against the side of the ramp to set the scale.',
    'Mark the object and confirm the box. In the measurement panel, pick '
        'its shape.',
    'Start, then let the object go from rest near the top without pushing '
        'or spinning it. Repeat with each shape.',
  ],
  expect: [
    'At 15°, a hoop accelerates at about 1.27 m/s², a solid disk at 1.69 '
        'm/s² and a solid ball at 1.81 m/s².',
    'The measured inertia should come out near 1 for a hoop, 0.5 for a can '
        'and 0.4 for a solid ball.',
    'A full can of soup rolls close to a solid disk only if the soup is '
        'thick. Thin liquid lets the can turn around it, and it rolls fast.',
  ],
  mistakes: [
    Mistake(
      'Thinking the heavier object wins.',
      'Mass cancels. Two balls of the same kind tie whatever they weigh.',
    ),
    Mistake(
      'Thinking the bigger object wins.',
      'The radius cancels too. Only how the mass is spread out matters.',
    ),
    Mistake(
      'Thinking friction slows a rolling object down.',
      'Static friction at the contact point does no work. It just moves '
          'energy from forward motion into spin.',
    ),
    Mistake(
      'Starting on a slope so steep that it skids.',
      'Past about 30° the grip runs out and the object slides as it rolls. '
          'Then the formula no longer holds.',
    ),
  ],
);
