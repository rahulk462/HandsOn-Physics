import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/logging/debug_log.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/tokens.dart';
import '../../services/camera/frame_source.dart';
import '../../services/camera/photo_picker.dart';
import '../../state/lab_math.dart';
import '../../state/session_controller.dart';
import 'lab_widgets.dart';

/// Something a student marks on the photo, such as a node or a lens.
class MarkRole {
  const MarkRole(this.id, this.label, {this.many = false, this.short});

  final String id;

  /// What the chip says, such as "Nodes".
  final String label;

  /// Next to each mark on the photo; [label] when null.
  final String? short;

  /// Whether it takes any number of marks, or just one.
  final bool many;
}

/// A still photo to measure on: the student sets the scale with a ruler in
/// the picture, then taps the points the experiment needs. Marks can be
/// dragged to fine tune them.
class PhotoMeasure extends ConsumerStatefulWidget {
  const PhotoMeasure({
    super.key,
    required this.roles,
    required this.marks,
    required this.onChanged,
    this.initialPhoto,
  });

  final List<MarkRole> roles;
  final PhotoMarks marks;
  final ValueChanged<PhotoMarks> onChanged;

  /// A photo to start with, for tests.
  final ui.Image? initialPhoto;

  /// The photo itself, for tests that tap on it.
  static const photoKey = ValueKey('photo-measure');

  @override
  ConsumerState<PhotoMeasure> createState() => _PhotoMeasureState();
}

class _PhotoMeasureState extends ConsumerState<PhotoMeasure> {
  static const _rulerTool = '_ruler';
  static const _photoWidth = 1280;

  late ui.Image? _photo = widget.initialPhoto;
  bool _camera = false;
  String? _error;
  late String _tool = _rulerTool;

  /// The mark being dragged: a role and index, or the ruler end 0 or 1.
  (String, int)? _dragging;

  FrameSource get _source => ref.read(frameSourceProvider);

  @override
  void dispose() {
    if (_camera) unawaited(_source.stop());
    super.dispose();
  }

  Future<void> _openCamera() async {
    setState(() {
      _camera = true;
      _error = null;
    });
    try {
      await _source.start();
      if (mounted) setState(() {});
    } on CameraUnavailableException catch (error) {
      if (mounted) {
        setState(() {
          _camera = false;
          _error = error.message;
        });
      }
    }
  }

  Future<void> _capture() async {
    final frame = await _source.capture(width: _photoWidth);
    if (!mounted) return;
    if (frame == null) {
      setState(() => _error = 'The camera has no picture yet. Try again.');
      return;
    }
    await _source.stop();
    await _show(frame.jpeg);
    if (mounted) setState(() => _camera = false);
  }

  Future<void> _open() async {
    final bytes = await pickPhoto();
    if (bytes == null || !mounted) return;
    await _show(bytes);
  }

  Future<void> _show(Uint8List bytes) async {
    try {
      final codec = await ui.instantiateImageCodec(bytes);
      final image = (await codec.getNextFrame()).image;
      if (!mounted) return;
      log.i('Photo to measure: ${image.width} x ${image.height}');
      setState(() {
        _photo = image;
        _error = null;
        _tool = _rulerTool;
      });
      widget.onChanged(widget.marks.cleared());
    } catch (error, stack) {
      log.w('Photo could not be read', error, stack);
      if (mounted) {
        setState(
          () => _error = 'That file is not a photo the browser can read.',
        );
      }
    }
  }

  MarkRole? get _role {
    for (final r in widget.roles) {
      if (r.id == _tool) return r;
    }
    return null;
  }

  void _tap(Offset p) {
    final marks = widget.marks;
    if (_tool == _rulerTool) {
      // The first two taps set both ends; later taps move the nearer one.
      if (marks.rulerA == null) {
        widget.onChanged(marks.withRuler(a: p));
      } else if (marks.rulerB == null) {
        widget.onChanged(marks.withRuler(b: p));
      } else {
        final nearA =
            (marks.rulerA! - p).distance < (marks.rulerB! - p).distance;
        widget.onChanged(nearA ? marks.withRuler(a: p) : marks.withRuler(b: p));
      }
      return;
    }
    final role = _role;
    if (role != null) {
      widget.onChanged(marks.withPoint(role.id, p, many: role.many));
    }
  }

  (String, int)? _nearest(Offset p, double reach) {
    (String, int)? best;
    var bestD = reach;
    void consider(String id, int i, Offset? q) {
      if (q == null) return;
      final d = (q - p).distance;
      if (d < bestD) (best, bestD) = ((id, i), d);
    }

    consider(_rulerTool, 0, widget.marks.rulerA);
    consider(_rulerTool, 1, widget.marks.rulerB);
    for (final r in widget.roles) {
      for (final (i, q) in widget.marks.of(r.id).indexed) {
        consider(r.id, i, q);
      }
    }
    return best;
  }

