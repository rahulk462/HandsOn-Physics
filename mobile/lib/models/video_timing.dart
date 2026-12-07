/// How time in an uploaded video relates to real time.
///
/// A slow motion clip is filmed at a high camera frame rate (say 240 fps)
/// and often saved to play back at a normal rate (say 30 fps), so one second
/// of video shows 1/8 s of real motion. Physics must use real time: with
/// video time, every speed would be 8 times too small and every
/// acceleration 64 times too small.
///
/// [fileFps] is how fast the file plays, read from the file. [cameraFps] is
/// how fast the camera recorded, which only the student knows. When the
/// file already plays at the camera's rate (some phones save slow motion
/// that way), the two match and nothing is scaled.
class VideoTiming {
  const VideoTiming({required this.fileFps, this.cameraFps});

  /// Frames per second of video time, as the file plays.
  final double fileFps;

  /// Frames per second of real time, as the camera recorded. Null means a
  /// normal speed video: the same as [fileFps].
  final double? cameraFps;

  /// Frame rates offered as slow motion presets: what phones record.
  static const slowMotionPresets = [120.0, 240.0];

  /// Frame rates the app accepts, so a typo can't make time run backwards
  /// or stop.
  static const minFps = 1.0;
  static const maxFps = 2000.0;

  /// Real frames per second of the recorded motion.
  double get realFps => cameraFps ?? fileFps;

  /// Real seconds that pass in one second of video. 1 for a normal video,
  /// 1/8 for 240 fps slow motion played at 30 fps.
  double get realSecondsPerVideoSecond => fileFps / realFps;

  /// How many times slower than real life the video plays.
  double get slowdown => realFps / fileFps;

  bool get isSlowMotion => (slowdown - 1).abs() > 0.01;

  /// Real time, in seconds, at [videoSeconds] into the video.
  double realTime(double videoSeconds) =>
      videoSeconds * realSecondsPerVideoSecond;

  /// Video time, in seconds, that shows the moment [realSeconds] in.
  double videoTime(double realSeconds) =>
      realSeconds / realSecondsPerVideoSecond;

  VideoTiming withCameraFps(double? fps) =>
      VideoTiming(fileFps: fileFps, cameraFps: fps);

  /// Snaps a frame rate measured from frame times to the standard rate it
  /// is almost certainly meant to be, since frame times carry rounding.
  /// 29.97 fps snaps to 30: the 0.1 % difference is far below what the
  /// tracking can resolve.
  static double snapFps(double measured) {
    const standard = [
      24.0,
      25.0,
      30.0,
      48.0,
      50.0,
      60.0,
      90.0,
      100.0,
      120.0,
      240.0,
      480.0,
      960.0,
    ];
    double? best;
    var bestError = 0.02;
    for (final fps in standard) {
      final error = (measured - fps).abs() / fps;
      if (error < bestError) {
        best = fps;
        bestError = error;
      }
    }
    return best ?? double.parse(measured.toStringAsFixed(2));
  }

  @override
  bool operator ==(Object other) =>
      other is VideoTiming &&
      other.fileFps == fileFps &&
      other.cameraFps == cameraFps;

  @override
  int get hashCode => Object.hash(fileFps, cameraFps);

  @override
  String toString() =>
      'VideoTiming(file $fileFps fps, camera ${cameraFps ?? fileFps} fps)';
}
