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

/// Two carts of different masses colliding: momentum before and after,
/// elastic against inelastic.
class Momentum extends Experiment {
  const Momentum()
    : super(
        mode: ExperimentMode.momentum,
        description: 'Weigh two carts. Watch momentum survive the crash.',
        equation: 'm₁v₁ + m₂v₂ = (m₁ + m₂)v′',
        conditions: 'Carts stick · m₂ = 2m₁ · rolling friction',
        concepts: 'Momentum / elastic and inelastic / system',
        question: 'Is momentum still there when carts stick?',
        lesson: _lesson,
        stillTime: 0.3,
        trajectoryEnd: .9,
        howItWorks: const [
          HowItWorks(
            'Two objects, two masses',
            'During setup you mark both objects and enter a mass for each. '
                'The backend follows each one separately, so each has its '
                'own velocity, and it multiplies each velocity by that '
                'object\'s own mass.',
          ),
          HowItWorks(
            'Momentum readouts',
            'p₁ and p₂ are each object\'s momentum along the track, mass '
                'times velocity, with right as positive. An object moving '
                'left has negative momentum. The total is p₁ plus p₂, and '
                'it updates live, so you can watch it stay steady through '
                'the impact.',
          ),
          HowItWorks(
            'Before and after',
            'Velocities come from a smooth curve through the last few '
                'frames, so right at the impact they blur together. The '
                'backend takes "before" from the fastest approach it saw '
                'while the objects were close, and "after" a quarter of a '
                'second after they bounce apart or start moving together.',
          ),
          HowItWorks(
            'Elastic or inelastic',
            'The coefficient of restitution, e, is how fast the objects '
                'separate divided by how fast they approached. Near 1 is '
                'elastic, near 0 means they stuck together. The panel also '
                'shows what share of the kinetic energy survived.',
          ),
          HowItWorks(
            'Measured against predicted',
            'With no outside push along the track, total momentum after '
                'should equal total momentum before, whatever kind of '
                'collision it was. Friction with the track makes them differ '
                'a little, more the slower the carts.',
          ),
        ],
        twoObjects: true,
      );

  static const _cartY = 0.06;
  static const _cartX0 = 0.06;
  static const _cartU = 0.9; // initial speed, m/s
  static const _cartDecel = 0.25; // rolling friction, m/s²
  static const _contactX = 0.42;
  static const _impact = 0.06; // seconds the carts are in contact
  static const _partnerHalf = 0.03; // the parked cart is bigger: 2m

  /// Timing of one loop. The carts stick, so after the impact they share
  /// one velocity: a third of the first cart's, since the partner is 2m.
  static ({double tHit, double vHit, double vAfter, double local}) _clock(
    double t,
  ) {
    const u = _cartU;
    const decel = _cartDecel;
    final tHit =
        (u - math.sqrt(u * u - 2 * decel * (_contactX - _cartX0))) / decel;
    final vHit = u - decel * tHit;
    final vAfter = vHit / 3; // m u = 3m v
    final tStop = _impact + vAfter / decel;
    return (
      tHit: tHit,
      vHit: vHit,
      vAfter: vAfter,
      local: previewLoop(t, tHit + tStop, hold: 0.6),
    );
  }

  /// A cart rolling into a parked cart twice its mass. They stick and roll
  /// on together at a third of the speed until friction stops them.
  @override
  PreviewWorld preview(double t, double m) {
    const decel = _cartDecel;
    const impact = _impact;
    final (:tHit, :vHit, :vAfter, :local) = _clock(t);

    final double x;
    final double v;
    final double a;
    var contactForce = 0.0;
    if (local < tHit) {
      x = _cartX0 + _cartU * local - 0.5 * decel * local * local;
      v = _cartU - decel * local;
      a = -decel;
    } else if (local < tHit + impact) {
      final f = (local - tHit) / impact;
      x = _contactX + vAfter * (local - tHit) * f;
      v = vHit + (vAfter - vHit) * f;
      a = (vAfter - vHit) / impact;
      contactForce = m * a;
    } else {
      final tt = math.min(local - tHit - impact, vAfter / decel);
      x = _contactX + vAfter * impact / 2 + vAfter * tt - 0.5 * decel * tt * tt;
      v = vAfter - decel * tt;
      a = v.abs() < 1e-6 ? 0 : -decel;
    }

    final frictionX = v.abs() < 1e-6 ? 0.0 : -v.sign * m * decel;
    final kinetic = 0.5 * m * v * v;
    return PreviewWorld(
      position: Vec2(x, _cartY),
      velocity: Vec2(v, 0),
      acceleration: Vec2(a, 0),
      forces: [
        ForceVector('friction', Vec2(frictionX, 0)),
        if (contactForce != 0) ForceVector('normal', Vec2(contactForce, 0)),
      ],
      energy: EnergyState(
        kinetic: kinetic,
        potential: 0,
        thermal: math.max(0, 0.5 * m * _cartU * _cartU - kinetic),
      ),
      extras: {
        'momentum_x': m * v,
        'momentum_1_x': m * v,
        'momentum_2_x': local < tHit ? 0 : 2 * m * v,
        'momentum_total_x': local < tHit ? m * v : 3 * m * v,
      },
    );
  }