  void _drag(Offset p) {
    final target = _dragging;
    if (target == null) return;
    final (id, i) = target;
    final marks = widget.marks;
    if (id == _rulerTool) {
      widget.onChanged(i == 0 ? marks.withRuler(a: p) : marks.withRuler(b: p));
    } else {
      final list = [...marks.of(id)];
      list[i] = p;
      widget.onChanged(marks.withPoints(id, list));
    }
  }

  void _undo() {
    final marks = widget.marks;
    if (_tool == _rulerTool) {
      widget.onChanged(PhotoMarks(rulerM: marks.rulerM, points: marks.points));
      return;
    }
    final list = marks.of(_tool);
    if (list.isEmpty) return;
    widget.onChanged(marks.withPoints(_tool, list.sublist(0, list.length - 1)));
  }

  @override
  Widget build(BuildContext context) {
    final photo = _photo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_camera)
          _cameraView()
        else if (photo == null)
          _empty()
        else
          _photoView(photo),
        if (_error case final error?)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.sm),
            child: Text(
              error,
              style: AppType.body.copyWith(
                color: AppColors.instrumentAccentDark,
              ),
            ),
          ),
        const SizedBox(height: AppSpace.sm),
        Wrap(
          spacing: AppSpace.sm,
          runSpacing: AppSpace.xs,
          children: [
            if (!_camera)
              OutlinedButton.icon(
                onPressed: _openCamera,
                icon: const Icon(AppIcons.camera, size: 18),
                label: Text(photo == null ? 'Use the camera' : 'Retake'),
              ),
            if (!_camera && canPickPhotos)
              OutlinedButton.icon(
                onPressed: _open,
                icon: const Icon(AppIcons.image, size: 18),
                label: const Text('Open a photo'),
              ),
          ],
        ),
        if (photo != null && !_camera) ..._tools(),
      ],
    );
  }

  Widget _empty() => AspectRatio(
    aspectRatio: 4 / 3,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.graphiteDeep,
        border: Border.all(color: AppColors.ruleDark),
        borderRadius: AppRadii.controlAll,
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.xl),
          child: Text(
            'Take a photo from the side, square to the setup, with a ruler '
            'in the picture at the same distance from the camera.',
            textAlign: TextAlign.center,
            style: AppType.body.copyWith(color: AppColors.inkMutedDark),
          ),
        ),
      ),
    ),
  );

  Widget _cameraView() {
    final size = _source.frameSize;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: size == null ? 4 / 3 : size.width / size.height,
          child: ClipRRect(
            borderRadius: AppRadii.controlAll,
            child: _source.isRunning
                ? _source.buildPreview(context)
                : const ColoredBox(
                    color: AppColors.graphiteDeep,
                    child: Center(child: CircularProgressIndicator()),
                  ),
          ),
        ),
        const SizedBox(height: AppSpace.sm),
        Row(
          children: [
            FilledButton.icon(
              onPressed: _source.isRunning ? _capture : null,
              icon: const Icon(AppIcons.camera, size: 18),
              label: const Text('Take photo'),
            ),
            const SizedBox(width: AppSpace.sm),
            TextButton(
              onPressed: () async {
                await _source.stop();
                if (mounted) setState(() => _camera = false);
              },
              child: const Text('Cancel'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _photoView(ui.Image photo) => AspectRatio(
    aspectRatio: photo.width / photo.height,
    child: LayoutBuilder(
      builder: (context, box) {
        final scale = box.maxWidth / photo.width;
        Offset toPhoto(Offset local) => local / scale;
        return GestureDetector(
          key: PhotoMeasure.photoKey,
          onTapUp: (d) => _tap(toPhoto(d.localPosition)),
          onPanStart: (d) =>
              _dragging = _nearest(toPhoto(d.localPosition), 28 / scale),
          onPanUpdate: (d) => _drag(toPhoto(d.localPosition)),
          onPanEnd: (_) => _dragging = null,
          child: ClipRRect(
            borderRadius: AppRadii.controlAll,
            child: CustomPaint(
              size: Size.infinite,
              painter: _MarksPainter(
                photo: photo,
                marks: widget.marks,
                roles: widget.roles,
                scale: scale,
              ),
            ),
          ),
        );
      },
    ),
  );

  List<Widget> _tools() {
    final marks = widget.marks;
    final hint = _tool == _rulerTool
        ? 'Tap both ends of the ruler, then type its length below.'
        : _role!.many
        ? 'Tap each ${_role!.label.toLowerCase()} mark. Drag a mark to move it.'
        : 'Tap where the ${_role!.label.toLowerCase()} is. Drag to move it.';
    return [
      const SizedBox(height: AppSpace.md),
      Wrap(
        spacing: AppSpace.sm,
        runSpacing: AppSpace.xs,
        children: [
          ChoiceChip(
            avatar: const Icon(AppIcons.ruler, size: 16),
            label: const Text('Ruler'),
            selected: _tool == _rulerTool,
            onSelected: (_) => setState(() => _tool = _rulerTool),
          ),
          for (final r in widget.roles)
            ChoiceChip(
              label: Text(
                r.many && marks.of(r.id).isNotEmpty
                    ? '${r.label} (${marks.of(r.id).length})'
                    : r.label,
              ),
              selected: _tool == r.id,
              onSelected: (_) => setState(() => _tool = r.id),
            ),
          TextButton.icon(
            onPressed: _undo,
            icon: const Icon(AppIcons.arrowClockwise, size: 16),
            label: Text(_tool == _rulerTool ? 'Clear ruler' : 'Remove last'),
          ),
        ],
      ),
      const SizedBox(height: AppSpace.xs),
      Text(
        hint,
        style: AppType.caption.copyWith(color: AppColors.inkMutedDark),
      ),
      const SizedBox(height: AppSpace.sm),
      Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(
          width: 280,
          child: NumberField(
            label: 'Ruler length between the marks',
            unit: 'cm',
            initial: marks.rulerM == null ? null : marks.rulerM! * 100,
            onChanged: (cm) => widget.onChanged(
              PhotoMarks(
                rulerA: marks.rulerA,
                rulerB: marks.rulerB,
                rulerM: cm == null ? null : cm / 100,
                points: marks.points,
              ),
            ),
          ),
        ),
      ),
    ];
  }
}

class _MarksPainter extends CustomPainter {
  _MarksPainter({
    required this.photo,
    required this.marks,
    required this.roles,
    required this.scale,
  });

  final ui.Image photo;
  final PhotoMarks marks;
  final List<MarkRole> roles;
  final double scale;

  // Physics colours are kept for arrows, so marks use the instrument ones.
  static const _ruler = AppColors.instrumentAccentDark;
  static const _mark = AppColors.vellum;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawImageRect(
      photo,
      Rect.fromLTWH(0, 0, photo.width.toDouble(), photo.height.toDouble()),
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.medium,
    );
    Offset s(Offset p) => p * scale;

    final a = marks.rulerA, b = marks.rulerB;
    final rulerPen = Paint()
      ..color = _ruler
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    if (a != null && b != null) canvas.drawLine(s(a), s(b), rulerPen);
    for (final p in [a, b]) {
      if (p != null) _cross(canvas, s(p), rulerPen);
    }
    if (a != null && b != null && marks.rulerM != null) {
      _label(
        canvas,
        '${(marks.rulerM! * 100).toStringAsFixed(1)} cm',
        (s(a) + s(b)) / 2,
        _ruler,
      );
    }

    final pen = Paint()
      ..color = _mark
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    for (final role in roles) {
      final list = marks.of(role.id);
      for (final (i, p) in list.indexed) {
        canvas
          ..drawCircle(s(p), 9, Paint()..color = AppColors.scrim)
          ..drawCircle(s(p), 9, pen)
          ..drawCircle(s(p), 1.5, Paint()..color = _mark);
        final name = role.short ?? role.label;
        _label(canvas, role.many ? '$name ${i + 1}' : name, s(p), _mark);
      }
    }
  }

  void _cross(Canvas canvas, Offset p, Paint pen) {
    const r = 8.0;
    canvas
      ..drawLine(p - const Offset(r, 0), p + const Offset(r, 0), pen)
      ..drawLine(p - const Offset(0, r), p + const Offset(0, r), pen);
  }

  void _label(Canvas canvas, String text, Offset at, Color color) {
    final tp = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: text,
        style: AppType.caption.copyWith(color: color),
      ),
    )..layout();
    final box = Rect.fromLTWH(
      at.dx + 12,
      at.dy - tp.height - 10,
      tp.width + 8,
      tp.height + 4,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(4)),
      Paint()..color = AppColors.scrim,
    );
    tp.paint(canvas, box.topLeft + const Offset(4, 2));
  }

  @override
  bool shouldRepaint(_MarksPainter old) =>
      old.photo != photo || old.marks != marks || old.scale != scale;
}
