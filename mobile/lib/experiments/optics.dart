import 'dart:ui';

import '../features/lab/optics_lab.dart';
import '../features/learn/lesson.dart';
import '../models/experiment_mode.dart';
import '../models/physics_state.dart';
import '../models/vec2.dart';
import '../state/lab_math.dart';
import '../state/telemetry_buffer.dart';
import '../state/theory_check.dart';
import 'experiment.dart';
import 'preview.dart';

/// A converging lens or concave mirror making a real image on a screen:
/// object distance, image distance and focal length. Measured on a photo
/// of the bench, or with a ruler.
class Optics extends Experiment {
  const Optics()
    : super(
        mode: ExperimentMode.optics,
        description: 'Find where a lens puts the image.',
        equation: '1/f = 1/d_o + 1/d_i',
        conditions: 'f = 12 cm · object slides from 36 to 17 cm',
        concepts: 'Refraction / thin lenses / mirrors',
        question: 'Where does the image form, and how big is it?',
        lesson: _lesson,
        stillTime: 2.4,
        trajectoryEnd: _slide,
        movingScenery: true,
        method: 'Photo measurement / SI units',
        nextStep: 'Next: focus an image and photograph the bench.',
        lab: OpticsLab.new,
        howItWorks: const [
          HowItWorks(
            'The distances',
            'On the photo you mark the ruler, the object, the lens or mirror '
                'and the sharp image on the screen. The app turns the gaps '
                'into centimetres with the ruler scale. Mark the middle of '
                'each, where it crosses the bench. You can also type '
                'distances measured with a metre stick.',
          ),
          HowItWorks(
            'The focal length',
            'From the two distances, 1/f = 1/d_o + 1/d_i gives the focal '
                'length. It should come out the same wherever you put the '
                'object, as long as the image is sharp.',
          ),
          HowItWorks(
            'Measured against predicted',
            'Enter the focal length printed on the lens, or found by '
                'focusing a faraway window. The app then predicts where the '
                'image should form for your object distance, and compares '
                'that with where you found it.',
          ),
        ],
      );

  static const _slide = 4.0;
  static const _f = 0.12;
  static const _lensX = 0.40;
  static const _axis = 0.30;
  static const _height = 0.06;
  static const _from = 0.36, _to = 0.17;

  static double _objectDistance(double t) {
    final s = previewLoop(t, _slide, hold: 1.2);
    return s >= _slide ? _to : _from + (_to - _from) * s / _slide;
  }

  @override
  PreviewWorld preview(double t, double m) {
    final s = previewLoop(t, _slide, hold: 1.2);
    final moving = s < _slide;
    final weight = m * previewGravity;
    final velocity = Vec2(moving ? (_from - _to) / _slide : 0, 0);
    final dO = _objectDistance(t);
    return PreviewWorld(
      position: Vec2(_lensX - dO, _axis + _height),
      velocity: velocity,
      acceleration: Vec2.zero,
      forces: [
        ForceVector('gravity', Vec2(0, -weight)),
        ForceVector('normal', Vec2(0, weight)),
      ],
      energy: EnergyState(
        kinetic: 0.5 * m * velocity.dot(velocity),
        potential: 0,
        thermal: 0,
      ),
      extras: {
        'object_distance_m': dO,
        'image_distance_m': imageDistance(_f, dO) ?? 0,
      },
    );
  }

  @override
  PreviewScenery scenery(double t) {
    final dO = _objectDistance(t);
    final dI = imageDistance(_f, dO)!;
    final tip = Vec2(_lensX - dO, _axis + _height);
    final image = Vec2(_lensX + dI, _axis - _height * dI / dO);
    final lensTop = const Vec2(_lensX, _axis + 0.14);
    final lensBottom = const Vec2(_lensX, _axis - 0.14);
    const near = Vec2(_lensX - _f, _axis);
    // Where the ray through the near focal point meets the lens.
    final throughF = Vec2(_lensX, _axis + _height * (1 - dO / (dO - _f)));
    return PreviewScenery(
      lines: [
        [const Vec2(0.02, _axis), const Vec2(0.85, _axis)],
        [lensBottom, lensTop],
        [
          lensTop + const Vec2(-0.012, -0.012),
          lensTop,
          lensTop + const Vec2(0.012, -0.012),
        ],
        [
          lensBottom + const Vec2(-0.012, 0.012),
          lensBottom,
          lensBottom + const Vec2(0.012, 0.012),
        ],
        for (final x in [_lensX - _f, _lensX + _f])
          [Vec2(x, _axis - 0.008), Vec2(x, _axis + 0.008)],
        // Object and image, as arrows from the axis.
        [Vec2(tip.x, _axis), tip],
        [Vec2(image.x, _axis), image],
        // Three principal rays from the tip of the object.
        [tip, Vec2(_lensX, tip.y), image],
        [tip, image],
        [tip, near, throughF, image],
      ],
    );
  }

  @override
  void paintSymbol(Canvas canvas, Paint pen, Paint fill) {
    canvas
      ..drawLine(const Offset(2, 22), const Offset(38, 22), pen)
      ..drawOval(const Rect.fromLTWH(17, 6, 6, 32), pen)
      ..drawLine(const Offset(6, 22), const Offset(6, 12), pen)
      ..drawLine(const Offset(6, 12), const Offset(34, 31), pen)
      ..drawLine(const Offset(34, 22), const Offset(34, 31), pen)
      ..drawCircle(const Offset(6, 12), 2, fill);
  }

