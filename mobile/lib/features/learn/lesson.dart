import '../../experiments/catalog.dart';
import '../../models/experiment_mode.dart';

/// Which arrow on the overlay a note explains. Each has its own colour.
enum VectorKind { velocity, acceleration, netForce, component }

/// How to read one arrow in this experiment.
class ArrowNote {
  const ArrowNote(this.kind, this.name, this.text);
  final VectorKind kind;
  final String name, text;
}

/// One force acting in the experiment and what it does.
class ForceNote {
  const ForceNote(this.name, this.formula, this.text);
  final String name;

  /// Written for [Formula], so `_x` is a subscript.
  final String formula;
  final String text;
}

/// A symbol in an equation and what it stands for.
class SymbolNote {
  const SymbolNote(this.symbol, this.meaning);
  final String symbol, meaning;
}

class LessonEquation {
  const LessonEquation(this.formula, this.meaning, [this.symbols = const []]);

  /// Written for [Formula], so `_x` is a subscript.
  final String formula;
  final String meaning;
  final List<SymbolNote> symbols;
}

class Mistake {
  const Mistake(this.mistake, this.fix);
  final String mistake, fix;
}

/// A page of theory for one experiment, or for the ideas they all share.
///
/// Pure content, separate from the camera, so a student can read it before
/// setting anything up.
class Lesson {
  const Lesson({
    required this.id,
    required this.number,
    required this.title,
    required this.summary,
    this.mode,
    required this.why,
    required this.idea,
    required this.arrows,
    required this.forces,
    required this.equations,
    this.equipment = const [],
    this.steps = const [],
    required this.expect,
    required this.mistakes,
  });

  /// Used in the route, `/learn/<id>`.
  final String id;
  final String number, title, summary;

  /// The experiment this lesson leads into. Null for the basics.
  final ExperimentMode? mode;
  final String why;
  final List<String> idea;
  final List<ArrowNote> arrows;
  final List<ForceNote> forces;
  final List<LessonEquation> equations;
  final List<String> equipment, steps, expect;
  final List<Mistake> mistakes;

  static const basicsId = 'basics';

  static Lesson byId(String id) =>
      all.firstWhere((l) => l.id == id, orElse: () => all.first);

  static Lesson forMode(ExperimentMode mode) => all.firstWhere(
    (l) => l.mode == mode,
    orElse: () => experimentFor(mode).lesson,
  );

  /// The lesson after this one, or null after the last.
  Lesson? get next {
    final i = all.indexOf(this);
    return i + 1 < all.length ? all[i + 1] : null;
  }

  /// Every piece of copy, so tests can check it against the style rules.
  Iterable<String> get copy sync* {
    yield* [title, summary, why, ...idea, ...equipment, ...steps, ...expect];
    for (final a in arrows) {
      yield* [a.name, a.text];
    }
    for (final f in forces) {
      yield* [f.name, f.formula, f.text];
    }
    for (final e in equations) {
      yield* [e.formula, e.meaning];
      for (final s in e.symbols) {
        yield* [s.symbol, s.meaning];
      }
    }
    for (final m in mistakes) {
      yield* [m.mistake, m.fix];
    }
  }

  /// The basics, then each experiment's lesson in catalog order.
  static final all = [_basics, for (final e in experiments) e.lesson];
}

