import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../core/config/app_config.dart';
import '../../models/physics_state.dart';
import '../../models/session_config.dart';
import 'local_visual_tracker.dart';

/// A camera that can show a live preview and hand out JPEG frames on demand.
///
/// It is a pull model: the session asks for a frame only when the socket
/// has room (see flow control in docs/protocol.md), so frames never queue.
///
/// Implementations:
/// * `WebFrameSource`: the browser camera, through getUserMedia.
/// * `VideoFileSource`: a video the student opened instead of the camera.
/// * `TestVideoFrameSource`: a drawn ball, for devices with no camera.
abstract class FrameSource {
  /// What the debug log calls this camera. Not `runtimeType`, which is
  /// minified in web release builds.
  String get name;

  /// Opens the camera. Throws [NoCameraException] if the device has no
  /// camera, or [CameraUnavailableException] if it could not be opened.
  Future<void> start();

  /// Releases the camera. Safe to call more than once.
  Future<void> stop();

  bool get isRunning;

  /// Size of the frames [capture] returns at the default width, or null
  /// before [start] completes. Its aspect ratio matches the preview.
  FrameSize? get frameSize;

  /// Grabs the current camera image as a JPEG [width] pixels wide.
  /// Returns null if no image is available yet.
  Future<EncodedFrame?> capture({int width = AppConfig.frameWidth});

  /// The live preview, filling its parent like `BoxFit.cover`. The overlay's
  /// coordinate mapper assumes exactly this fit.
  Widget buildPreview(BuildContext context);
}

abstract interface class LocalVisualSource {
  bool get supportsLocalEstimates;
  ValueListenable<VisualEstimate?> get visualEstimate;
  Map<String, num> get localVisualStats;
  void enableLocalEstimates(bool enabled);
  void validateLocalEstimate(PhysicsState observation);
}

/// A camera the browser can open, for the camera picker.
class CameraOption {
  const CameraOption(this.id, this.label);

  /// The browser's device id, stable for this site.
  final String id;
  final String label;
}

/// A frame source with more than one camera to choose from: a laptop with
/// a USB webcam, or a phone's front and back cameras.
abstract interface class CameraChooser {
  /// Every camera, by name once the user has allowed camera access. Before
  /// that the browser hides names, and may list none.
  Future<List<CameraOption>> listCameras();

  /// The camera picked in settings, or null to let the browser choose (the
  /// back camera on a phone).
  String? get selectedCameraId;

  /// Remembers [id] for later visits and, if the camera is open, switches
  /// to it straight away.
  Future<void> selectCamera(String? id);
}

class CameraUnavailableException implements Exception {
  const CameraUnavailableException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// The device has no camera at all.
class NoCameraException extends CameraUnavailableException {
  const NoCameraException() : super('No camera found on this device.');
}
