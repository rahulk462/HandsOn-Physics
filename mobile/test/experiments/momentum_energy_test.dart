import 'package:flutter_test/flutter_test.dart';
import 'package:hands_on_physics/experiments/catalog.dart';
import 'package:hands_on_physics/features/experiment/widgets/telemetry_panel.dart';
import 'package:hands_on_physics/models/experiment_mode.dart';
import 'package:hands_on_physics/models/physics_state.dart';
import 'package:hands_on_physics/models/vec2.dart';

void main() {
  test('only collision and momentum follow two objects', () {
    expect(ExperimentMode.values.where((m) => m.twoObjects), [
      ExperimentMode.collision,
      ExperimentMode.momentum,
    ]);
  });

  test('momentum compares total momentum before and after', () {
    final check = theoryCheck(
      mode: ExperimentMode.momentum,
      slidingBody: false,
      latest: const PhysicsState(
        frameId: 0,
        t: 0,
        tracked: true,
        extras: {'momentum_before': 0.18, 'momentum_after': 0.171},
      ),
      samples: const [],
    );
    expect(check.predicted, 0.18);
    expect(check.percentOff, closeTo(5, 1e-9));
  });

  test('collisions are named by their restitution', () {
    expect(collisionKind(null), isNull);
    expect(collisionKind(0.03), startsWith('Perfectly inelastic'));
    expect(collisionKind(0.6), startsWith('Inelastic'));
    expect(collisionKind(0.95), startsWith('Nearly elastic'));
  });

  test('energy compares the speed with the no-loss speed', () {
    final check = theoryCheck(
      mode: ExperimentMode.energy,
      slidingBody: false,
      latest: const PhysicsState(
        frameId: 0,
        t: 0,
        tracked: true,
        velocity: Vec2(1.2, -0.4),
        extras: {'speed_no_loss': 1.5},
      ),
      samples: const [],
    );
    expect(check.measured, closeTo(1.2649, 1e-3));
    expect(check.predicted, 1.5);
  });

  test('energy waits for a run before comparing', () {
    final check = theoryCheck(
      mode: ExperimentMode.energy,
      slidingBody: false,
      latest: const PhysicsState(
        frameId: 0,
        t: 0,
        tracked: true,
        velocity: Vec2(0.5, 0),
      ),
      samples: const [],
    );
    expect(check.ready, isFalse);
  });

  test('energy preview bars always add up to the starting energy', () {
    final energy = experimentFor(ExperimentMode.energy);
    for (var t = 0.0; t < 2; t += 0.05) {
      final w = energy.preview(t, 0.2);
      expect(
        w.energy.total,
        closeTo(w.extras['energy_start']!, 1e-3),
        reason: 'at $t s',
      );
    }
  });

  test('momentum preview keeps total momentum through the impact', () {
    final momentum = experimentFor(ExperimentMode.momentum);
    final before = momentum.preview(0.3, 0.1).extras['momentum_total_x']!;
    final after = momentum.preview(0.6, 0.1).extras['momentum_total_x']!;
    // Rolling friction drains a little between the two moments.
    expect(after, closeTo(before, 0.03));
  });
}
