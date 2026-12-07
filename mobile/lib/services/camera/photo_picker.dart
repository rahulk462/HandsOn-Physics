import 'dart:typed_data';

import 'photo_picker_stub.dart'
    if (dart.library.js_interop) 'web_photo_picker.dart'
    as platform;

/// Whether this platform can open a photo from the device.
bool get canPickPhotos => platform.supported;

/// Asks the student for a photo, from the files or, on a phone, the
/// camera app. Null if they cancelled.
Future<Uint8List?> pickPhoto() => platform.pickPhoto();
