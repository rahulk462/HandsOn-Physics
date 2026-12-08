import 'package:flutter/material.dart';

import '../../../experiments/catalog.dart';
import '../../../models/experiment_mode.dart';

/// An experiment's line-drawn symbol, as on the home screen's orbit.
class InvestigationSymbol extends CustomPainter {
  InvestigationSymbol(this.mode, this.color);
  final ExperimentMode mode;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 40, size.height / 40);
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    experimentFor(mode).paintSymbol(canvas, pen, Paint()..color = color);
  }

  @override
  bool shouldRepaint(InvestigationSymbol old) =>
      old.mode != mode || old.color != color;
}
