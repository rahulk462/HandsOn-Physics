import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hands_on_physics/models/session_config.dart';
import 'package:hands_on_physics/services/camera/camera_or_test_video.dart';
import 'package:hands_on_physics/services/camera/frame_source.dart';

class _Camera implements FrameSource {
  @override
  String get name => 'fake camera';

  bool running = false;
  bool hasCamera = true;

  @override
  Future<void> start() async {
    if (!hasCamera) throw const NoCameraException();
    running = true;
  }

  @override
  Future<void> stop() async => running = false;

  @override
  bool get isRunning => running;

  @override
  FrameSize? get frameSize => const FrameSize(320, 427);

  @override
  Future<EncodedFrame?> capture({int width = 320}) async => null;

  @override
  Widget buildPreview(BuildContext context) => const SizedBox.expand();
}

class _PickableCamera extends _Camera implements CameraChooser {
  String? picked;

  @override
  Future<List<CameraOption>> listCameras() async => const [
    CameraOption('front', 'Front camera'),
    CameraOption('back', 'Back camera'),
  ];

  @override
  String? get selectedCameraId => picked;

  @override
  Future<void> selectCamera(String? id) async => picked = id;
}

void main() {
  test('uses the camera when there is one', () async {
    final camera = _Camera();
    final source = CameraOrTestVideo(camera);
    await source.start();
    expect(source.usingTestVideo, isFalse);
    expect(camera.running, isTrue);
    await source.stop();
    expect(camera.running, isFalse);
  });

  test('the test video stands in when there is no camera', () async {
    final source = CameraOrTestVideo(_Camera()..hasCamera = false);
    await source.start();
    expect(source.usingTestVideo, isTrue);
    expect(source.isRunning, isTrue);
    await source.stop();
  });

  test('passes the camera picker through, when the camera has one', () async {
    expect(CameraOrTestVideo(_Camera()).chooser, isNull);
    final camera = _PickableCamera();
    final chooser = CameraOrTestVideo(camera).chooser!;
    expect(await chooser.listCameras(), hasLength(2));
    await chooser.selectCamera('back');
    expect(camera.picked, 'back');
  });
}
