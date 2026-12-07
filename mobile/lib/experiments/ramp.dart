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

/// A block or ball on an inclined board: components of gravity, friction.
class Ramp extends Experiment {
  const Ramp()
    : super(
        mode: ExperimentMode.ramp,
        description: 'Resolve gravity along a slope.',
        equation: 'a = g(sin θ − μ cos θ)',
        conditions: 'θ = 25° · μ = 0.15',
        concepts: 'Components / friction / acceleration',
        question: 'How does a slope change motion?',
        lesson: _lesson,
        stillTime: 0.42,
        trajectoryEnd: .66,
        howItWorks: const [
          HowItWorks(
            'The ramp angle',
            'You don\'t enter the angle. The backend works it out from the '
                'direction the object travels once it has moved a few '
                'centimetres, and shows it as θ. Keep the camera level, or '
                'the tilt adds to the angle.',
          ),
          HowItWorks(
            'Splitting gravity',
            'Gravity is split into two dashed parts: mg sin θ along the '
                'ramp, which speeds the object up, and mg cos θ into the '
                'ramp, which the ramp cancels. Friction is whatever force '
                'along the ramp is left over once mg sin θ is taken away '
                'from the measured ma.',
          ),
          HowItWorks(
            'The friction coefficient',
            'For a sliding block, μ is the friction force divided by the '
                'normal force, mg cos θ. A rolling ball doesn\'t slide, so '
                'it has no μ to show. Pick block or ball at the top of the '
                'panel so the app uses the right model.',
          ),
          HowItWorks(
            'How the prediction is made',
            'A frictionless block should speed up at g sin θ. A solid ball '
                'puts some of its energy into spinning, so it speeds up at '
                'only 5/7 of that. The check averages the acceleration along '
                'the direction of travel while the object is moving.',
          ),
        ],
      );

  static const _g = previewGravity;
  static const _angle = 25 * math.pi / 180;
  static const _length = 0.62; // metres of travel before looping
  static const _start = Vec2(0.08, 0.52);

  /// A block sliding down a 25° ramp with friction.
  @override
  PreviewWorld preview(double t, double m) {
    const theta = _angle;
    const mu = 0.15;
    const length = _length;
    const start = _start;
    final down = Vec2(math.cos(theta), -math.sin(theta)); // along the ramp
    final outward = Vec2(math.sin(theta), math.cos(theta)); // normal

    final a = _g * (math.sin(theta) - mu * math.cos(theta));
    final tEnd = math.sqrt(2 * length / a);
    final local = previewLoop(t, tEnd, hold: 0.5);
    final moving = local < tEnd;
    final tt = math.min(local, tEnd);

    final s = 0.5 * a * tt * tt;
    final speed = moving ? a * tt : 0.0;
    final position = start + down * s;

    final weight = m * _g;
    final normal = weight * math.cos(theta);
    final friction = moving ? mu * normal : weight * math.sin(theta);
    final bottomY = start.y - length * math.sin(theta);
    // At the end stop the block's kinetic energy turns into heat.
    final vEnd = a * tEnd;
    final stopLoss = moving ? 0.0 : 0.5 * m * vEnd * vEnd;

    return PreviewWorld(
      position: position,
      velocity: down * speed,
      acceleration: moving ? down * a : Vec2.zero,
      forces: [
        ForceVector('gravity', Vec2(0, -weight)),
        ForceVector('normal', outward * normal),
        ForceVector('friction', -down * friction),
        ForceVector('gravity_parallel', down * (weight * math.sin(theta))),
        ForceVector(
          'gravity_perpendicular',
          -outward * (weight * math.cos(theta)),
        ),
      ],
      energy: EnergyState(
        kinetic: 0.5 * m * speed * speed,
        potential: weight * (position.y - bottomY),
        thermal: mu * normal * s + stopLoss,
      ),
      extras: const {'angle_deg': 25, 'mu': mu},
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
        ..moveTo(4, 12)
        ..lineTo(36, 31)
        ..lineTo(4, 31)
        ..close(),
      pen,
    );
    canvas.save();
    canvas.translate(16, 15);
    canvas.rotate(math.pi / 6);
    canvas.drawRect(const Rect.fromLTWH(-5, -8, 10, 8), pen);
    canvas.restore();
  }

  @override
  TheoryCheck checkTheory({
    required bool slidingBody,
    required PhysicsState? latest,
    required Iterable<TelemetrySample> samples,
  }) {
    final angle = latest?.extras['angle_deg']?.abs();
    // A solid ball puts 2/7 of its energy into spinning, so it speeds up
    // at only 5/7 of a frictionless block's rate.
    final factor = slidingBody ? 1.0 : 5 / 7;
    return TheoryCheck(
      symbol: 'a',
      quantity: 'Acceleration along the ramp',
      model: slidingBody ? 'a = g sin θ' : 'a = 5/7 g sin θ',
      unit: 'm/s²',
      spokenUnit: 'metres per second squared',
      measured: alongPathAcceleration(samples),
      predicted: angle == null
          ? null
          : factor * standardGravity * math.sin(angle * math.pi / 180),
      waitingFor: 'Let the object run down the ramp.',
    );
  }
}

