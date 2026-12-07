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

/// A ball thrown or dropped: projectile motion under gravity alone.
class FreeFall extends Experiment {
  const FreeFall()
    : super(
        mode: ExperimentMode.freeFall,
        description: 'Follow a flight. Reveal gravity.',
        equation: 'a_y = −g',
        conditions: 'Projectile · no air resistance',
        concepts: 'Trajectory / velocity / gravity',
        question: 'What changes during a flight?',
        lesson: _lesson,
        stillTime: 0.3,
        trajectoryEnd: .54,
        howItWorks: const [
          HowItWorks(
            'What the arrows show',
            'The green velocity arrow points along the path and shrinks to '
                'nothing at the top of the flight, then grows pointing '
                'down. The red acceleration arrow should point straight '
                'down and stay the same length the whole time the object is '
                'in the air, because gravity is the only force that matters.',
          ),
          HowItWorks(
            'What the graph should look like',
            'Pick velocity. The dashed vertical line is a straight line '
                'sloping down, and its slope is about −9.8 m/s². The solid '
                'horizontal line stays flat, because nothing pushes the '
                'object sideways once it leaves your hand.',
          ),
          HowItWorks(
            'How g is measured',
            'The check averages the vertical acceleration over every frame '
                'where the object is moving down faster than 0.1 m/s, so the '
                'moments in your hand and on the floor are left out. It '
                'compares that average with g = 9.81 m/s².',
          ),
        ],
      );

  static const _floor = 0.04;
  static const _g = previewGravity;

  /// A ball launched up and to the right.
  @override
  PreviewWorld preview(double t, double m) {
    const start = Vec2(0.06, 0.18);
    const v0 = Vec2(0.55, 2.4);
    const floor = _floor;
    // Time to come back down to the floor.
    final tEnd =
        (v0.y + math.sqrt(v0.y * v0.y + 2 * _g * (start.y - floor))) / _g;
    final local = previewLoop(t, tEnd, hold: 0.4);
    final landed = local >= tEnd;
    final tt = math.min(local, tEnd);

    final position = Vec2(
      start.x + v0.x * tt,
      start.y + v0.y * tt - 0.5 * _g * tt * tt,
    );
    final flying = Vec2(v0.x, v0.y - _g * tt);
    final velocity = landed ? Vec2.zero : flying;
    final weight = m * _g;

    return PreviewWorld(
      position: position,
      velocity: velocity,
      acceleration: landed ? Vec2.zero : const Vec2(0, -_g),
      forces: [
        ForceVector('gravity', Vec2(0, -weight)),
        if (landed) ForceVector('normal', Vec2(0, weight)),
      ],
      energy: EnergyState(
        kinetic: 0.5 * m * velocity.dot(velocity),
        potential: weight * (position.y - floor),
        // The landing turns the ball's kinetic energy into heat and sound.
        thermal: landed ? 0.5 * m * flying.dot(flying) : 0,
      ),
      extras: const {},
    );
  }

  @override
  PreviewScenery scenery(double t) {
    const floor = _floor - previewObjectRadiusM;
    return const PreviewScenery(ground: [(Vec2(0, floor), Vec2(0.86, floor))]);
  }

  @override
  void paintSymbol(Canvas canvas, Paint pen, Paint fill) {
    canvas.drawPath(
      Path()
        ..moveTo(5, 31)
        ..quadraticBezierTo(18, -9, 33, 31),
      pen,
    );
    canvas.drawCircle(const Offset(25, 12), 4, fill);
    canvas.drawLine(const Offset(34, 6), const Offset(34, 21), pen);
    canvas.drawPath(
      Path()
        ..moveTo(31, 18)
        ..lineTo(34, 21)
        ..lineTo(37, 18),
      pen,
    );
  }

  @override
  TheoryCheck checkTheory({
    required bool slidingBody,
    required PhysicsState? latest,
    required Iterable<TelemetrySample> samples,
  }) => TheoryCheck(
    symbol: 'a',
    quantity: 'Acceleration while falling',
    model: 'a = g',
    unit: 'm/s²',
    spokenUnit: 'metres per second squared',
    measured: fallingAcceleration(samples),
    predicted: standardGravity,
    waitingFor: 'Drop the object to measure it.',
  );
}

