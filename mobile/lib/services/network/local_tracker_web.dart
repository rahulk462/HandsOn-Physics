import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:async/async.dart';
import 'package:stream_channel/stream_channel.dart';
import 'package:web/web.dart' as web;
import 'package:web_socket_channel/web_socket_channel.dart';

/// window.handsOnLocalTracker, from web/local_tracker/local_tracker.js.
extension type _Tracker._(JSObject _) implements JSObject {
  external bool get supported;
  external void preload();
  @JS('state')
  external String currentState();
  @JS('failure')
  external String? currentFailure();
  external _Connection connect(
    JSFunction onOpen,
    JSFunction onMessage,
    JSFunction onClose,
  );
}

extension type _Connection._(JSObject _) implements JSObject {
  external void send(JSAny data);
  external void close();
}

_Tracker? get _tracker {
  final value = web.window.getProperty<JSAny?>('handsOnLocalTracker'.toJS);
  return value == null ? null : value as _Tracker;
}

bool supported() => _tracker?.supported ?? false;
void preload() => _tracker?.preload();
String state() => _tracker?.currentState() ?? 'failed';
String? failure() => _tracker == null
    ? 'This page has no tracker files.'
    : _tracker!.currentFailure();

WebSocketChannel connect() => _LocalChannel();

/// A connection to the tracker, shaped like a WebSocket so [PhysicsSocket],
/// recorded analysis and object selection use it unchanged.
class _LocalChannel with StreamChannelMixin implements WebSocketChannel {
  _LocalChannel() {
    final tracker = _tracker;
    if (tracker == null) {
      _ready.completeError(StateError(failure()!));
      _incoming.close();
      return;
    }
    _connection = tracker.connect(
      (() {
        if (!_ready.isCompleted) _ready.complete();
      }).toJS,
      ((JSString text) {
        if (!_incoming.isClosed) _incoming.add(text.toDart);
      }).toJS,
      ((JSString? reason) {
        final error = StateError(
          'The tracker on this device could not start: '
          '${reason?.toDart ?? 'unknown reason'}',
        );
        if (!_ready.isCompleted) {
          _ready.completeError(error);
        } else if (!_incoming.isClosed) {
          _incoming.addError(error);
        }
        _incoming.close();
      }).toJS,
    );
    _outgoing.stream.listen(
      (data) {
        final connection = _connection;
        if (connection == null) return;
        if (data is String) {
          connection.send(data.toJS);
        } else if (data is List<int>) {
          final bytes = data is Uint8List ? data : Uint8List.fromList(data);
          connection.send(bytes.toJS);
        }
      },
      onDone: () {
        _connection?.close();
        _connection = null;
        if (!_incoming.isClosed) _incoming.close();
      },
    );
  }

  _Connection? _connection;
  final _ready = Completer<void>();
  final _incoming = StreamController<dynamic>();
  final _outgoing = StreamController<dynamic>();
  late final _LocalSink _sink = _LocalSink(_outgoing);

  @override
  Future<void> get ready => _ready.future;
  @override
  Stream get stream => _incoming.stream;
  @override
  WebSocketSink get sink => _sink;
  @override
  String? get protocol => null;
  @override
  int? get closeCode => null;
  @override
  String? get closeReason => null;
}

class _LocalSink extends DelegatingStreamSink implements WebSocketSink {
  _LocalSink(super.sink);

  @override
  Future close([int? closeCode, String? closeReason]) => super.close();
}
