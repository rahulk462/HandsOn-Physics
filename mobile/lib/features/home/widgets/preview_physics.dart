import '../../../experiments/catalog.dart';
import '../../../experiments/preview.dart';
import '../../../models/experiment_mode.dart';
import '../../../models/physics_state.dart';
import '../../../models/session_config.dart';
import '../../../models/vec2.dart';

export '../../../experiments/preview.dart' show PreviewScenery;

/// Simulated, physically consistent states for every experiment mode, for
/// the home screen's previews. The experiment itself always measures with
/// the backend.
///
/// [sample] is a pure function of time, so the same `t` always gives the
/// same state. Each experiment loops forever.
///
/// World coordinates are SI with y up and the origin at the bottom-left of
/// the frame. The world is 0.65 m tall regardless of frame size, so the
/// motion always fits on screen.
abstract final class PreviewPhysics {
  static const double g = previewGravity;
  static const double worldHeightM = 0.65;

  /// The frame the previews are drawn in.
  static const FrameSize frameSize = FrameSize(320, 240);

  /// Radius of the tracked object (block, ball, bob or cart), in metres.
  static const double objectRadiusM = previewObjectRadiusM;

  /// Frame pixels per metre for a frame of [frameSize].
  static double pxPerM(FrameSize frameSize) => frameSize.height / worldHeightM;

  /// World metres (y up) to frame pixels (y down).
  static Vec2 worldToFrame(Vec2 world, FrameSize frameSize) {
    final scale = pxPerM(frameSize);
    return Vec2(world.x * scale, frameSize.height - world.y * scale);
  }

  /// The apparatus for [mode] at time [t], so a preview can draw the ramp,
  /// floor, pendulum mount or second cart behind the overlay.
  static PreviewScenery scenery(ExperimentMode mode, double t) =>
      experimentFor(mode).scenery(t);

  static PhysicsState sample(
    ExperimentMode mode,
    double t, {
    FrameSize frameSize = PreviewPhysics.frameSize,
    double massKg = 0.1,
    int frameId = 0,
  }) {
    final m = massKg;
    final world = experimentFor(mode).preview(t, m);

    final pixel = worldToFrame(world.position, frameSize);
    final half = objectRadiusM * pxPerM(frameSize);

    return PhysicsState(
      frameId: frameId,
      t: t,
      tracked: true,
      pixel: pixel,
      bbox: PixelRect(pixel.x - half, pixel.y - half, half * 2, half * 2),
      position: world.position,
      velocity: world.velocity,
      acceleration: world.acceleration,
      forces: [...world.forces, ForceVector('net', world.acceleration * m)],
      energy: world.energy,
      extras: world.extras,
    );
  }
}
