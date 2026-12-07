import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/tokens.dart';

/// A titled part of a lab screen, ruled off from the one above.
class LabSection extends StatelessWidget {
  const LabSection({
    super.key,
    required this.title,
    this.hint,
    required this.child,
  });

  final String title;

  /// One or two sentences on what to do here.
  final String? hint;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(top: AppSpace.xl),
    padding: const EdgeInsets.only(top: AppSpace.lg),
    decoration: const BoxDecoration(
      border: Border(top: BorderSide(color: AppColors.ruleDark)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: AppType.title.copyWith(color: AppColors.vellum),
          ),
        ),
        if (hint case final hint?) ...[
          const SizedBox(height: AppSpace.xs),
          Text(
            hint,
            style: AppType.body.copyWith(color: AppColors.inkMutedDark),
          ),
        ],
        const SizedBox(height: AppSpace.md),
        child,
      ],
    ),
  );
}

/// A labelled box for one number, such as a length in centimetres. Reports
/// null while the text is not a number.
class NumberField extends StatefulWidget {
  const NumberField({
    super.key,
    required this.label,
    required this.unit,
    required this.onChanged,
    this.initial,
    this.helper,
  });

  final String label, unit;
  final String? helper;
  final double? initial;
  final ValueChanged<double?> onChanged;

  @override
  State<NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<NumberField> {
  late final _controller = TextEditingController(
    text: widget.initial == null ? '' : _format(widget.initial!),
  );

  static String _format(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _controller,
    keyboardType: const TextInputType.numberWithOptions(
      decimal: true,
      signed: true,
    ),
    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[-0-9.,]'))],
    decoration: InputDecoration(
      labelText: widget.label,
      suffixText: widget.unit,
      helperText: widget.helper,
      helperMaxLines: 3,
    ),
    onChanged: (text) =>
        widget.onChanged(double.tryParse(text.replaceAll(',', '.'))),
  );
}

/// Sets the value of a [NumberField] from outside, such as a distance
/// measured on a photo.
class SyncedNumberField extends StatefulWidget {
  const SyncedNumberField({
    super.key,
    required this.label,
    required this.unit,
    required this.value,
    required this.onChanged,
    this.helper,
    this.decimals = 1,
  });

  final String label, unit;
  final String? helper;
  final double? value;
  final int decimals;
  final ValueChanged<double?> onChanged;

  @override
  State<SyncedNumberField> createState() => _SyncedNumberFieldState();
}

class _SyncedNumberFieldState extends State<SyncedNumberField> {
  late final _controller = TextEditingController(text: _text(widget.value));

  String _text(double? v) =>
      v == null ? '' : v.toStringAsFixed(widget.decimals);

  @override
  void didUpdateWidget(SyncedNumberField old) {
    super.didUpdateWidget(old);
    final parsed = double.tryParse(_controller.text.replaceAll(',', '.'));
    if (widget.value != parsed && widget.value != old.value) {
      _controller.text = _text(widget.value);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _controller,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
    decoration: InputDecoration(
      labelText: widget.label,
      suffixText: widget.unit,
      helperText: widget.helper,
      helperMaxLines: 3,
    ),
    onChanged: (text) =>
        widget.onChanged(double.tryParse(text.replaceAll(',', '.'))),
  );
}

/// One measured value, large, with its name and unit.
class LabReadout extends StatelessWidget {
  const LabReadout({
    super.key,
    required this.label,
    required this.value,
    required this.unit,
    this.decimals = 2,
    this.large = false,
  });

  final String label, unit;
  final double? value;
  final int decimals;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final v = value;
    final text = v == null || !v.isFinite
        ? 'n/a'
        : v.toStringAsFixed(decimals).replaceFirst('-', '−');
    return Semantics(
      label: '$label, $text $unit',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: AppType.caption.copyWith(color: AppColors.inkMutedDark),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                text,
                style: (large ? AppType.readout : AppType.readoutSmall)
                    .copyWith(color: AppColors.vellum),
              ),
              const SizedBox(width: AppSpace.xs),
              Text(
                unit,
                style: AppType.caption.copyWith(color: AppColors.inkMutedDark),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Readouts side by side, wrapping on a narrow phone.
class ReadoutRow extends StatelessWidget {
  const ReadoutRow(this.children, {super.key});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) =>
      Wrap(spacing: AppSpace.xl, runSpacing: AppSpace.md, children: children);
}

/// Fields side by side on a wide screen and stacked on a phone.
class FieldRow extends StatelessWidget {
  const FieldRow(this.children, {super.key});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => box.maxWidth < 480
        ? Column(
            children: [
              for (final (i, c) in children.indexed) ...[
                if (i > 0) const SizedBox(height: AppSpace.sm),
                c,
              ],
            ],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, c) in children.indexed) ...[
                if (i > 0) const SizedBox(width: AppSpace.md),
                Expanded(child: c),
              ],
            ],
          ),
  );
}
