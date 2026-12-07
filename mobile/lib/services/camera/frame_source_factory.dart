// Picks the camera at compile time: the browser camera on the web, and no
// camera (so the test video) anywhere else, such as in tests.
import 'camera_or_test_video.dart';
import 'frame_source.dart';
import 'frame_source_stub.dart'
    if (dart.library.js_interop) 'web_frame_source.dart';

export 'frame_source.dart';

/// The platform camera, falling back to a test video when there is none.
FrameSource createFrameSource() =>
    CameraOrTestVideo(createPlatformFrameSource());