  @override
  TheoryCheck checkTheory({
    required bool slidingBody,
    required PhysicsState? latest,
    required Iterable<TelemetrySample> samples,
  }) => opticsCheck();
}

/// The optics lab's theory check: where the image formed, next to where a
/// lens or mirror of focal length [focalCm] should put it. Centimetres.
TheoryCheck opticsCheck({double? objectCm, double? imageCm, double? focalCm}) =>
    TheoryCheck(
      symbol: 'd_i',
      quantity: 'Distance from the lens or mirror to the sharp image',
      model: 'd_i = 1 / (1/f − 1/d_o)',
      unit: 'cm',
      spokenUnit: 'centimetres',
      measured: imageCm,
      predicted: imageDistance(focalCm, objectCm),
      waitingFor: objectCm == null || imageCm == null
          ? 'Mark or type both distances.'
          : 'Enter the focal length to get a prediction.',
    );

const _lesson = Lesson(
  id: 'optics',
  number: '11',
  mode: ExperimentMode.optics,
  title: 'Lenses and mirrors',
  summary:
      'Focus a bright object onto a screen and check the thin lens equation '
      'with your own distances.',
  why:
      'Cameras, eyes, glasses, projectors and telescopes all work by '
      'bending light to a focus. One short equation tells you where the '
      'image forms and how big it is, and the same equation works for '
      'curved mirrors.',
  idea: [
    'Light slows down in glass. Where it enters or leaves at an angle it '
        'changes direction. This is refraction.',
    'A converging lens is thicker in the middle. Light arriving parallel to '
        'its axis is bent through one point, the focal point, a distance f '
        'from the lens.',
    'Light from each point of an object spreads out, and the lens brings it '
        'back together at one point. All those points together make a real '
        'image you can catch on a screen.',
    'Move the object closer to the focal point and the image moves further '
        'away and grows. Put the object inside f and no real image forms: you '
        'see a larger, upright virtual image through the lens instead.',
    'A concave mirror does the same by reflection, with its real image on '
        'the same side as the object.',
  ],
  arrows: [
    ArrowNote(
      VectorKind.velocity,
      'Velocity',
      'In the preview the object slides slowly toward the lens. Watch the '
          'image run the other way, faster and faster, as the object nears '
          'f.',
    ),
    ArrowNote(
      VectorKind.acceleration,
      'Acceleration',
      'Zero: the object slides at a steady speed. The image does not, which '
          'shows the equation is not a straight line.',
    ),
    ArrowNote(
      VectorKind.netForce,
      'Net force',
      'Zero for the sliding object. Light itself has no force arrows here; '
          'the lines are rays, the paths the light takes.',
    ),
    ArrowNote(
      VectorKind.component,
      'Forces',
      'The object\'s weight, balanced by the bench. Rays bend at the lens '
          'without any push from a force on the object.',
    ),
  ],
  forces: [
    ForceNote(
      'Refraction',
      'n_1 sin θ_1 = n_2 sin θ_2',
      'Snell\'s law. Light bends toward the normal going into glass and away '
          'from it coming out.',
    ),
    ForceNote(
      'Reflection',
      'θ_i = θ_r',
      'For a mirror. Each bit of a curved mirror reflects like a flat one, '
          'and the curve brings the rays to a focus.',
    ),
  ],
  equations: [
    LessonEquation(
      '1/f = 1/d_o + 1/d_i',
      'The thin lens equation. The same equation works for a curved mirror.',
      [
        SymbolNote('f', 'Focal length, positive for a converging lens'),
        SymbolNote('d_o', 'Distance from the object to the lens'),
        SymbolNote('d_i', 'Distance from the lens to the image'),
      ],
    ),
    LessonEquation(
      'M = h_i / h_o = −d_i / d_o',
      'Magnification. The minus sign says a real image is upside down.',
      [
        SymbolNote('h_i', 'Height of the image'),
        SymbolNote('h_o', 'Height of the object'),
      ],
    ),
    LessonEquation(
      'f = R / 2',
      'For a curved mirror, the focal length is half the radius of the '
          'curve.',
      [SymbolNote('R', 'Radius of curvature of the mirror')],
    ),
  ],
  equipment: [
    'A converging lens, such as a magnifying glass, or a concave mirror',
    'A bright object: a phone torch behind a cut-out shape, or a candle',
    'A white card for a screen',
    'A metre stick laid along the table',
  ],
  steps: [
    'Find the focal length first: focus a faraway window onto the card. '
        'The gap from lens to card is about f.',
    'Line up the object, lens and card along the metre stick.',
    'Put the object between f and 3f from the lens and slide the card until '
        'the image is sharp.',
    'Take a photo from the side, square to the metre stick, or read the '
        'distances off it.',
    'Mark the ruler, the object, the lens and the image, and enter f.',
  ],
  expect: [
    'With the object at 2f, the image is also at 2f, upside down and the '
        'same size.',
    'With the object between f and 2f, the image is beyond 2f and larger.',
    'Within 10 percent is good. Finding the sharpest image by eye is the '
        'biggest uncertainty.',
  ],
  mistakes: [
    Mistake(
      'Measuring to the edge of the lens.',
      'Measure to the middle of the lens, along the axis.',
    ),
    Mistake(
      'Putting the object inside the focal length.',
      'Then no image forms on the card. Move the object further back.',
    ),
    Mistake(
      'Stopping at the first image you see.',
      'Slide the card back and forth and stop where the edges are sharpest.',
    ),
    Mistake(
      'Thinking half the lens makes half an image.',
      'Cover half the lens and the whole image is still there, only dimmer. '
          'Every part of the lens forms the whole image.',
    ),
  ],
);