const _basics = Lesson(
  id: Lesson.basicsId,
  number: '00',
  title: 'Vectors and forces',
  summary: 'The language every experiment in this lab is written in.',
  why:
      'A number like 3 m/s says how fast, but not which way. Motion always '
      'has a direction, so physics describes it with vectors: arrows with a '
      'size and a direction. Once you can read the arrows, every experiment '
      'here tells the same story. Forces cause acceleration, and acceleration '
      'changes velocity.',
  idea: [
    'A vector has a magnitude, its length, and a direction. Two vectors add '
        'tip to tail. Any vector can be split into components along two '
        'directions at right angles, which is how slopes and swings become '
        'simple.',
    'Velocity is how fast position changes, and in which direction. '
        'Acceleration is how fast velocity changes. An object moving at a '
        'steady speed still accelerates if its direction is turning.',
    "Newton's second law ties them together: the net force on an object "
        'equals its mass times its acceleration. Net force and acceleration '
        'always point the same way. Velocity does not have to.',
    "Newton's third law says forces come in pairs. When the table pushes up "
        'on a ball, the ball pushes down on the table just as hard.',
  ],
  arrows: [
    ArrowNote(
      VectorKind.velocity,
      'Velocity',
      'Points the way the object is moving right now. Its length is the '
          'speed. It always runs along the path.',
    ),
    ArrowNote(
      VectorKind.acceleration,
      'Acceleration',
      'Points the way velocity is changing. Along the velocity, the object '
          'speeds up. Against it, the object slows down. Sideways, the path '
          'curves.',
    ),
    ArrowNote(
      VectorKind.netForce,
      'Net force',
      'The sum of every force on the object. It points the same way as the '
          'acceleration, and its size is mass times acceleration.',
    ),
    ArrowNote(
      VectorKind.component,
      'Forces and components',
      'The individual forces, or their parts along useful directions: weight '
          'split along and into a slope, the push of a surface, friction, and '
          'string tension.',
    ),
  ],
  forces: [
    ForceNote(
      'Weight',
      'W = mg',
      'Gravity pulls every object toward the centre of the Earth, in '
          'proportion to its mass. Near the ground g is about 9.81 m/s², so a '
          '0.1 kg ball weighs about 0.98 N.',
    ),
    ForceNote(
      'Normal force',
      'F_N',
      'A surface pushes back on anything pressing into it, at right angles '
          'to the surface. Normal means perpendicular. It grows only as large '
          'as it must to stop the object sinking in, so on a level table it '
          'matches the weight, and on a slope it is smaller.',
    ),
    ForceNote(
      'Friction',
      'f = μF_N',
      'Surfaces resist sliding over each other. Friction acts along the '
          'surface, against the sliding. Its size is the friction coefficient '
          'μ times the normal force, so pressing harder means more friction.',
    ),
    ForceNote(
      'Tension',
      'F_T',
      'A string can only pull, and only along its own length. It supplies '
          'whatever force keeps the object on the end of the string.',
    ),
    ForceNote(
      'Air resistance',
      'F_{drag}',
      'Drag grows with speed and points against the motion. For a small, '
          'dense ball over a short distance it is tiny, which is why the '
          'models here leave it out.',
    ),
  ],
  equations: [
    LessonEquation(
      'F_{net} = ma',
      "Newton's second law. The net force decides the acceleration.",
      [
        SymbolNote('F_{net}', 'Net force, the sum of all forces, in newtons'),
        SymbolNote('m', 'Mass, in kilograms'),
        SymbolNote('a', 'Acceleration, in metres per second squared'),
      ],
    ),
    LessonEquation(
      'v = Δx / Δt',
      'Velocity is the change in position over a short time. The app works '
          'it out from where the object is in each frame.',
      [
        SymbolNote('Δx', 'Change in position, in metres'),
        SymbolNote('Δt', 'Time between frames, in seconds'),
      ],
    ),
    LessonEquation(
      'a = Δv / Δt',
      'Acceleration is the change in velocity over a short time.',
      [SymbolNote('Δv', 'Change in velocity, in metres per second')],
    ),
    LessonEquation(
      'W_∥ = mg sin θ',
      'On a slope of angle θ, the part of the weight pulling along the slope. '
          'The part pressing into the slope is mg cos θ.',
      [SymbolNote('θ', 'Angle of the slope from level')],
    ),
  ],
  expect: [
    'Free fall: weight is the only force, so the acceleration is g, straight '
        'down.',
    'Ramp: weight, the normal force and friction. Only the parts along the '
        'slope are left over.',
    'Pendulum: weight and tension. Together they pull the bob back to the '
        'middle and keep it on its arc.',
    'Collision: a short, strong contact force between the two objects, equal '
        'and opposite on each.',
  ],
  mistakes: [
    Mistake(
      'Thinking a moving object needs a force to keep moving.',
      'Forces change motion, they do not sustain it. With no net force an '
          'object keeps its velocity. Things slow down on Earth because '
          'friction and drag are forces.',
    ),
    Mistake(
      'Drawing velocity and acceleration the same way.',
      "They often differ. At the top of a throw, the ball's velocity is "
          'sideways or zero, but its acceleration still points straight down.',
    ),
    Mistake(
      'Treating the normal force as always equal to the weight.',
      'It only matches the weight on a level surface with nothing else '
          'pushing. On a slope it is mg cos θ.',
    ),
    Mistake(
      'Counting the weight twice on a slope.',
      'Use either the weight or its two components, never both. The app '
          'draws the components on the ramp for this reason.',
    ),
  ],
);
