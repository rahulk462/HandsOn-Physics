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

/// A cart rolling down a ramp and along the floor: where its energy goes.
class Energy extends Experiment {
  const Energy()
    : super(
        mode: ExperimentMode.energy,
        description: 'Follow energy from height to speed to heat.',
        equation: 'mgh = ½mv² + fd',
        conditions: 'θ = 25° · μ = 0.2 · starts at rest',
        concepts: 'Kinetic / potential / work by friction',
        question: 'Where does the energy go?',
        lesson: _lesson,
        stillTime: 0.32,
        trajectoryEnd: 1.2,
        howItWorks: const [
          HowItWorks(
            'Height zero',
            'Potential energy needs a height to measure from. The backend '
                'uses the lowest point the cart has reached since you '
                'started. Roll it to the bottom once, or start it there, and '
                'from then on the bottom of the ramp is zero.',
          ),
          HowItWorks(
            'The three bars',
            'Kinetic energy is ½mv² from the measured speed. Potential '
                'energy is mgh from the measured height. Lost energy is what '
                'the run started with minus the other two. Together the bars '
                'always add up to the energy the cart had when you let go.',
          ),
          HowItWorks(
            'When a run starts',
            'A run starts the moment the cart moves off after sitting still. '
                'The bars keep that run\'s result after the cart stops, '
                'until you start it again. Lifting the cart by hand adds '
                'energy, so it never counts as lost.',
          ),
          HowItWorks(
            'Measured against predicted',
            'If nothing were lost, all the potential energy the cart gave up '
                'would become kinetic energy, so its speed would be '
                '√(2gΔh). The check compares that with the measured speed. '
                'The gap is the work friction did.',
          ),
        ],
      );

  static const _g = previewGravity;
  static const _angle = 25 * math.pi / 180;
  static const _mu = 0.2;
  static const _length = 0.35; // metres down the ramp
  static const _start = Vec2(0.07, 0.36);

  static Vec2 get _down => Vec2(math.cos(_angle), -math.sin(_angle));
  static Vec2 get _outward => Vec2(math.sin(_angle), math.cos(_angle));
  static Vec2 get _rampEnd => _start + _down * _length;

  /// The cart slides down the ramp, then along the floor until friction
  /// stops it. Height is measured from the floor.
  @override
  PreviewWorld preview(double t, double m) {
    final down = _down;
    final rampEnd = _rampEnd;
    final aRamp = _g * (math.sin(_angle) - _mu * math.cos(_angle));
    final tRamp = math.sqrt(2 * _length / aRamp);
    final vBottom = aRamp * tRamp;
    const aFlat = _mu * _g;
    final tFlat = vBottom / aFlat;
    final local = previewLoop(t, tRamp + tFlat, hold: 0.6);
    final floorY = rampEnd.y;
    final weight = m * _g;

    final Vec2 position, velocity, acceleration;
    final List<ForceVector> forces;
    final double lost;
    if (local < tRamp) {
      final s = 0.5 * aRamp * local * local;
      position = _start + down * s;
      velocity = down * (aRamp * local);
      acceleration = down * aRamp;
      final normal = weight * math.cos(_angle);
      forces = [
        ForceVector('normal', _outward * normal),
        ForceVector('friction', -down * (_mu * normal)),
        ForceVector('gravity_parallel', down * (weight * math.sin(_angle))),
        ForceVector('gravity_perpendicular', -_outward * normal),
      ];
      lost = _mu * normal * s;
    } else {
      final tt = math.min(local - tRamp, tFlat);
      final d = vBottom * tt - 0.5 * aFlat * tt * tt;
      final v = vBottom - aFlat * tt;
      final moving = v > 1e-6;
      position = Vec2(rampEnd.x + d, floorY);
      velocity = Vec2(v, 0);
      acceleration = moving ? const Vec2(-aFlat, 0) : Vec2.zero;
      forces = [
        ForceVector('gravity', Vec2(0, -weight)),
        ForceVector('normal', Vec2(0, weight)),
        if (moving) ForceVector('friction', Vec2(-_mu * weight, 0)),
      ];
      lost = _mu * weight * math.cos(_angle) * _length + _mu * weight * d;
    }

    final start = weight * (_start.y - floorY);
    final potential = weight * math.max(0, position.y - floorY);
    return PreviewWorld(
      position: position,
      velocity: velocity,
      acceleration: acceleration,
      forces: forces,
      energy: EnergyState(
        kinetic: 0.5 * m * velocity.length * velocity.length,
        potential: potential,
        thermal: lost,
      ),
      extras: {
        if (local < tRamp) 'angle_deg': -25,
        'height_m': position.y - floorY,
        'energy_start': start,
        'energy_lost': lost,
        'energy_lost_fraction': lost / start,
        'speed_no_loss': math.sqrt(2 * (start - potential) / m),
      },
    );
  }

  @override
  PreviewScenery scenery(double t) {
    const r = previewObjectRadiusM;
    final surface = _start - _outward * r;
    final top = surface - _down * 0.04;
    final bottom = surface + _down * _length;
    final corner = Vec2(top.x, bottom.y);
    return PreviewScenery(
      solids: [
        [top, bottom, corner],
      ],
      ground: [(Vec2(0, bottom.y), Vec2(0.86, bottom.y))],
    );
  }

