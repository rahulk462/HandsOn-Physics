import 'package:flutter/widgets.dart';

/// Path of the clip under the app's base address (web/demo/).
const demoClipPath = 'demo/free-fall-demo.mp4';

/// Stands in for the clip where there is no browser video.
class DemoClip extends StatelessWidget {
  const DemoClip({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
