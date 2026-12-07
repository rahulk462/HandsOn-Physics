import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hands_on_physics/app.dart';
import 'package:hands_on_physics/core/routing/router.dart';
import 'package:hands_on_physics/features/home/home_screen.dart';
import 'package:hands_on_physics/features/home/open_experiment.dart';
import 'package:hands_on_physics/models/experiment_mode.dart';
import 'package:hands_on_physics/state/experiment_settings.dart';

void main() {
  test('links name the experiment in the fragment', () {
    final link = experimentLink(
      ExperimentMode.freeFall,
      base: Uri.parse('https://example.org/HandsOn-Physics/#/learn/basics'),
    );
    expect(
      link.toString(),
      'https://example.org/HandsOn-Physics/#/experiments/free-fall',
    );
  });

  for (final mode in ExperimentMode.values) {
    testWidgets('a link to ${mode.wireName} opens home with it chosen', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1366, 768);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final router = buildAppRouter(
        initialLocation:
            '${Routes.experiments}/${mode.wireName.replaceAll('_', '-')}',
      );
      await tester.pumpWidget(
        ProviderScope(child: HandsOnPhysicsApp(router: router)),
      );
      await tester.pump();
      await tester.pump();
      expect(find.byType(HomeScreen), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(HomeScreen)),
      );
      expect(container.read(experimentSettingsProvider).mode, mode);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
