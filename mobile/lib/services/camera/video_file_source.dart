import 'package:flutter/foundation.dart';

import '../../models/session_config.dart';
import 'frame_source.dart';
import 'video_file_source_stub.dart'
    if (dart.library.js_interop) 'web_video_file_source.dart'
    as platform;

/// A recorded video standing in for the camera, so a lab can be done as
/// homework from a clip filmed earlier.
///
/// It is a [FrameSource]: setup shows the paused video, and selecting the
/// object or placing the ruler works on the frame on screen exactly as on
/// a live camera picture. Every [EncodedFrame.captureTime] it hands out is
/// in video seconds; the session turns that into real time with the
/// slow motion setting before anything reaches the backend.
abstract interface class VideoFileSource implements FrameSource {
  String get fileName;

  /// Length of the video, in video seconds. Zero until [start] completes.
  double get duration;

  /// Frames per second the file plays at, measured from its frame times.
  /// Null when the browser could not tell.
  double? get fileFps;

  /// Where the video is, in video seconds.
  ValueListenable<double> get position;

  ValueListenable<bool> get playing;

  Future<void> seek(double videoSeconds);

  /// Moves [frames] frames forward, or back when negative, and pauses.
  Future<void> step(int frames);

  void play();
  void pause();

  /// Frames after [from] up to [to], in video seconds, one per frame of a
  /// file playing at [fileFps] and at most [maxFrames], each stamped with
  /// the time it shows in the video.
  Future<List<EncodedFrame>> extractFrames({
    required double from,
    required double to,
    required double fileFps,
    required int maxFrames,
    void Function(double progress)? progress,
    bool Function()? cancelled,
  });

  /// Releases the file. The source can't be used afterwards.
  void dispose();
}

/// A frame source that can stand a [VideoFileSource] in for its camera.
abstract interface class VideoHost {
  VideoFileSource? get video;

  /// Uses [video] instead of the camera, or the camera again when null.
  /// The camera is closed first, so only one picture is ever running.
  Future<void> useVideo(VideoFileSource? video);
}

/// The video [source] plays, when it is one or stands one in.
VideoFileSource? activeVideo(FrameSource source) => switch (source) {
  final VideoFileSource video => video,
  final VideoHost host => host.video,
  _ => null,
};

/// Whether this platform can open a video file. Only the web app can for
/// now; on an iPhone, the web app in Safari picks from Photos.
bool get canOpenVideoFiles => platform.supported;

/// Asks the user for a video file. Null if they cancel.
Future<VideoFileSource?> pickVideoFile() => platform.pickVideoFile();

/// Thrown when a picked file can't be played as a video.
class VideoFileException implements Exception {
  const VideoFileException(this.message);
  final String message;

  @override
  String toString() => message;
}
