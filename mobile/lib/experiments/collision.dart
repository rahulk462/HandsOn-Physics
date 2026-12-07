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

/// Two carts meeting on a track: momentum and impulse.
class Collision extends Experiment {
  const Collision()
    : super(
        mode: ExperimentMode.collision,
        description: 'Trace momentum through an impact.',
        equation: 'm₁u₁ + m₂u₂ = m₁v₁ + m₂v₂',
        conditions: 'Elastic impact · m₂ = 2m₁ · rolling friction',
        concepts: 'Momentum / impulse / transfer',
        question: 'Where does momentum go?',
        lesson: _lesson,
        stillTime: 0.3,
        trajectoryEnd: .58,
        howItWorks: const [
          HowItWorks(
            'Two objects',
            'During setup you mark both objects. The backend follows each '
                'one separately, so each has its own velocity. It uses the '
                'mass you entered for both, so two objects of about the same '
                'mass give the fairest result.',
          ),
          HowItWorks(
            'Momentum',
            'The momentum readout is mass times velocity, p = mv, for the '
                'first object. The backend adds up both objects\' momentum '
                'just before they touch and again just after they separate.',
          ),
          HowItWorks(
            'Restitution',
            'The coefficient of restitution, e, is how fast the objects move '
                'apart after the impact divided by how fast they approached. '
                'An e of 1 is a perfectly elastic bounce, and 0 means they '
                'stuck together.',
          ),
          HowItWorks(
            'Measured against predicted',
            'Momentum is conserved when no outside force acts, so total '
                'momentum after should equal total momentum before. Friction '
                'with the track makes them differ a little, more the slower '
                'and longer the run.',
          ),
        ],
        twoObjects: true,
      );

  static const _cartY = 0.06;
  static const _cartX0 = 0.06;
  static const _cartU = 0.9; // initial speed, m/s
  static const _cartDecel = 0.25; // rolling friction, m/s²
  static const _contactX = 0.5;
  static const _impact = 0.06; // seconds the carts are in contact
  static const _partnerHalf = 0.03; // the parked cart is a bit bigger

  /// Timing of one collision loop, shared by the cart and its partner.
  static ({double tHit, double vHit, double vAfter, double local}) _clock(
    double t,
  ) {
    const u = _cartU;
    const decel = _cartDecel;
    // Approach phase: x = x0 + u t - ½ d t², solved for the contact point.
    final tHit =
        (u - math.sqrt(u * u - 2 * decel * (_contactX - _cartX0))) / decel;
    final vHit = u - decel * tHit;
    final vAfter = -vHit / 3; // elastic, m against 2m
    final tStop = _impact + vAfter.abs() / decel;
    return (
      tHit: tHit,
      vHit: vHit,
      vAfter: vAfter,
      local: previewLoop(t, tHit + tStop, hold: 0.6),
    );
  }

  /// Centre of the parked cart. After the hit it leaves at two thirds of
  /// the first cart's speed and rolls to a stop.
  static double _partnerX(double t) {
    final (:tHit, :vHit, vAfter: _, :local) = _clock(t);
    const rest = _contactX + previewObjectRadiusM + _partnerHalf;
    if (local < tHit + _impact) return rest;
    final v2 = vHit * 2 / 3;
    final tt = math.min(local - tHit - _impact, v2 / _cartDecel);
    return rest + v2 * tt - 0.5 * _cartDecel * tt * tt;
  }

