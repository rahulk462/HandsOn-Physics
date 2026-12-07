import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hands_on_physics/features/lab/photo_measure.dart';
import 'package:hands_on_physics/state/lab_math.dart';

void main() {
  testWidgets('ruler and node taps land in photo pixels', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // A 1600 x 1200 photo shown 800 wide, so one screen pixel is two.
    final photo = (await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawRect(
        const Rect.fromLTWH(0, 0, 1600, 1200),
        Paint()..color = const Color(0xFF808080),
      );
      return recorder.endRecording().toImage(1600, 1200);
    }))!;

    var marks = const PhotoMarks();
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: StatefulBuilder(
                builder: (context, setState) => PhotoMeasure(
                  roles: const [MarkRole('node', 'Nodes', many: true)],
                  marks: marks,
                  initialPhoto: photo,
                  onChanged: (m) => setState(() => marks = m),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final origin = tester.getTopLeft(find.byKey(PhotoMeasure.photoKey));
    await tester.tapAt(origin + const Offset(50, 100));
    await tester.pump();
    await tester.tapAt(origin + const Offset(550, 100));
    await tester.pump();
    expect(marks.rulerA, const Offset(100, 200));
    expect(marks.rulerB, const Offset(1100, 200));

    await tester.enterText(find.byType(TextField), '50');
    await tester.pump();
    expect(marks.pxPerM, closeTo(2000, 1e-9));

    await tester.tap(find.text('Nodes'));
    await tester.pump();
    for (final x in const <double>[100, 300, 500]) {
      await tester.tapAt(origin + Offset(x, 300));
      await tester.pump();
    }
    expect(marks.of('node'), hasLength(3));
    // 800 photo pixels end to end over two loops is 0.4 m, so λ = 0.4 m.
    expect(
      wavelengthFromNodes(marks.of('node'), marks.pxPerM),
      closeTo(0.4, 1e-9),
    );

    // Drag the middle node.
    await tester.dragFrom(origin + const Offset(300, 300), const Offset(60, 0));
    await tester.pump();
    expect(marks.of('node')[1].dx, greaterThan(600));

    await tester.tap(find.text('Remove last'));
    await tester.pump();
    expect(marks.of('node'), hasLength(2));
  });
}
