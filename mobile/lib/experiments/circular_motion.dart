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

/// An object riding a turntable, filmed from above: centripetal
/// acceleration and the force that supplies it.
class CircularMotion extends Experiment {
  const CircularMotion()
    : super(
        mode: ExperimentMode.circularMotion,
        description: 'Find the pull toward the centre.',
        equation: 'a = v²/r',
        conditions: 'r = 0.20 m · 45 rpm · seen from above',
        concepts: 'Centripetal acceleration / period / friction',
        question: 'What keeps an object going round?',
        lesson: _lesson,
        stillTime: 0.3,
        trajectoryEnd: 4 / 3,
        howItWorks: const [
          HowItWorks(
            'Filming from above',
            'Gravity and the push of the turntable point straight into the '
                'picture, so they cancel and are not drawn. That leaves one '
                'force in the picture: friction, holding the object on its '
                'circle. Lay the ruler on the turntable itself, because the '
                'scale must be set at the height of the object.',
          ),
          HowItWorks(
            'Finding the centre and the radius',
            'The backend fits a circle to the last two and a half seconds of '
                'the path, so it needs about a quarter turn before r, ω and '
                'the predicted acceleration appear. The radius r is the '
                'distance from that centre to the object.',
          ),
          HowItWorks(
            'Speed, angular speed and period',
            'The speed comes from how fast the angle around the centre '
                'changes, the angular speed ω, times the radius: v = ωr. The '
                'time for one turn is T = 2π / ω.',
          ),
          HowItWorks(
            'Measured acceleration',
            'The acceleration arrow is worked out the usual way, from how '
                'the velocity changes over the last few frames, without using '
                'the centre. If the app is right, it points at the centre and '
                'its size is v²/r. The app turns it forward by the small angle '
                'the object moves during those frames, so it lines up with '
                'where the object is now.',
          ),
          HowItWorks(
            'The friction arrow',
            'The friction arrow is the force the model says is needed, '
                'mv²/r toward the centre. The net force arrow is the measured '
                'ma. When the two match, friction is the only sideways force.',
          ),
          HowItWorks(
            'How the prediction is made',
            'The check averages the size of the measured acceleration while '
                'the object is moving, and compares it with the average of '
                'v²/r over the same frames.',
          ),
        ],
      );

  static const _center = Vec2(0.43, 0.33);
  static const _radius = 0.2;
  static const _tableRadius = 0.27;
  static const _omega = 1.5 * math.pi; // 45 rpm: one turn every 1.33 s
  static const _start = math.pi / 4;

  /// A coin 0.20 m from the centre of a turntable at 45 rpm, from above.
  @override
  PreviewWorld preview(double t, double m) {
    final angle = _start + _omega * t;
    final outward = Vec2(math.cos(angle), math.sin(angle));
    final tangent = outward.perpendicular; // counterclockwise
    const speed = _omega * _radius;
    const centripetal = _omega * _omega * _radius;
    return PreviewWorld(
      position: _center + outward * _radius,
      velocity: tangent * speed,
      acceleration: -outward * centripetal,
      forces: [ForceVector('friction', -outward * (m * centripetal))],
      energy: EnergyState(kinetic: 0.5 * m * speed * speed),
      extras: const {
        'radius_m': _radius,
        'omega_rad_s': _omega,
        'period_s': 2 * math.pi / _omega,
        'centripetal_model_mps2': centripetal,
        'centripetal_measured_mps2': centripetal,
      },
    );
  }

  /// The turntable's top and its spindle, as seen from above.
  @override
  PreviewScenery scenery(double t) {
    List<Vec2> circle(double r, int sides) => [
      for (var i = 0; i < sides; i++)
        _center +
            Vec2(
                  math.cos(2 * math.pi * i / sides),
                  math.sin(2 * math.pi * i / sides),
                ) *
                r,
    ];
    return PreviewScenery(solids: [circle(_tableRadius, 64), circle(.012, 16)]);
  }

  @override
  void paintSymbol(Canvas canvas, Paint pen, Paint fill) {
    canvas.drawCircle(const Offset(20, 20), 14, pen);
    canvas.drawCircle(const Offset(20, 20), 1.8, fill);
    canvas.drawCircle(const Offset(30, 10), 4, fill);
    // The pull toward the centre.
    canvas.drawLine(const Offset(27, 13), const Offset(22.5, 17.5), pen);
    canvas.drawLine(const Offset(22.5, 17.5), const Offset(22.5, 13.5), pen);
    canvas.drawLine(const Offset(22.5, 17.5), const Offset(26.5, 17.5), pen);
  }

  @override
  TheoryCheck checkTheory({
    required bool slidingBody,
    required PhysicsState? latest,
    required Iterable<TelemetrySample> samples,
  }) {
    final radius = latest?.extras['radius_m'];
    final (:measured, :predicted) = turntableAccelerations(samples, radius);
    return TheoryCheck(
      symbol: 'a',
      quantity: 'Acceleration toward the centre',
      model: 'a = v²/r',
      unit: 'm/s²',
      spokenUnit: 'metres per second squared',
      measured: measured,
      predicted: predicted,
      waitingFor: 'Spin it at a steady speed for at least half a turn.',
    );
  }
}

/// The mean size of the measured acceleration while the object moves, and
/// the mean v²/r over the same samples. Both null until there are enough.
({double? measured, double? predicted}) turntableAccelerations(
  Iterable<TelemetrySample> samples,
  double? radius,
) {
  if (radius == null || radius <= 0) return (measured: null, predicted: null);
  var count = 0;
  var accelerations = 0.0;
  var speedsSquared = 0.0;
  for (final s in samples) {
    final v = s.velocity, a = s.acceleration;
    if (v == null || a == null || v.length < 0.05) continue;
    count++;
    accelerations += a.length;
    speedsSquared += v.dot(v);
  }
  if (count < 5) return (measured: null, predicted: null);
  return (
    measured: accelerations / count,
    predicted: speedsSquared / count / radius,
  );
}