const _lesson = Lesson(
  id: 'free-fall',
  number: '01',
  mode: ExperimentMode.freeFall,
  title: 'Free fall',
  summary: 'Follow a flight and measure gravity with a ball and a phone.',
  why:
      'Gravity acts on everything around you, and free fall is the one place '
      'you can see it on its own. Heavy and light objects fall at the same '
      'rate once air resistance is small, the idea Galileo tested 400 years '
      'ago. Here you measure g yourself.',
  idea: [
    'Once the object leaves your hand, the only force that matters is its '
        'weight. So its acceleration points straight down and has the same '
        'size for every mass: g, about 9.81 m/s².',
    'Horizontal and vertical motion are independent. Sideways nothing '
        'pushes, so the horizontal velocity stays the same. Vertically, the '
        'velocity changes by 9.81 m/s every second. Together they trace a '
        'parabola.',
    'At the top of a throw the vertical velocity is zero for an instant, but '
        'the acceleration is still g, downward. That is the moment that '
        'surprises most people.',
  ],
  arrows: [
    ArrowNote(
      VectorKind.velocity,
      'Velocity',
      'Runs along the curved path. Its horizontal part keeps the same length, '
          'while its vertical part shrinks on the way up and grows on the way '
          'down.',
    ),
    ArrowNote(
      VectorKind.acceleration,
      'Acceleration',
      'Straight down and the same length for the whole flight, even at the '
          'very top.',
    ),
    ArrowNote(
      VectorKind.netForce,
      'Net force',
      'Equal to the weight, mg, straight down. Nothing else acts on the '
          'object in flight.',
    ),
    ArrowNote(
      VectorKind.component,
      'Forces',
      'In the air, weight is the only force, so it sits on top of the net '
          "force. Once the object rests on the floor, the floor's normal force "
          'appears and cancels it.',
    ),
  ],
  forces: [
    ForceNote(
      'Weight',
      'W = mg',
      'Pulls straight down the whole time. Doubling the mass doubles the '
          'weight, but also doubles the mass to accelerate, so g stays the '
          'same.',
    ),
    ForceNote(
      'Normal force',
      'F_N = mg',
      'Only while the object rests in your hand or on the floor. It balances '
          'the weight, so the net force and acceleration are zero.',
    ),
    ForceNote(
      'Air resistance',
      'F_{drag}',
      'Small for a dense ball. A sheet of paper falls slowly because drag '
          'grows to match its small weight.',
    ),
  ],
  equations: [
    LessonEquation(
      'a_y = −g',
      'The vertical acceleration is constant and downward. The minus sign '
          'means down, with up counted as positive.',
      [
        SymbolNote('a_y', 'Vertical acceleration'),
        SymbolNote('g', 'Gravitational acceleration, 9.81 m/s²'),
      ],
    ),
    LessonEquation(
      'v_y = v_{0y} − gt',
      'The vertical velocity drops by the same amount every second.',
      [
        SymbolNote('v_{0y}', 'Vertical velocity at release'),
        SymbolNote('t', 'Time since release, in seconds'),
      ],
    ),
    LessonEquation(
      'y = y_0 + v_{0y}t − ½gt²',
      'Height over time is a parabola.',
      [SymbolNote('y_0', 'Height at release')],
    ),
    LessonEquation(
      'x = x_0 + v_{0x}t',
      'Horizontal position changes at a steady rate.',
      [SymbolNote('v_{0x}', 'Horizontal velocity, which never changes')],
    ),
  ],
  equipment: [
    'A small, dense ball, such as a tennis ball or a bouncy ball',
    'A ruler or tape measure to set the scale',
    'A plain wall behind the flight that contrasts with the ball',
    'A steady place for the phone, such as a stack of books',
  ],
  steps: [
    'Prop the phone up so the whole flight fits in the picture, and keep it '
        'level and still.',
    'Hold the ruler where the ball will fly, at the same distance from the '
        'camera, and drag both ends of the line onto it.',
    'Tap the ball to mark it, check that the box fits, and confirm.',
    'Enter the mass if you know it. It changes the forces, not the motion.',
    'Start the experiment, then drop or toss the ball across the picture.',
  ],
  expect: [
    'An acceleration close to 9.81 m/s², downward, while the ball is in the '
        'air. The theory check averages only the falling frames.',
    'Within 5 to 10 percent is a good run. Motion blur, a tilted phone and a '
        'ruler out of line with the ball all add error.',
    'In a toss, the horizontal speed barely changes from start to end.',
  ],
  mistakes: [
    Mistake(
      'Holding the ruler closer to the camera than the ball.',
      'Things look bigger closer to the lens. Hold the ruler in the plane '
          'the ball moves in, or every speed comes out off by the same factor.',
    ),
    Mistake(
      'Tilting the phone.',
      'Down in the picture is then not down in the world, and part of g '
          'shows up as sideways acceleration. Level the phone first.',
    ),
    Mistake(
      'Thinking heavier objects fall faster.',
      'Weight grows with mass, but so does the mass to accelerate. They '
          'cancel, so g is the same for both.',
    ),
    Mistake(
      'Expecting zero acceleration at the top.',
      'The velocity is zero there for an instant. The acceleration never '
          'stops being g.',
    ),
  ],
);
