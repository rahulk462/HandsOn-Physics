import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/logging/debug_log.dart';
import '../models/video_timing.dart';
import '../services/camera/video_file_source.dart';
import 'calibration_controller.dart';
import 'session_controller.dart';

/// The video file standing in for the camera, and how its time maps to
/// real time. Null while the app uses the camera.
class VideoInput {
  const VideoInput({
    required this.fileName,
    required this.duration,
    required this.timing,
    required this.fpsMeasured,
  });

  final String fileName;

  /// Length in video seconds.
  final double duration;
  final VideoTiming timing;

  /// False when the browser could not time the frames, so [timing]'s file
  /// rate is a guess the student should check.
  final bool fpsMeasured;

  /// Real seconds the video covers.
  double get realDuration => timing.realTime(duration);

  VideoInput copyWith({VideoTiming? timing, bool? fpsMeasured}) => VideoInput(
    fileName: fileName,
    duration: duration,
    timing: timing ?? this.timing,
    fpsMeasured: fpsMeasured ?? this.fpsMeasured,
  );
}

class VideoInputController extends Notifier<VideoInput?> {
  /// Assumed when the browser can't time the frames: what phones record.
  static const fallbackFps = 30.0;

  @override
  VideoInput? build() => null;

  VideoHost? get _host => switch (ref.read(frameSourceProvider)) {
    final VideoHost host => host,
    _ => null,
  };

  /// Asks for a video and opens it in place of the camera. False if the
  /// student cancelled. Throws [VideoFileException] for a file the browser
  /// can't play.
  Future<bool> open() async {
    final host = _host;
    if (host == null || !canOpenVideoFiles) {
      throw const VideoFileException(
        'Opening a video needs the web app. Open the app in a browser.',
      );
    }
    final video = await pickVideoFile();
    if (video == null || !ref.mounted) return false;
    await ref.read(sessionProvider.notifier).stop();
    await host.useVideo(video);
    try {
      await video.start();
    } catch (_) {
      await host.useVideo(null);
      if (ref.mounted) state = null;
      rethrow;
    }
    if (!ref.mounted) return false;
    // Marks from another picture would point at the wrong pixels.
    ref.read(calibrationProvider.notifier).reset();
    final fps = video.fileFps;
    state = VideoInput(
      fileName: video.fileName,
      duration: video.duration,
      timing: VideoTiming(fileFps: fps ?? fallbackFps),
      fpsMeasured: fps != null,
    );
    log.i('Video input: ${video.fileName}, ${state!.timing}');
    return true;
  }

  /// Back to the camera.
  Future<void> close() async {
    if (state == null) return;
    await ref.read(sessionProvider.notifier).stop();
    await _host?.useVideo(null);
    if (!ref.mounted) return;
    ref.read(calibrationProvider.notifier).reset();
    state = null;
  }

  /// The camera's frame rate when the clip was filmed. Null for a normal
  /// speed video.
  void setCameraFps(double? fps) {
    final input = state;
    if (input == null) return;
    final valid = fps?.clamp(VideoTiming.minFps, VideoTiming.maxFps).toDouble();
    state = input.copyWith(timing: input.timing.withCameraFps(valid));
    log.i('Video timing: ${state!.timing}');
  }

  /// Corrects the file's frame rate when the browser could not time it.
  void setFileFps(double fps) {
    final input = state;
    if (input == null) return;
    final valid = fps.clamp(VideoTiming.minFps, VideoTiming.maxFps).toDouble();
    state = input.copyWith(
      timing: VideoTiming(fileFps: valid, cameraFps: input.timing.cameraFps),
    );
    log.i('Video timing: ${state!.timing}');
  }
}

final videoInputProvider = NotifierProvider<VideoInputController, VideoInput?>(
  VideoInputController.new,
);
