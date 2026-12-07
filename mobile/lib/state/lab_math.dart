import 'dart:math' as math;
import 'dart:ui';

/// Marks a student places on a still photo: the two ends of a ruler of
/// known length, and named points such as the nodes of a string or the
/// positions of a lens and its image. All in photo pixels.
class PhotoMarks {
  const PhotoMarks({
    this.rulerA,
    this.rulerB,
    this.rulerM,
    this.points = const {},
  });

  final Offset? rulerA, rulerB;

  /// The ruler's real length between its marks, metres.
  final double? rulerM;
  final Map<String, List<Offset>> points;

  /// Photo pixels per metre, once the ruler is marked and its length set.
  double? get pxPerM {
    final a = rulerA, b = rulerB, m = rulerM;
    if (a == null || b == null || m == null || m <= 0) return null;
    final px = (a - b).distance;
    return px < 1 ? null : px / m;
  }

  List<Offset> of(String role) => points[role] ?? const [];

  /// The single mark for [role], or null.
  Offset? one(String role) => of(role).isEmpty ? null : of(role).last;

  /// Real distance between two marks, metres, once the scale is set.
  double? metres(Offset? a, Offset? b) {
    final scale = pxPerM;
    if (a == null || b == null || scale == null) return null;
    return (a - b).distance / scale;
  }

  PhotoMarks withRuler({Offset? a, Offset? b, double? metres}) => PhotoMarks(
    rulerA: a ?? rulerA,
    rulerB: b ?? rulerB,
    rulerM: metres ?? rulerM,
    points: points,
  );

  /// Adds [p] for [role]; a role with one mark has it replaced.
  PhotoMarks withPoint(String role, Offset p, {required bool many}) =>
      PhotoMarks(
        rulerA: rulerA,
        rulerB: rulerB,
        rulerM: rulerM,
        points: {
          ...points,
          role: [if (many) ...of(role), p],
        },
      );

  PhotoMarks withPoints(String role, List<Offset> list) => PhotoMarks(
    rulerA: rulerA,
    rulerB: rulerB,
    rulerM: rulerM,
    points: {...points, role: list},
  );

  /// Keeps the ruler length but drops every mark, for a new photo.
  PhotoMarks cleared() => PhotoMarks(rulerM: rulerM);
}

/// Wavelength of a standing wave from its nodes, metres: twice the mean
/// gap between neighbouring nodes. Null with fewer than two nodes.
///
/// The span is the gap between the two furthest apart nodes, so they can
/// be marked in any order and the string need not be level in the photo.
double? wavelengthFromNodes(List<Offset> nodes, double? pxPerM) {
  if (nodes.length < 2 || pxPerM == null) return null;
  var far = 0.0;
  for (final p in nodes) {
    for (final q in nodes) {
      far = math.max(far, (p - q).distance);
    }
  }
  if (far < 1) return null;
  return 2 * far / (nodes.length - 1) / pxPerM;
}

/// Speed of a wave on a string under [tensionN] newtons with [muKgPerM]
/// kilograms per metre, m/s.
double stringWaveSpeed(double tensionN, double muKgPerM) =>
    math.sqrt(tensionN / muKgPerM);

/// Focal length from object and image distances, metres, by the thin
/// lens (and mirror) equation 1/f = 1/d_o + 1/d_i.
double? focalLength(double? objectM, double? imageM) {
  if (objectM == null || imageM == null || objectM <= 0 || imageM == 0) {
    return null;
  }
  return 1 / (1 / objectM + 1 / imageM);
}

/// Where the image forms for an object [objectM] from a lens or mirror of
/// focal length [focalM], metres. Negative for a virtual image. Null when
/// the object is at the focal point, where no image forms.
double? imageDistance(double? focalM, double? objectM) {
  if (focalM == null || objectM == null || objectM <= 0) return null;
  final inverse = 1 / focalM - 1 / objectM;
  if (inverse.abs() < 1e-9) return null;
  return 1 / inverse;
}
