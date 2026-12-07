import 'package:flutter/material.dart';

import '../../../core/theme/tokens.dart';
import '../../../models/experiment_mode.dart';
import '../../../experiments/catalog.dart';

class InvestigationIndex extends StatelessWidget {
  const InvestigationIndex({
    super.key,
    required this.selected,
    required this.onSelect,
  });
  final ExperimentMode selected;
  final ValueChanged<ExperimentMode> onSelect;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final item in experiments)
        _InvestigationRow(
          item: item,
          selected: selected == item.mode,
          onTap: () => onSelect(item.mode),
        ),
    ],
  );
}

class _InvestigationRow extends StatefulWidget {
  const _InvestigationRow({
    required this.item,
    required this.selected,
    required this.onTap,
  });
  final Experiment item;
  final bool selected;
  final VoidCallback onTap;
  @override
  State<_InvestigationRow> createState() => _InvestigationRowState();
}

class _InvestigationRowState extends State<_InvestigationRow> {
  bool hovered = false;
  bool focused = false;
  @override
  Widget build(BuildContext context) {
    final active = widget.selected;
    final ink = active ? AppColors.instrumentAccentDark : AppColors.vellum;
    return Semantics(
      selected: active,
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey('select-${widget.item.mode.name}'),
          onTap: widget.onTap,
          onHover: (value) => setState(() => hovered = value),
          onFocusChange: (value) => setState(() => focused = value),
          focusColor: AppColors.ruleDark,
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : AppMotion.quick,
            decoration: BoxDecoration(
              color: focused
                  ? AppColors.ruleDark
                  : active || hovered
                  ? AppColors.graphiteRaised
                  : Colors.transparent,
              border: Border(
                left: BorderSide(
                  color: focused
                      ? AppColors.vellum
                      : active
                      ? ink
                      : Colors.transparent,
                  width: 3,
                ),
                bottom: const BorderSide(color: AppColors.ruleDark),
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
            child: Row(
              children: [
                Text(
                  widget.item.number,
                  style: AppType.readoutSmall.copyWith(
                    color: AppColors.inkMutedDark,
                  ),
                ),
                const SizedBox(width: 16),
                CustomPaint(
                  size: const Size(40, 40),
                  painter: InvestigationSymbol(widget.item.mode, ink),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.item.mode.label,
                        style: AppType.title.copyWith(fontSize: 19, color: ink),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.item.description,
                        style: AppType.caption.copyWith(
                          color: AppColors.inkMutedDark,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  active
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 16,
                  color: active ? ink : AppColors.inkMutedDark,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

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