  @override
  void paintSymbol(Canvas canvas, Paint pen, Paint fill) {
    // A ramp with three energy bars beside it.
    canvas.drawPath(
      Path()
        ..moveTo(3, 12)
        ..lineTo(22, 31)
        ..lineTo(3, 31)
        ..close(),
      pen,
    );
    canvas.drawRect(const Rect.fromLTWH(26, 22, 3, 9), pen);
    canvas.drawRect(const Rect.fromLTWH(31, 14, 3, 17), pen);
    canvas.drawRect(const Rect.fromLTWH(36, 25, 2, 6), pen);
  }

  @override
  TheoryCheck checkTheory({
    required bool slidingBody,
    required PhysicsState? latest,
    required Iterable<TelemetrySample> samples,
  }) => TheoryCheck(
    symbol: 'v',
    quantity: 'Speed after dropping Δh',
    model: 'v = √(2gΔh) with nothing lost',
    unit: 'm/s',
    spokenUnit: 'metres per second',
    measured: latest?.extras['speed_no_loss'] == null
        ? null
        : latest?.velocity?.length,
    predicted: latest?.extras['speed_no_loss'],
    waitingFor: 'Let the cart go from rest near the top of the ramp.',
  );
}

const _lesson = Lesson(
  id: 'energy',
  number: '06',
  mode: ExperimentMode.energy,
  title: 'Energy',
  summary:
      'Watch a cart trade height for speed, and see how much friction takes.',
  why:
      'Roller coasters have no engine after the first hill. Every drop, '
      'loop and climb is paid for by the height the train started at, and '
      'each ride is a little shorter than a perfect one because friction '
      'and air take a share. Keeping track of energy lets you predict '
      'motion without knowing every force along the way.',
  idea: [
    'Gravitational potential energy is stored by height: U = mgh. Kinetic '
        'energy is energy of motion: K = ½mv². As the cart rolls down, U '
        'turns into K.',
    'Friction does negative work on the cart. The energy it takes does not '
        'vanish: it becomes heat and sound in the wheels and the track. '
        'Here that is the lost energy bar.',
    'The total, K + U + lost, stays the same the whole way. That is '
        'conservation of energy, and it holds even though the cart '
        'speeds up and then slows down.',
    'Only height matters for U, not the path. A steep ramp and a shallow '
        'one of the same height give the same speed at the bottom, if '
        'nothing is lost.',
  ],
  arrows: [
    ArrowNote(
      VectorKind.velocity,
      'Velocity',
      'Grows down the ramp as U turns into K, then shrinks along the floor '
          'as friction takes K away.',
    ),
    ArrowNote(
      VectorKind.acceleration,
      'Acceleration',
      'Down the slope on the ramp, then backwards along the floor while '
          'friction slows the cart.',
    ),
    ArrowNote(
      VectorKind.netForce,
      'Net force',
      'Points the same way as the acceleration, mass times acceleration.',
    ),
    ArrowNote(
      VectorKind.component,
      'Gravity and friction',
      'On the ramp, gravity is split into a part along the slope, which '
          'does the work that speeds the cart up, and a part into it. '
          'Friction points against the motion.',
    ),
  ],
  forces: [
    ForceNote(
      'Gravity along the slope',
      'W_∥ = mg sin θ',
      'Does positive work on the way down. Over the whole ramp that work is '
          'exactly mgh, the potential energy given up.',
    ),
    ForceNote(
      'Friction',
      'f',
      'Does negative work, W = −fd. That work is the energy lost to heat '
          'and sound.',
    ),
  ],
  equations: [
    LessonEquation(
      'K + U + E_{lost} = E_{start}',
      'Conservation of energy, with the bars from the panel.',
      [
        SymbolNote('K = ½mv²', 'Kinetic energy, in joules'),
        SymbolNote('U = mgh', 'Gravitational potential energy'),
        SymbolNote('E_{lost}', 'Work done by friction, as heat and sound'),
      ],
    ),
    LessonEquation(
      'v = √(2gh)',
      'Speed after dropping a height h, if nothing is lost. The theory check '
          'compares this with what the cart really did.',
    ),
    LessonEquation(
      'W_f = −fd',
      'Work done by friction over a distance d. It is always negative, '
          'because friction points against the motion.',
    ),
  ],
  equipment: [
    'A board or large book propped up as a ramp, ending on a flat table',
    'A cart, toy car or small block',
    'A kitchen scale',
    'A ruler to set the scale',
  ],
  steps: [
    'Prop the ramp at 10° to 30° so the cart rolls off onto the table.',
    'Put the camera to the side, square to the ramp, so the ramp and the '
        'flat run after it are both in the picture.',
    'Hold the ruler against the side of the ramp to set the scale.',
    'Mark the cart and enter its mass.',
    'Start with the cart at the bottom, so the app learns where height zero '
        'is. Then hold it still near the top and let go.',
  ],
  expect: [
    'The potential bar shrinks as the kinetic bar grows on the way down.',
    'A lost bar that grows the whole run, faster on the floor, where nothing '
        'is feeding the kinetic energy.',
    'A measured speed at the bottom below √(2gh). For a toy car, often 70 to '
        '90 percent of it.',
  ],
  mistakes: [
    Mistake(
      'Thinking energy disappears.',
      'It changes form. The lost energy is still there, as warmth in the '
          'wheels and track and as sound.',
    ),
    Mistake(
      'Measuring height along the ramp.',
      'h is the vertical drop, not the distance along the slope. That is '
          'why the app measures height from the picture.',
    ),
    Mistake(
      'Pushing the cart off.',
      'A push gives it kinetic energy at the start, so the bars no longer '
          'start full of potential energy. Let go from rest.',
    ),
    Mistake(
      'Starting with the cart at the top.',
      'The app finds height zero from the lowest point it has seen. Start '
          'at the bottom, or roll it down once first.',
    ),
  ],
);
