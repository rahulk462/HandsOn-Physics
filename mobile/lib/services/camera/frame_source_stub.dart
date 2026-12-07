import 'package:flutter/widgets.dart';

import '../../core/config/app_config.dart';
import '../../models/session_config.dart';
import 'frame_source.dart';

/// Outside a browser (the test runner, a desktop debug build) there is no
/// camera, so the test video stands in.
FrameSource createPlatformFrameSource() => const _NoCamera();

class _NoCamera implements FrameSource {
  const _NoCamera();

  @override
  String get name => 'no camera';

  @override
  Future<void> start() async => throw const NoCameraException();

  @override
  Future<void> stop() async {}

  @override
  bool get isRunning => false;

  @override
  FrameSize? get frameSize => null;

  @override
  Future<EncodedFrame?> capture({int width = AppConfig.frameWidth}) async =>
      null;

  @override
  Widget buildPreview(BuildContext context) => const SizedBox.shrink();
}
