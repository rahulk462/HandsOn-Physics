import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/tokens.dart';
import '../../../experiments/catalog.dart';
import '../../../models/experiment_mode.dart';
import '../../../models/physics_state.dart';
import '../../../models/vec2.dart';
import 'preview_physics.dart';

/// Presentation of the existing illustrative model, independent of live tracking.
class LaboratoryDiagram extends CustomPainter {
  LaboratoryDiagram(this.mode, this.state, {required this.forces});
  final ExperimentMode mode;
  final PhysicsState state;
  final bool forces;

  /// Pixels per unit for vectors on the widest layout. Arrows never draw
  /// smaller than this, so a phone shows them as long as a desktop does.
  static const minVectorScale = 460.0;

  /// The vector scale for a diagram drawn at [sceneScale] pixels per metre.
  ///
  /// Arrow lengths are a display convention, not a distance in the scene, so
  /// they can stay readable when the scene itself shrinks.
  static double vectorScale(double sceneScale) =>
      math.max(sceneScale, minVectorScale);

  @override
  void paint(Canvas canvas, Size size) {
    final experiment = experimentFor(mode);
    final collision = experiment.twoObjects;
    final scale = math.min(
      (size.width - 64) / (collision ? 1.3 : .86),
      (size.height - 100) / .65,
    );
    final origin = Offset(
      (size.width - (collision ? 1.3 : .86) * scale) / 2,
      size.height / 2 + .325 * scale,
    );
    Offset point(Vec2 v) => origin + Offset(v.x, -v.y) * scale;
    final pen = Paint()
      ..color = AppColors.inkMutedDark
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    final faint = Paint()
      ..color = AppColors.ruleDark
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    final scenery = PreviewPhysics.scenery(mode, state.t);
    for (final solid in scenery.solids) {
      final path = Path()..addPolygon(solid.map(point).toList(), true);
      canvas.drawPath(path, Paint()..color = AppColors.graphiteRaised);
      canvas.drawPath(path, pen);
    }
    for (final (a, b) in [...scenery.ground, ...scenery.ceiling]) {
      final start = point(a), end = point(b);
      canvas.drawLine(start, end, pen);
      for (double x = start.dx; x < end.dx; x += 10) {
        canvas.drawLine(
          Offset(x, start.dy + 3),
          Offset(x - 4, start.dy + 8),
          faint,
        );
      }
    }
    for (final points in scenery.lines) {
      if (points.length < 2) continue;
      canvas.drawPath(
        Path()..addPolygon(points.map(point).toList(), false),
        pen,
      );
    }
    final trajectory = Path();
    final endTime = experiment.trajectoryEnd;
    for (var i = 0; i <= 100; i++) {
      final p = point(PreviewPhysics.sample(mode, endTime * i / 100).position!);
      if (i == 0) {
        trajectory.moveTo(p.dx, p.dy);
      } else {
        trajectory.lineTo(p.dx, p.dy);
      }
    }
    canvas.drawPath(trajectory, faint..strokeWidth = 2);
    final strobe = experiment.lab == null;
    if (strobe) {
      _strobe(canvas, point, scale, ramp: mode == ExperimentMode.ramp);
    }
    if (mode == ExperimentMode.freeFall) {
      _label(canvas, 'g = 9.81 m/s²', point(const Vec2(.5, .28)), size);
      _arrow(
        canvas,
        point(const Vec2(.6, .24)),
        const Offset(0, 52),
        AppColors.acceleration,
      );
    }
    final p = point(state.position!);
    if (scenery.pivot case final Vec2 pivot) {
      final top = point(pivot);
      canvas.drawLine(top, p, pen);
      canvas.drawCircle(top, 4, Paint()..color = AppColors.vellum);
      canvas.drawLine(top, point(pivot + const Vec2(0, -.45)), faint);
      final angle = state.extras['theta_deg']! * math.pi / 180;
      canvas.drawArc(
        Rect.fromCircle(center: top, radius: 44),
        math.pi / 2,
        -angle,
        false,
        pen,
      );
      _label(
        canvas,
        'θ = ${state.extras['theta_deg']!.toStringAsFixed(1)}°',
        top + const Offset(48, 40),
        size,
      );
      _label(canvas, 'L = 0.45 m', top + const Offset(-105, 60), size);
    }
    if (mode == ExperimentMode.ramp) {
      final bottom = point(scenery.solids.first[1]);
      canvas.drawArc(
        Rect.fromCircle(center: bottom, radius: 32),
        math.pi,
        25 * math.pi / 180,
        false,
        pen,
      );
      _label(canvas, 'θ = 25°', bottom - const Offset(76, 36), size);
      _label(canvas, 'μ = 0.15', point(const Vec2(.08, .14)), size);
    }
    for (final box in scenery.boxes) {
      final rect = Rect.fromPoints(
        point(box.center - box.half),
        point(box.center + box.half),
      );
      canvas.drawRect(rect, Paint()..color = AppColors.graphiteRaised);
      canvas.drawRect(rect, pen);
      _label(canvas, '2m', rect.topLeft - const Offset(0, 26), size);
      if (!forces) {
        // Scenery supplies the second body's motion from the same model.
        const step = .001;
        final next = PreviewPhysics.scenery(
          mode,
          state.t + step,
        ).boxes.first.center;
        final velocity = (next - box.center) * (1 / step);
        // Suppress the discontinuous reset at the end of the model loop.
        if (velocity.length > .001 && velocity.length < 2) {
          _arrow(
            canvas,
            point(box.center),
            Offset(velocity.x, -velocity.y) * (.1 * vectorScale(scale)),
            AppColors.velocity,
          );
        }
      }
    }
    if (collision || mode == ExperimentMode.ramp) {
      canvas.save();
      canvas.translate(p.dx, p.dy);
      if (mode == ExperimentMode.ramp) canvas.rotate(25 * math.pi / 180);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset.zero,
            width: .05 * scale,
            height: .05 * scale,
          ),
          const Radius.circular(2),
        ),
        Paint()..color = AppColors.vellum,
      );
      canvas.restore();
      if (collision) _label(canvas, 'm', p - const Offset(5, 28), size);
    } else {
      canvas.drawCircle(p, .025 * scale, Paint()..color = AppColors.vellum);
      canvas.drawCircle(
        p,
        .01 * scale,
        Paint()..color = AppColors.graphiteDeep,
      );
    }
    _physicalVectors(canvas, p, vectorScale(scale));
    final rulerStart = Offset(32, size.height - 20);
    final rulerEnd = rulerStart + Offset(.1 * scale, 0);
    canvas.drawLine(rulerStart, rulerEnd, pen);
    for (final x in [rulerStart.dx, rulerEnd.dx]) {
      canvas.drawLine(
        Offset(x, rulerStart.dy - 4),
        Offset(x, rulerStart.dy + 4),
        pen,
      );
    }
    _label(canvas, '0.10 m', rulerEnd + const Offset(8, -8), size);
    if (strobe) {
      _label(
        canvas,
        'Ghosts are ${(strobeInterval * 1000).round()} ms apart',
        Offset(size.width, rulerStart.dy - 8),
        size,
      );
    }
  }

  /// Seconds between strobe flashes.
  static const strobeInterval = 0.06;

  /// The most exposures drawn behind the object.
  static const _strobeCount = 8;

  /// A multi-flash photograph: the object where it was at fixed instants,
  /// fading with age. Equal time between ghosts, so their spacing shows
  /// speed and its change shows acceleration.
  void _strobe(
    Canvas canvas,
    Offset Function(Vec2) point,
    double scale, {
    required bool ramp,
  }) {
    final latest = (state.t / strobeInterval).floor() * strobeInterval;
    Vec2? previous, previousVelocity;
    for (var k = 0; k < _strobeCount; k++) {
      final t = latest - k * strobeInterval;
      if (t < 0) break;
      final sample = PreviewPhysics.sample(mode, t);
      final world = sample.position!;
      // The model loops. Step back from the newer flash with its velocity;
      // landing far from there means this flash is from the previous run.
      if (previous != null && previousVelocity != null) {
        final expected = previous - previousVelocity * strobeInterval;
        if ((world - expected).length > .03) break;
      }
      previous = world;
      previousVelocity = sample.velocity!;
      final age = k / _strobeCount;
      final ghost = Paint()
        ..color = AppColors.vellum.withValues(alpha: .22 * (1 - age) + .04);
      final at = point(world);
      if (ramp || mode.twoObjects) {
        canvas.save();
        canvas.translate(at.dx, at.dy);
        if (ramp) canvas.rotate(25 * math.pi / 180);
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset.zero,
            width: .05 * scale,
            height: .05 * scale,
          ),
          ghost,
        );
        canvas.restore();
      } else {
        canvas.drawCircle(at, .025 * scale, ghost);
      }
    }
  }

  void _physicalVectors(Canvas canvas, Offset origin, double scale) {
    void draw(Vec2 value, double displayScale, Color color) {
      final displacement = Offset(value.x, -value.y) * displayScale;
      if (displacement.distance > 1) {
        _arrow(canvas, origin, displacement, color);
      }
    }

    if (forces) {
      final duringImpact =
          mode.twoObjects &&
          state.forces.any((force) => force.name == 'normal');
      for (final force in state.forces) {
        if (force.name == 'net') continue;
        // Like the live overlay, which can't show normal forces in 2D.
        if (force.isNormal) continue;
        // Use projections instead of counting weight a second time.
        if ((mode == ExperimentMode.ramp || mode == ExperimentMode.rotation) &&
            force.name == 'gravity') {
          continue;
        }
        // The illustrative contact model isolates the impact impulse.
        if (duringImpact && force.name == 'friction') continue;
        draw(force.vector, .08 * scale, AppColors.forceComponent);
      }
      draw(state.acceleration! * .1, .08 * scale, AppColors.forceNet);
    } else {
      draw(state.velocity!, .1 * scale, AppColors.velocity);
      draw(state.acceleration!, .013 * scale, AppColors.acceleration);
    }
  }

  void _arrow(Canvas canvas, Offset start, Offset delta, Color color) {
    final end = start + delta;
    final angle = math.atan2(delta.dy, delta.dx);
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(start, end, paint);
    for (final direction in [-1, 1]) {
      final a = angle + direction * .5;
      canvas.drawLine(end, end - Offset(math.cos(a), math.sin(a)) * 7, paint);
    }
  }

  void _label(Canvas canvas, String text, Offset at, Size size) {
    final label = TextPainter(
      text: TextSpan(
        text: text,
        style: AppType.caption.copyWith(color: AppColors.inkMutedDark),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: size.width - 16);
    label.paint(
      canvas,
      Offset(
        at.dx.clamp(8, size.width - label.width - 8),
        at.dy.clamp(4, size.height - label.height - 4),
      ),
    );
  }

  @override
  bool shouldRepaint(LaboratoryDiagram old) =>
      old.mode != mode || old.state != state || old.forces != forces;
}