  /// A cart rolling into a parked cart twice its mass, elastically.
  /// We track the first cart, which bounces back at a third of its speed.
  @override
  PreviewWorld preview(double t, double m) {
    const y = _cartY;
    const x0 = _cartX0;
    const u = _cartU;
    const decel = _cartDecel;
    const contactX = _contactX;
    const impact = _impact;
    final (:tHit, :vHit, :vAfter, :local) = _clock(t);

    final double x;
    final double v;
    final double a;
    var contactForce = 0.0;
    if (local < tHit) {
      x = x0 + u * local - 0.5 * decel * local * local;
      v = u - decel * local;
      a = -decel;
    } else if (local < tHit + impact) {
      // During contact, speed changes linearly from vHit to vAfter.
      final f = (local - tHit) / impact;
      x = contactX;
      v = vHit + (vAfter - vHit) * f;
      a = (vAfter - vHit) / impact;
      contactForce = m * a;
    } else {
      final tt = math.min(local - tHit - impact, vAfter.abs() / decel);
      x = contactX + vAfter * tt + 0.5 * decel * tt * tt;
      v = vAfter + decel * tt;
      a = v.abs() < 1e-6 ? 0 : decel;
    }

    final frictionX = v.abs() < 1e-6 ? 0.0 : -v.sign * m * decel;
    final travelled = local < tHit
        ? x - x0
        : (contactX - x0) + (contactX - x).abs();

    return PreviewWorld(
      position: Vec2(x, y),
      velocity: Vec2(v, 0),
      acceleration: Vec2(a, 0),
      forces: [
        ForceVector('friction', Vec2(frictionX, 0)),
        if (contactForce != 0) ForceVector('normal', Vec2(contactForce, 0)),
      ],
      energy: EnergyState(
        kinetic: 0.5 * m * v * v,
        potential: 0,
        thermal: m * decel * travelled,
      ),
      extras: {'momentum_x': m * v, 'momentum_y': 0},
    );
  }

  @override
  PreviewScenery scenery(double t) {
    const track = _cartY - previewObjectRadiusM;
    return PreviewScenery(
      ground: const [(Vec2(0, track), Vec2(0.86, track))],
      boxes: [
        (
          center: Vec2(_partnerX(t), track + _partnerHalf),
          half: const Vec2(_partnerHalf, _partnerHalf),
        ),
      ],
    );
  }

  @override
  void paintSymbol(Canvas canvas, Paint pen, Paint fill) {
    canvas.drawRect(const Rect.fromLTWH(3, 16, 11, 10), pen);
    canvas.drawRect(const Rect.fromLTWH(26, 12, 12, 14), pen);
    canvas.drawLine(const Offset(15, 21), const Offset(23, 21), pen);
    canvas.drawPath(
      Path()
        ..moveTo(20, 18)
        ..lineTo(23, 21)
        ..lineTo(20, 24),
      pen,
    );
    canvas.drawLine(const Offset(3, 30), const Offset(38, 30), pen);
  }

  @override
  TheoryCheck checkTheory({
    required bool slidingBody,
    required PhysicsState? latest,
    required Iterable<TelemetrySample> samples,
  }) => TheoryCheck(
    symbol: 'p',
    quantity: 'Total momentum after impact',
    model: 'p after = p before',
    unit: 'kg m/s',
    spokenUnit: 'kilogram metres per second',
    measured: latest?.extras['momentum_after'],
    predicted: latest?.extras['momentum_before'],
    waitingFor: 'Roll one object into the other.',
  );
}