const _lesson = Lesson(
  id: 'circular-motion',
  number: '07',
  mode: ExperimentMode.circularMotion,
  title: 'Circular motion',
  summary: 'Measure the pull toward the centre that keeps an object turning.',
  why:
      'Every curve a car takes, every orbit and every spin cycle is circular '
      'motion. The surprise is that an object moving round at a steady speed '
      'is still accelerating, because its direction keeps changing. Something '
      'has to pull it toward the centre all the time, or it flies off in a '
      'straight line.',
  idea: [
    'Velocity is a vector, so changing direction is a change in velocity, '
        'even at a steady speed. On a circle the direction changes all the '
        'time, so the object is always accelerating.',
    'That acceleration points at the centre of the circle. Its size is '
        'a = v²/r: twice the speed needs four times the acceleration, and a '
        'tighter circle needs more.',
    'By Newton\'s second law, something must supply a net force toward the '
        'centre, F = mv²/r. This centripetal force is not a new kind of '
        'force. On a turntable it is static friction between the object and '
        'the surface.',
    'If friction cannot supply enough, the object slides outward. It is not '
        'pushed out. It just keeps going straight while the turntable turns '
        'under it.',
    'Speed, angular speed and period are linked: v = ωr and T = 2π / ω. '
        'Everything on the turntable has the same ω, but the outer parts '
        'move faster.',
  ],
  arrows: [
    ArrowNote(
      VectorKind.velocity,
      'Velocity',
      'Along the circle, at a right angle to the radius. Its size stays the '
          'same, but its direction keeps turning.',
    ),
    ArrowNote(
      VectorKind.acceleration,
      'Acceleration',
      'Straight at the centre, across the velocity. It changes the '
          'direction of the velocity but not its size.',
    ),
    ArrowNote(
      VectorKind.netForce,
      'Net force',
      'Also at the centre, m times the measured acceleration.',
    ),
    ArrowNote(
      VectorKind.component,
      'Friction',
      'The force the turntable\'s grip must supply, mv²/r toward the centre. '
          'It should lie on top of the net force arrow.',
    ),
  ],
  forces: [
    ForceNote(
      'Static friction',
      'f_s = mv²/r',
      'The grip between the object and the turntable. It points at the '
          'centre and is the whole centripetal force here.',
    ),
    ForceNote(
      'Weight',
      'W = mg',
      'Straight down, into the picture when you film from above. The '
          'turntable holds it up, so the two cancel and are not drawn.',
    ),
    ForceNote(
      'Maximum grip',
      'f_s ≤ μ_s mg',
      'Friction can only grow so far. Spin faster or move the object out, '
          'and once mv²/r needs more than this, the object slides off.',
    ),
  ],
  equations: [
    LessonEquation(
      'a_c = v²/r',
      'The centripetal acceleration, toward the centre.',
      [
        SymbolNote('v', 'Speed along the circle'),
        SymbolNote('r', 'Radius, from the centre to the object'),
      ],
    ),
    LessonEquation(
      'F_{net} = mv²/r',
      'Newton\'s second law for motion on a circle.',
    ),
    LessonEquation('v = 2πr / T', 'One lap is a distance 2πr in a time T.', [
      SymbolNote('T', 'Period, the time for one full turn'),
    ]),
    LessonEquation(
      'v = ωr',
      'Speed from angular speed. Everything on a turntable shares one ω.',
      [SymbolNote('ω', 'Angular speed, in radians per second')],
    ),
  ],
  equipment: [
    'A record player, lazy Susan or other turntable',
    'A coin, eraser or bright bottle cap that will ride on it',
    'A ruler to lay on the turntable for the scale',
    'Something to hold the phone flat above it, such as a stack of books',
  ],
  steps: [
    'Hold the phone flat, looking straight down at the turntable, with the '
        'whole circle in the picture.',
    'Lay the ruler on the turntable to set the scale, then take it off.',
    'Put the object near the edge, mark it and confirm the box.',
    'Start the experiment, then spin the turntable at a steady speed. A '
        'record player is ideal. Spin a lazy Susan with gentle, even pushes.',
    'Let it go round at least twice. Then try the object at a smaller radius.',
  ],
  expect: [
    'At 33 rpm, an object 0.12 m from the centre moves at about 0.41 m/s, '
        'and its acceleration is about 1.4 m/s².',
    'The values appear after about a quarter turn, once the app has found '
        'the centre.',
    'If the turntable slows down, the acceleration also gets a small part '
        'along the circle, so the measured size comes out a little high.',
  ],
  mistakes: [
    Mistake(
      'Thinking a steady speed means no acceleration.',
      'Acceleration is any change in velocity, including its direction. On a '
          'circle the object is always accelerating toward the centre.',
    ),
    Mistake(
      'Adding a centrifugal force pushing outward.',
      'No outward force acts on the object. It feels pushed out only because '
          'it tends to keep going straight, which is inertia.',
    ),
    Mistake(
      'Drawing mv²/r as an extra force.',
      'It is the net force, the sum of the real forces. Here only friction '
          'acts sideways, so friction is mv²/r.',
    ),
    Mistake(
      'Filming at a slant.',
      'From an angle the circle looks like an oval, and the radius changes '
          'around the turn. Hold the phone flat above the centre.',
    ),
  ],
);