  @override
  PreviewScenery scenery(double t) {
    const track = _cartY - previewObjectRadiusM;
    final (:tHit, vHit: _, vAfter: _, :local) = _clock(t);
    // Parked until hit, then stuck to the first cart's front.
    final x = local < tHit
        ? _contactX + previewObjectRadiusM + _partnerHalf
        : preview(t, 1).position.x + previewObjectRadiusM + _partnerHalf;
    return PreviewScenery(
      ground: const [(Vec2(0, track), Vec2(0.86, track))],
      boxes: [
        (
          center: Vec2(x, track + _partnerHalf),
          half: const Vec2(_partnerHalf, _partnerHalf),
        ),
      ],
    );
  }

  @override
  void paintSymbol(Canvas canvas, Paint pen, Paint fill) {
    // Two carts stuck together, moving off as one.
    canvas.drawRect(const Rect.fromLTWH(4, 17, 10, 9), pen);
    canvas.drawRect(const Rect.fromLTWH(14, 13, 14, 13), pen);
    canvas.drawLine(const Offset(30, 20), const Offset(38, 20), pen);
    canvas.drawPath(
      Path()
        ..moveTo(35, 17)
        ..lineTo(38, 20)
        ..lineTo(35, 23),
      pen,
    );
    canvas.drawLine(const Offset(2, 30), const Offset(38, 30), pen);
  }

  @override
  TheoryCheck checkTheory({
    required bool slidingBody,
    required PhysicsState? latest,
    required Iterable<TelemetrySample> samples,
  }) => TheoryCheck(
    symbol: 'p',
    quantity: 'Total momentum after impact',
    model: 'm₁v₁ + m₂v₂ before = after',
    unit: 'kg m/s',
    spokenUnit: 'kilogram metres per second',
    measured: latest?.extras['momentum_after'],
    predicted: latest?.extras['momentum_before'],
    waitingFor: 'Roll one object into the other.',
  );
}

