import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hands_on_physics/features/experiment/experiment_screen.dart';
import 'package:hands_on_physics/models/experiment_mode.dart';
import 'package:hands_on_physics/state/experiment_settings.dart';
import 'package:hands_on_physics/state/session_controller.dart';

class _IdleSession extends SessionController {
  var stopped = 0;
  @override
  SessionState build() => const SessionState(phase: SessionPhase.paused);
  @override
  Future<void> start() async {}
  @override
  Future<void> stop({int? onlyIfEpoch}) async => stopped++;
}

void main() {
  test('switches that need a new setup', () {
    bool needs(ExperimentMode from, ExperimentMode to) =>
        needsNewSetup(from: from, to: to);
    expect(needs(ExperimentMode.ramp, ExperimentMode.pendulum), isFalse);
    expect(needs(ExperimentMode.ramp, ExperimentMode.energy), isFalse);
    expect(needs(ExperimentMode.collision, ExperimentMode.momentum), isFalse);
    expect(needs(ExperimentMode.ramp, ExperimentMode.momentum), isTrue);
    expect(needs(ExperimentMode.momentum, ExperimentMode.ramp), isTrue);
    expect(needs(ExperimentMode.ramp, ExperimentMode.waves), isTrue);
    expect(needs(ExperimentMode.ramp, ExperimentMode.sound), isTrue);
    expect(needs(ExperimentMode.ramp, ExperimentMode.optics), isTrue);
  });

  testWidgets('on a phone, every experiment in the picker can be reached', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(375, 667);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final session = _IdleSession();
    final router = GoRouter(
      initialLocation: '/experiment',
      routes: [
        GoRoute(
          path: '/experiment',
          builder: (_, _) => const ExperimentScreen(),
        ),
        GoRoute(
          path: '/lab/:mode',
          builder: (_, state) => Text('lab ${state.pathParameters['mode']}'),
        ),
        GoRoute(path: '/calibrate', builder: (_, _) => const Text('setup')),
      ],
    );
    final container = ProviderContainer(
      overrides: [sessionProvider.overrideWith(() => session)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.bySemanticsLabel(RegExp('Change experiment')));
    await tester.pumpAndSettle();
    final last = find.widgetWithText(ListTile, 'Lenses and mirrors');
    await tester.scrollUntilVisible(
      last,
      100,
      scrollable: find
          .descendant(
            of: find.byType(BottomSheet),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(last);
    await tester.pumpAndSettle();

    expect(session.stopped, greaterThan(0));
    expect(
      container.read(experimentSettingsProvider).mode,
      ExperimentMode.optics,
    );
    expect(find.text('lab optics'), findsOneWidget);
  });
}
