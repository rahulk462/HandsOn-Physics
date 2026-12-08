import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hands_on_physics/features/about/about_screen.dart';
import 'package:hands_on_physics/features/about/demo_clip.dart';

void main() {
  testWidgets('About shows the demo clip near the top', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AboutScreen()));
    expect(find.text('See it in action'), findsOneWidget);
    expect(find.byType(DemoClip), findsOneWidget);
    expect(demoClipPath, 'demo/free-fall-demo.mp4');
  });
}
