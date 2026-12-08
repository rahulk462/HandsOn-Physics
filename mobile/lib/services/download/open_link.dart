import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'open_link_stub.dart'
    if (dart.library.js_interop) 'open_link_web.dart'
    as platform;

/// Opens a web page in a new browser tab. Null where there is no browser.
final openLinkProvider = Provider<void Function(String url)?>(
  (ref) => platform.supported ? platform.openLink : null,
);
