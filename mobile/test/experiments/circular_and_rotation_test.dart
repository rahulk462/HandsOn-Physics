import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:hands_on_physics/experiments/catalog.dart';
import 'package:hands_on_physics/experiments/circular_motion.dart';
import 'package:hands_on_physics/experiments/rotation.dart';
import 'package:hands_on_physics/models/experiment_mode.dart';
import 'package:hands_on_physics/models/physics_state.dart';
import 'package:hands_on_physics/models/rolling_shape.dart';
import 'package:hands_on_physics/models/session_config.dart';
import 'package:hands_on_physics/models/vec2.dart';
import 'package:hands_on_physics/state/telemetry_buffer.dart';

PhysicsState _extras(Map<String, double> extras) =>
    PhysicsState(frameId: 0, t: 0, tracked: true, extras: extras);

void main() {
  group('circular motion', () {
    /// Two turns at [omega] on radius [r], at 30 Hz, with measured
    /// accelerations a fraction [aScale] of the true ones.
    List<TelemetrySample> turning(
      double omega,
      double r, {
      double aScale = 1,
    }) => [
      for (var i = 0; i < 120; i++)
        TelemetrySample(
          t: i / 30,
          position:
              Vec2(math.cos(omega * i / 30), math.sin(omega * i / 30)) * r,
          velocity:
              Vec2(-math.sin(omega * i / 30), math.cos(omega * i / 30)) *
              (omega * r),
          acceleration:
              Vec2(-math.cos(omega * i / 30), -math.sin(omega * i / 30)) *
              (omega * omega * r * aScale),
        ),
    ];

    test('compares the measured acceleration with v²/r', () {
      final check = experimentFor(ExperimentMode.circularMotion).checkTheory(
        slidingBody: false,
        latest: _extras({'radius_m': 0.15}),
        samples: turning(3.5, 0.15, aScale: 0.97),
      );
      expect(check.predicted, closeTo(3.5 * 3.5 * 0.15, 1e-9));
      expect(check.measured, closeTo(0.97 * 3.5 * 3.5 * 0.15, 1e-9));
      expect(check.percentOff, closeTo(3, 1e-6));
    });

    test('waits for the centre before predicting', () {
      final check = const CircularMotion().checkTheory(
        slidingBody: false,
        latest: _extras({}),
        samples: turning(3.5, 0.15),
      );
      expect(check.ready, isFalse);
    });

    test('preview friction is the centripetal force', () {
      final world = const CircularMotion().preview(0.7, 0.1);
      final friction = world.forces.single;
      expect(friction.name, 'friction');
      expect(
        friction.vector.length,
        closeTo(0.1 * world.velocity.dot(world.velocity) / 0.2, 1e-9),
      );
      // At a right angle to the velocity.
      expect(friction.vector.dot(world.velocity), closeTo(0, 1e-9));
    });
  });

  group('rolling race', () {
    List<TelemetrySample> rolling(double a) => [
      for (var i = 0; i < 20; i++)
        TelemetrySample(
          t: i / 30,
          position: Vec2(0.5 * a * math.pow(i / 30, 2), 0),
          velocity: Vec2(a * i / 30, 0),
          acceleration: Vec2(a, 0),
        ),
    ];

    test('predicts from the shape the backend echoes', () {
      final g = 9.81 * math.sin(15 * math.pi / 180);
      final hoop = const Rotation().checkTheory(
        slidingBody: false,
        latest: _extras({'angle_deg': -15, 'inertia_factor': 1}),
        samples: rolling(g / 2),
      );
      expect(hoop.model, 'a = g sin θ / (1 + 1)');
      expect(hoop.predicted, closeTo(g / 2, 1e-9));
      expect(hoop.percentOff, closeTo(0, 1e-6));

      final ball = const Rotation().checkTheory(
        slidingBody: false,
        latest: _extras({'angle_deg': 15, 'inertia_factor': 0.4}),
        samples: rolling(g / 2),
      );
      expect(ball.predicted, closeTo(g * 5 / 7, 1e-9));
    });

    test('shapes order the race: ball, disk, hollow ball, hoop', () {
      final order = [...RollingShape.values]
        ..sort((a, b) => b.accelerationFactor.compareTo(a.accelerationFactor));
      expect(order, [
        RollingShape.sphere,
        RollingShape.cylinder,
        RollingShape.shell,
        RollingShape.hoop,
      ]);
      expect(RollingShape.fromWire('nope'), RollingShape.cylinder);
      expect(Rotation.shapeFor(0.67), RollingShape.shell);
    });

    test('preview keeps total energy while it rolls', () {
      double total(double t) => const Rotation().preview(t, 0.1).energy.total;
      expect(total(0.3), closeTo(total(0.0), 1e-9));
      expect(const Rotation().preview(0.3, 0.1).energy.rotational, isNotNull);
    });

    test('sends its shape only in the rolling race', () {
      const rolling = SessionConfig(
        mode: ExperimentMode.rotation,
        massKg: 0.1,
        frameSize: FrameSize(320, 240),
        rollingShape: RollingShape.hoop,
      );
      const ramp = SessionConfig(
        mode: ExperimentMode.ramp,
        massKg: 0.1,
        frameSize: FrameSize(320, 240),
      );
      expect(rolling.toJson()['rolling_shape'], 'hoop');
      expect(ramp.toJson().containsKey('rolling_shape'), isFalse);
      expect(
        EnergyState.tryParse({'kinetic': 1, 'rotational': 0.5})?.rotational,
        0.5,
      );
    });
  });
}
