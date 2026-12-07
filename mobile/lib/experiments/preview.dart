import '../models/physics_state.dart';
import '../models/vec2.dart';

/// Standard gravity for previews, the same value the backend uses.
const double previewGravity = 9.81;

/// Radius of a preview's tracked object (block, ball, bob or cart), metres.
const double previewObjectRadiusM = 0.025;

/// Time within one loop of a preview that runs for [duration] and then
/// holds its final pose for [hold] seconds.
double previewLoop(double t, double duration, {required double hold}) =>
    t % (duration + hold);

/// One simulated moment of an experiment, in world metres (y up).
class PreviewWorld {
  const PreviewWorld({
    required this.position,
    required this.velocity,
    required this.acceleration,
    required this.forces,
    required this.energy,
    required this.extras,
  });

  final Vec2 position;
  final Vec2 velocity;
  final Vec2 acceleration;
  final List<ForceVector> forces;
  final EnergyState energy;
  final Map<String, double> extras;
}

/// Static apparatus for a preview, in world metres (y up).
class PreviewScenery {
  const PreviewScenery({
    this.ground = const [],
    this.ceiling = const [],
    this.solids = const [],
    this.pivot,
    this.boxes = const [],
    this.lines = const [],
  });

  /// Floors and tracks, with solid material below the line.
  final List<(Vec2, Vec2)> ground;

  /// Mounts, with solid material above the line.
  final List<(Vec2, Vec2)> ceiling;

  /// Filled shapes such as the ramp's wedge.
  final List<List<Vec2>> solids;

  /// Pendulum pivot; the string runs from here to the tracked bob.
  final Vec2? pivot;

  /// Other bodies, such as the parked cart in a collision.
  final List<({Vec2 center, Vec2 half})> boxes;

  /// Open polylines, such as a vibrating string, a wavefront or a ray.
  final List<List<Vec2>> lines;
}
