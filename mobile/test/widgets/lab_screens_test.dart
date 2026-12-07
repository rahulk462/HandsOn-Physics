import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hands_on_physics/app.dart';
import 'package:hands_on_physics/core/routing/router.dart';
import 'package:hands_on_physics/experiments/catalog.dart';
import 'package:hands_on_physics/features/lab/lab_screen.dart';
import 'package:hands_on_physics/features/lab/sound_lab.dart';
import 'package:hands_on_physics/models/experiment_mode.dart';
import 'package:hands_on_physics/services/audio/audio_input_stub.dart';

void main() {
  Future<void> pumpAt(WidgetTester tester, String at) async {
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        child: HandsOnPhysicsApp(router: buildAppRouter(initialLocation: at)),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  test('sound, waves and optics start in their own lab', () {
    for (final mode in [
      ExperimentMode.waves,
      ExperimentMode.sound,
      ExperimentMode.optics,
    ]) {
      expect(experimentFor(mode).lab, isNotNull);
      expect(Routes.start(mode), '/lab/${mode.wireName}');
    }
    expect(Routes.start(ExperimentMode.pendulum), Routes.calibrate);
  });

  testWidgets('sound lab hears the test tones and their beats', (tester) async {
    final audio = TestToneInput();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: SoundLab(audio: audio)),
        ),
      ),
    );
    expect(find.text('Start listening'), findsOneWidget);
    await tester.tap(find.text('Start listening'));
    await tester.pump();
    expect(find.text('Stop listening'), findsOneWidget);

    await tester.ensureVisible(find.text('Beats'));
    await tester.tap(find.text('Beats'));
    // Four seconds of sound, so the beat window fills.
    for (var i = 0; i < 50; i++) {
      audio.emit();
    }
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();

    String readout(String label) => tester
        .widget<Semantics>(
          find
              .byWidgetPredicate(
                (w) =>
                    w is Semantics &&
                    (w.properties.label ?? '').startsWith('$label,'),
              )
              .first,
        )
        .properties
        .label!;
    expect(readout('Lower tone'), contains('440.0 Hz'));
    expect(readout('Higher tone'), contains('444.0 Hz'));
    expect(readout('Beats heard'), contains('4.0'));
    expect(find.textContaining('Within'), findsOneWidget);

    await tester.ensureVisible(find.text('Play the tone'));
    await tester.tap(find.text('Play the tone'));
    await tester.pump();
    expect(audio.playingTones, isTrue);
    expect(find.text('Stop the tone'), findsOneWidget);

    await tester.ensureVisible(find.text('Stop listening'));
    await tester.tap(find.text('Stop listening'));
    await tester.pump();
    expect(audio.isRunning, isFalse);
    await unmount(tester);
  });

  testWidgets('optics lab checks typed distances against f', (tester) async {
    await pumpAt(tester, '/lab/optics');
    expect(find.byType(LabScreen), findsOneWidget);
    expect(find.text('Lenses and mirrors'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Object to lens, d_o'),
      '30',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Lens to image, d_i'),
      '15.5',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Known focal length, f'),
      '10',
    );
    await tester.pump();
    expect(find.textContaining('Within 3%'), findsOneWidget);

    await tester.tap(find.text('Concave mirror'));
    await tester.pump();
    expect(find.text('Object to mirror, d_o'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('waves lab predicts the speed from the string', (tester) async {
    await pumpAt(tester, '/lab/waves');
    await tester.enterText(
      find.widgetWithText(TextField, 'Wavelength used'),
      '40',
    );
    await tester.enterText(find.widgetWithText(TextField, 'Frequency'), '50');
    await tester.enterText(
      find.widgetWithText(TextField, 'Hanging mass'),
      '100',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Mass per metre of string'),
      '2.5',
    );
    await tester.pump();
    expect(find.textContaining('Within 1%'), findsOneWidget);

    await tester.ensureVisible(find.text('Tap once per shake'));
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('Tap once per shake'), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(find.textContaining('Tap once per shake ('), findsOneWidget);
    await unmount(tester);
  });
}