const _lesson = Lesson(
  id: 'ramp',
  number: '02',
  mode: ExperimentMode.ramp,
  title: 'Inclined ramp',
  summary: 'Split gravity into parts and meet the normal force and friction.',
  why:
      'A ramp slows gravity down enough to measure, which is exactly how '
      'Galileo studied falling. Slopes are everywhere, from roads and slides '
      'to wheelchair ramps. They are also the classic place to learn how to '
      'split a force into components, and to see the normal force and '
      'friction at work.',
  idea: [
    'Gravity pulls straight down, but the object can only move along the '
        'surface. So split the weight in two: mg sin θ pulls along the slope, '
        'and mg cos θ presses into it.',
    'The ramp pushes back with a normal force that cancels the part pressing '
        'into it exactly. That is why the object neither sinks into the ramp '
        'nor lifts off.',
    'Along the slope, friction acts uphill, against the sliding. What is '
        'left over sets the acceleration. For a sliding block that is '
        'a = g(sin θ − μ cos θ).',
    'A rolling ball is different. Part of its energy goes into spinning, so '
        'a solid ball speeds up at only 5/7 of the frictionless rate. '
        'Friction at the contact point makes it roll instead of skid, and '
        'takes no energy away.',
  ],
  arrows: [
    ArrowNote(
      VectorKind.velocity,
      'Velocity',
      'Points down the slope, along the surface, and grows steadily.',
    ),
    ArrowNote(
      VectorKind.acceleration,
      'Acceleration',
      'Also along the slope, and constant. It is shorter than g, because '
          'only part of gravity acts along the ramp.',
    ),
    ArrowNote(
      VectorKind.netForce,
      'Net force',
      'Down the slope. The parts across the slope cancel, so nothing is left '
          'pushing into the ramp.',
    ),
    ArrowNote(
      VectorKind.component,
      'Components and contact forces',
      'The two parts of the weight, the normal force out of the surface, and '
          'friction pointing up the slope.',
    ),
  ],
  forces: [
    ForceNote(
      'Weight along the slope',
      'W_∥ = mg sin θ',
      'The part of gravity that drives the motion. It grows as the ramp gets '
          'steeper, up to the full weight at 90°.',
    ),
    ForceNote(
      'Weight into the slope',
      'W_⊥ = mg cos θ',
      'The part of gravity pressing the object into the ramp. It does not '
          'move the object, but it sets how hard the surfaces press together.',
    ),
    ForceNote(
      'Normal force',
      'F_N = mg cos θ',
      'Perpendicular to the ramp, pointing out of it. It is smaller than the '
          'weight and shrinks as the ramp gets steeper, reaching zero at 90°.',
    ),
    ForceNote(
      'Friction',
      'f = μF_N',
      'On a sliding block it points up the slope, against the motion. Since '
          'the normal force shrinks on steeper ramps, so does friction.',
    ),
    ForceNote(
      'Rolling grip',
      'f_s',
      'Static friction at the contact point spins a ball up as it rolls. It '
          'does no work, but the spin takes a share of the energy, which is '
          'why a ball is slower than a frictionless block.',
    ),
  ],
  equations: [
    LessonEquation(
      'a = g(sin θ − μ cos θ)',
      'A block sliding down with kinetic friction.',
      [
        SymbolNote('θ', 'Angle of the ramp from level'),
        SymbolNote('μ', 'Coefficient of kinetic friction, with no unit'),
      ],
    ),
    LessonEquation(
      'a = 5/7 g sin θ',
      'A solid ball rolling without slipping.',
      [SymbolNote('5/7', 'The share of its energy that moves it forward')],
    ),
    LessonEquation(
      'F_N = mg cos θ',
      'The normal force on the slope, for any object.',
    ),
    LessonEquation(
      'μ = tan θ − a / (g cos θ)',
      'The first equation turned around. A measured acceleration gives you '
          'the friction coefficient, which is how the app reports μ.',
    ),
  ],
  equipment: [
    'A board, shelf or large book propped up as a ramp',
    'A ball to roll, or a small block to slide',
    'A ruler to set the scale',
    'A protractor, only if you want to check the angle the app measures',
  ],
  steps: [
    'Prop the ramp at 10° to 30°. Steeper runs are fast and blur.',
    'Put the phone to the side, square to the ramp, so the ramp runs across '
        'the picture.',
    'Hold the ruler against the side of the ramp to set the scale.',
    'Mark the ball or block and confirm the box.',
    'Start, then release the object from rest near the top. In the '
        'measurement panel, choose rolling ball or sliding block so the '
        'prediction uses the right model.',
  ],
  expect: [
    'At 20°, a rolling ball accelerates at about 2.4 m/s², while a '
        'frictionless block would reach 3.4 m/s².',
    'The angle comes from the picture. If the numbers look off, check it '
        'with a protractor.',
    'A sliding block comes in under g sin θ. The gap is friction, and the app '
        'reports the μ that explains it.',
  ],
  mistakes: [
    Mistake(
      'Using g sin θ for a rolling ball.',
      'That formula assumes nothing spins. A rolling ball is about 30 '
          'percent slower, so choose rolling ball in the panel.',
    ),
    Mistake(
      'Thinking the normal force equals mg.',
      'On a slope it is mg cos θ. Only on level ground is it the full weight.',
    ),
    Mistake(
      'Drawing friction down the slope.',
      'Friction opposes the sliding, so for an object moving down it points '
          'up the slope.',
    ),
    Mistake(
      'Filming the ramp at an angle.',
      'If the camera is not square to the ramp, the angle in the picture is '
          'not the real one, and every prediction shifts with it.',
    ),
  ],
);
