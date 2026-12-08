import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

import '../../core/theme/tokens.dart';

/// Path of the clip under the app's base address (web/demo/).
const demoClipPath = 'demo/free-fall-demo.mp4';

/// The free-fall demo clip with the browser's own controls. It loads only
/// when played, so the About page stays light.
class DemoClip extends StatelessWidget {
  const DemoClip({super.key});

  static const _viewType = 'hands-on-demo-clip';
  static bool _registered = false;

  static void _register() {
    if (_registered) return;
    _registered = true;
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int _) {
      return web.HTMLVideoElement()
        ..src = demoClipPath
        ..poster = 'demo/free-fall-demo.jpg'
        ..controls = true
        ..preload = 'none'
        ..playsInline = true
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.backgroundColor = '#14171b'
        ..setAttribute('aria-label', 'Demo: tracking a falling ball');
    });
  }

  @override
  Widget build(BuildContext context) {
    _register();
    return ClipRRect(
      borderRadius: AppRadii.panelAll,
      // The clip is 1280 x 920: the app on top, captions below.
      child: const AspectRatio(
        aspectRatio: 1280 / 920,
        child: HtmlElementView(viewType: _viewType),
      ),
    );
  }
}