const _lesson = Lesson(
  id: 'momentum',
  number: '05',
  mode: ExperimentMode.momentum,
  title: 'Momentum',
  summary:
      'Crash carts of different masses, bouncy or sticky, and check that '
      'the total momentum never changes.',
  why:
      'When two cars collide, investigators work backwards from where the '
      'wreckage slid to how fast each car was going. They can do it because '
      'total momentum is the same just before and just after any collision, '
      'even one where everything crumples and sticks together. Kinetic '
      'energy does not survive like that, and comparing the two tells you '
      'what kind of collision it was.',
  idea: [
    'Momentum is mass times velocity, p = mv. A heavy cart moving slowly can '
        'carry as much momentum as a light cart moving fast. It is a vector: '
        'with right as positive, a cart moving left has negative momentum.',
    'The two carts make a system. During the impact they push on each other '
        'with equal and opposite forces for the same time, so the momentum '
        'one gains, the other loses. The total only changes if something '
        'outside the system pushes, like friction from the track.',
    'In an elastic collision the carts bounce apart and keep all their '
        'kinetic energy. In an inelastic one they bounce but lose some. In a '
        'perfectly inelastic one they stick and move off together, and the '
        'most kinetic energy is lost. Momentum is conserved in all three.',
    'When carts stick, the shared velocity is the total momentum divided by '
        'the total mass: v′ = (m₁v₁ + m₂v₂) / (m₁ + m₂). A light cart hitting '
        'a heavy one leaves slowly.',
  ],
  arrows: [
    ArrowNote(
      VectorKind.velocity,
      'Velocity',
      'Drawn on both carts. Before the impact only the rolled cart has one. '
          'Afterwards, compare their lengths: the lighter cart changes '
          'velocity more.',
    ),
    ArrowNote(
      VectorKind.acceleration,
      'Acceleration',
      'Almost zero while the carts roll freely, then a sharp spike during '
          'the impact, pointing away from the other cart.',
    ),
    ArrowNote(
      VectorKind.netForce,
      'Net force',
      'The push from the other cart during the impact. It is equal and '
          "opposite on the two carts, which is Newton's third law.",
    ),
    ArrowNote(
      VectorKind.component,
      'Friction',
      'A small force from the track against the motion. It comes from '
          'outside the two carts, so it slowly drains their total momentum.',
    ),
  ],
  forces: [
    ForceNote(
      'Contact force',
      'F_{12} = −F_{21}',
      'Each cart pushes on the other just as hard, in opposite directions, '
          'for exactly the same time. That is why momentum is conserved.',
    ),
    ForceNote(
      'Impulse',
      'J = FΔt = Δp',
      'The same impulse acts on both carts, in opposite directions. It '
          'changes the velocity of the light cart more than the heavy one.',
    ),
    ForceNote(
      'Friction',
      'f',
      'An outside force, so it changes the total momentum. Comparing just '
          'before and just after the impact keeps its effect small.',
    ),
  ],
  equations: [
    LessonEquation(
      'm_1u_1 + m_2u_2 = m_1v_1 + m_2v_2',
      'Total momentum before the impact equals total momentum after, for '
          'any collision.',
      [
        SymbolNote('m_1, m_2', 'Masses of the two carts, in kg'),
        SymbolNote('u_1, u_2', 'Velocities before the impact'),
        SymbolNote('v_1, v_2', 'Velocities after the impact'),
      ],
    ),
    LessonEquation(
      'v′ = (m_1u_1 + m_2u_2) / (m_1 + m_2)',
      'Perfectly inelastic: the carts stick and share one velocity.',
    ),
    LessonEquation(
      'e = (v_2 − v_1) / (u_1 − u_2)',
      'Coefficient of restitution. 1 is elastic, 0 means they stuck.',
    ),
    LessonEquation(
      'K = ½mv²',
      'Kinetic energy. Add it up for both carts before and after to see how '
          'much the collision kept.',
    ),
  ],
  equipment: [
    'Two carts or toy cars on a smooth, level track or table',
    'Something to make one heavier, such as coins or clay taped on top',
    'Velcro or putty on the bumpers, for a collision where they stick',
    'A kitchen scale',
    'A ruler to set the scale',
  ],
  steps: [
    'Weigh both carts. Make one about twice as heavy as the other.',
    'Place the camera so both carts and their whole path are in the '
        'picture, looking straight at the track from the side.',
    'Lay the ruler along the track and set the scale.',
    'Mark the cart you will roll, then mark the cart it will hit.',
    'Enter both masses: the cart you marked first is m₁.',
    'Start, then roll the first cart gently into the second. Try it once '
        'with bare bumpers and once with velcro so they stick.',
  ],
  expect: [
    'Total momentum after within about 10 percent of before, for both the '
        'bouncy and the sticky collision.',
    'For sticky bumpers, e near 0, and less kinetic energy kept. With m₂ '
        'twice m₁ and the second cart at rest, about a third survives.',
    'For bouncy bumpers, e between about 0.5 and 0.9.',
  ],
  mistakes: [
    Mistake(
      'Thinking momentum is lost when the carts stick.',
      'Kinetic energy is lost. Momentum is not: the pair moves off slower, '
          'but with more mass, and the product is the same.',
    ),
    Mistake(
      'Adding speeds instead of velocities.',
      'A cart that bounces back has negative momentum. Ignoring the sign '
          'makes momentum seem to appear from nowhere.',
    ),
    Mistake(
      'Mixing up which mass is which.',
      'm₁ is the cart you marked first. Swapping the masses makes the totals '
          'disagree even when the run was good.',
    ),
    Mistake(
      'Rolling too fast.',
      'Fast carts blur, and the impact can fall between frames. A gentle '
          'roll tracks cleanly.',
    ),
  ],
);
