// The demo clip plays in a browser <video> on the web. Elsewhere, such as in
// tests, there is no video element, so a plain note stands in.
export 'demo_clip_stub.dart' if (dart.library.js_interop) 'demo_clip_web.dart';
