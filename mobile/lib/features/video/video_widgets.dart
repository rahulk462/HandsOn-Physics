import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_icons.dart';
import '../../core/theme/tokens.dart';
import '../../models/video_timing.dart';
import '../../services/camera/video_file_source.dart';
import '../../state/video_input.dart';

/// Play, pause, frame steps and a scrubber for an uploaded video, with the
/// time shown in both video and real seconds when they differ.
class VideoControls extends ConsumerWidget {
  const VideoControls({super.key, required this.video, this.enabled = true});

  final VideoFileSource video;
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final timing = ref.watch(videoInputProvider.select((v) => v?.timing));
    final duration = video.duration;
    return ColoredBox(
      color: AppColors.graphiteRaised,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
        child: ValueListenableBuilder<bool>(
          valueListenable: video.playing,
          builder: (context, playing, _) => Row(
            children: [
              IconButton(
                tooltip: 'Previous frame',
                icon: const Icon(AppIcons.skipBack, size: 18),
                onPressed: enabled ? () => video.step(-1) : null,
              ),
              IconButton(
                tooltip: playing ? 'Pause video' : 'Play video',
                icon: Icon(playing ? AppIcons.pause : AppIcons.play, size: 18),
                onPressed: enabled
                    ? (playing ? video.pause : video.play)
                    : null,
              ),
              IconButton(
                tooltip: 'Next frame',
                icon: const Icon(AppIcons.skipForward, size: 18),
                onPressed: enabled ? () => video.step(1) : null,
              ),
              Expanded(
                child: ValueListenableBuilder<double>(
                  valueListenable: video.position,
                  builder: (context, position, _) => Row(
                    children: [
                      Expanded(
                        child: Slider(
                          value: position.clamp(0, duration).toDouble(),
                          max: duration > 0 ? duration : 1,
                          inactiveColor: AppColors.inkMutedDark.withValues(
                            alpha: 0.4,
                          ),
                          semanticFormatterCallback: (v) =>
                              '${v.toStringAsFixed(2)} seconds',
                          onChanged: enabled && duration > 0
                              ? video.seek
                              : null,
                        ),
                      ),
                      _TimeReadout(position: position, timing: timing),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimeReadout extends StatelessWidget {
  const _TimeReadout({required this.position, required this.timing});

  final double position;
  final VideoTiming? timing;

  @override
  Widget build(BuildContext context) {
    final timing = this.timing;
    final style = AppType.readoutSmall.copyWith(color: AppColors.vellum);
    final video = '${position.toStringAsFixed(2)} s';
    if (timing == null || !timing.isSlowMotion) {
      return Text(video, style: style);
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text('video $video', style: style),
        Text(
          'real ${timing.realTime(position).toStringAsFixed(3)} s',
          style: style.copyWith(color: AppColors.inkMutedDark),
        ),
      ],
    );
  }
}

/// Asks whether the clip is slow motion and at what frame rate it was
/// filmed, and says what that does to time.
class VideoTimingPanel extends ConsumerWidget {
  const VideoTimingPanel({super.key});

  static String _fps(double fps) =>
      fps == fps.roundToDouble() ? fps.toStringAsFixed(0) : '$fps';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final input = ref.watch(videoInputProvider);
    if (input == null) return const SizedBox.shrink();
    final controller = ref.read(videoInputProvider.notifier);
    final timing = input.timing;
    final camera = timing.cameraFps;
    final preset = camera == null
        ? 'normal'
        : VideoTiming.slowMotionPresets.contains(camera)
        ? _fps(camera)
        : 'other';
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          input.fpsMeasured
              ? 'This file plays at ${_fps(timing.fileFps)} frames per second.'
              : "Your browser didn't report the file's frame rate. Check it "
                    "in your phone's video details.",
          style: AppType.caption.copyWith(color: scheme.onSurfaceVariant),
        ),
        if (!input.fpsMeasured) ...[
          const SizedBox(height: AppSpace.sm),
          _FpsField(
            key: const ValueKey('file-fps'),
            label: 'File frame rate',
            value: timing.fileFps,
            onChanged: controller.setFileFps,
          ),
        ],
        const SizedBox(height: AppSpace.md),
        Text('Filmed as', style: AppType.label),
        const SizedBox(height: AppSpace.sm),
        SegmentedButton<String>(
          showSelectedIcon: false,
          segments: [
            const ButtonSegment(value: 'normal', label: Text('Normal')),
            for (final fps in VideoTiming.slowMotionPresets)
              ButtonSegment(value: _fps(fps), label: Text('${_fps(fps)} fps')),
            const ButtonSegment(value: 'other', label: Text('Other')),
          ],
          selected: {preset},
          onSelectionChanged: (picked) => switch (picked.single) {
            'normal' => controller.setCameraFps(null),
            'other' => controller.setCameraFps(camera ?? timing.fileFps * 2),
            final fps => controller.setCameraFps(double.parse(fps)),
          },
        ),
        if (preset == 'other') ...[
          const SizedBox(height: AppSpace.sm),
          _FpsField(
            key: const ValueKey('camera-fps'),
            label: 'Camera frame rate',
            value: camera ?? timing.fileFps,
            onChanged: controller.setCameraFps,
          ),
        ],
        const SizedBox(height: AppSpace.md),
        Text(
          timing.isSlowMotion
              ? 'Plays ${timing.slowdown.toStringAsFixed(timing.slowdown >= 10 ? 0 : 1)} '
                    'times slower than real life. One second of video is '
                    '${timing.realSecondsPerVideoSecond.toStringAsFixed(3)} s '
                    'of real time, and all physics uses real time.'
              : 'Video time is real time.',
          style: AppType.caption.copyWith(color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _FpsField extends StatefulWidget {
  const _FpsField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  State<_FpsField> createState() => _FpsFieldState();
}

class _FpsFieldState extends State<_FpsField> {
  late final _text = TextEditingController(
    text: VideoTimingPanel._fps(widget.value),
  );
  bool _invalid = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    final fps = double.tryParse(value.replaceAll(',', '.'));
    final valid =
        fps != null && fps >= VideoTiming.minFps && fps <= VideoTiming.maxFps;
    setState(() => _invalid = !valid);
    if (valid) widget.onChanged(fps);
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _text,
    onChanged: _onChanged,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
    textAlign: TextAlign.end,
    decoration: InputDecoration(
      isDense: true,
      labelText: widget.label,
      suffixText: 'fps',
      errorText: _invalid ? 'Use 1 to 2000 fps' : null,
    ),
  );
}
