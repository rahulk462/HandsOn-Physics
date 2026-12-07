import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import '../../core/logging/debug_log.dart';

const supported = true;

Future<Uint8List?> pickPhoto() async {
  // No capture attribute, so a phone offers its camera and its gallery.
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = 'image/*';
  final picked = Completer<web.File?>();
  void finish(web.Event _) {
    if (!picked.isCompleted) picked.complete(input.files?.item(0));
  }

  input
    ..addEventListener('change', finish.toJS)
    ..addEventListener('cancel', finish.toJS);
  input.click();
  final file = await picked.future;
  if (file == null) {
    log.i('No photo picked');
    return null;
  }
  log.i(
    'Photo picked: ${file.name}, ${(file.size / 1e6).toStringAsFixed(1)} MB',
  );
  final buffer = await file.arrayBuffer().toDart;
  return buffer.toDart.asUint8List();
}