const _lesson = Lesson(
  id: 'collision',
  number: '04',
  mode: ExperimentMode.collision,
  title: 'Collision',
  summary: 'Trace momentum through an impact and see where the energy goes.',
  why:
      'Car safety, sport, rocket launches and particle physics all rest on '
      'one rule: in a collision, the total momentum does not change. It works '
      'even when you know nothing about the forces during the impact, which '
      'makes it one of the most useful laws in physics.',
  idea: [
    'Momentum is mass times velocity, p = mv. It is a vector, so direction '
        'matters: with right as positive, an object moving left has negative '
        'momentum.',
    'During the impact the two objects push on each other with equal and '
        'opposite forces, for the same short time. So whatever momentum one '
        'gains, the other loses, and the total stays the same.',
    'Force times time is called impulse, and it equals the change in '
        'momentum. Crumple zones and airbags make the impact last longer, so '
        'the force is smaller for the same change.',
    'Kinetic energy is different. A perfectly elastic collision keeps it, '
        'but a real one turns some into sound, heat and bending. The '
        'coefficient of restitution measures how bouncy the impact was.',
  ],
  arrows: [
    ArrowNote(
      VectorKind.velocity,
      'Velocity',
      'Before the impact, only the rolled object has one. Afterwards, the '
          'arrows show how the motion was shared out.',
    ),
    ArrowNote(
      VectorKind.acceleration,
      'Acceleration',
      'Almost zero while the objects roll freely, then a sharp spike during '
          'the impact, pointing away from the other object.',
    ),
    ArrowNote(
      VectorKind.netForce,
      'Net force',
      'The contact push during the impact. It is equal and opposite on the '
          "two objects, which is Newton's third law.",
    ),
    ArrowNote(
      VectorKind.component,
      'Forces',
      "Weight and the table's normal force cancel vertically. Between "
          'impacts, rolling friction slowly slows each object.',
    ),
  ],
  forces: [
    ForceNote(
      'Contact force',
      'F_{12} = −F_{21}',
      'Each object pushes on the other just as hard, in opposite directions, '
          'for exactly the same time.',
    ),
    ForceNote(
      'Impulse',
      'J = FΔt = Δp',
      'The total push of the impact. The same impulse changes the velocity '
          'of a light object more than a heavy one.',
    ),
    ForceNote(
      'Weight and normal force',
      'F_N = mg',
      'They cancel on a level table, so they do not change the horizontal '
          'momentum.',
    ),
    ForceNote(
      'Rolling friction',
      'f',
      'A force from outside the two objects, so it slowly drains momentum. '
          'Comparing just before and just after the impact keeps its effect '
          'small.',
    ),
  ],
  equations: [
    LessonEquation(
      'm_1u_1 + m_2u_2 = m_1v_1 + m_2v_2',
      'Total momentum before the impact equals total momentum after.',
      [
        SymbolNote('m_1, m_2', 'Masses of the two objects'),
        SymbolNote('u_1, u_2', 'Velocities before the impact'),
        SymbolNote('v_1, v_2', 'Velocities after the impact'),
      ],
    ),
    LessonEquation('p = mv', 'Momentum of one object, in kg m/s.'),
    LessonEquation(
      'e = (v_2 − v_1) / (u_1 − u_2)',
      'Coefficient of restitution: how fast they separate over how fast they '
          'approached. 1 is perfectly elastic, 0 means they stick together.',
    ),
  ],
  equipment: [
    'Two balls or toy cars on a smooth, level table',
    'A ruler to set the scale',
    'A kitchen scale, if you want real masses',
  ],
  steps: [
    'Place the phone so both objects and their whole path are in the '
        'picture.',
    'Lay the ruler along the path and set the scale.',
    'Mark the object you will roll first, then mark the object it will hit.',
    'Enter the mass. Weigh the objects if you can.',
    'Start, then roll the first object gently into the second.',
  ],
  expect: [
    'Total momentum after the impact within about 10 percent of before. The '
        'theory check compares the two.',
    'A coefficient of restitution between about 0.5 and 0.9 for most balls '
        'and toy cars.',
    'Less kinetic energy after than before. The rest became sound, heat and '
        'bending.',
  ],
  mistakes: [
    Mistake(
      'Forgetting that momentum has a direction.',
      'An object that bounces back has negative momentum. Adding speeds '
          'instead of velocities makes momentum seem to appear from nowhere.',
    ),
    Mistake(
      'Expecting kinetic energy to be conserved too.',
      'Momentum always is, when nothing outside pushes. Kinetic energy is '
          'only kept in a perfectly elastic collision.',
    ),
    Mistake(
      'Thinking the heavier object pushes harder.',
      'The forces are equal and opposite. The lighter object just changes '
          'velocity more, because the same impulse moves less mass.',
    ),
    Mistake(
      'Rolling too fast.',
      'Fast objects blur, and the impact can fall between frames. A gentle '
          'roll tracks cleanly.',
    ),
  ],
);
