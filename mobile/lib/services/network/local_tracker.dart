import 'package:web_socket_channel/web_socket_channel.dart';

import 'local_tracker_stub.dart'
    if (dart.library.js_interop) 'local_tracker_web.dart'
    as platform;

/// Tracking on this device: the backend's tracker running in the browser
/// (Pyodide in a Web Worker, see web/local_tracker/). It answers the same
/// messages as the server, so [PhysicsSocket] talks to it like a WebSocket.
abstract final class LocalTracker {
  /// The address that means "this device" wherever a backend address goes.
  static const url = 'local://browser';

  static bool isLocal(String url) =>
      Uri.tryParse(url.trim())?.scheme == 'local';

  /// True where the page has the tracker's files and the browser can run
  /// them: WebAssembly and module workers.
  static bool get supported => platform.supported();

  /// Starts downloading and starting the tracker (about 27 MB, cached by the
  /// browser), so it is ready by the time an experiment starts.
  static void preload() => platform.preload();

  /// idle, loading, ready or failed.
  static String get state => platform.state();

  /// Why it failed to start, once [state] is failed.
  static String? get failure => platform.failure();

  static WebSocketChannel connect() => platform.connect();
}

/// Opens a backend connection: the tracker on this device for
/// [LocalTracker.url], otherwise a WebSocket to the server.
WebSocketChannel connectBackend(Uri uri) => uri.scheme == 'local'
    ? LocalTracker.connect()
    : WebSocketChannel.connect(uri);
