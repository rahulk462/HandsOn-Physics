import 'package:web_socket_channel/web_socket_channel.dart';

bool supported() => false;
void preload() {}
String state() => 'failed';
String? failure() => 'Tracking on this device needs a web browser.';
WebSocketChannel connect() =>
    throw UnsupportedError('Tracking on this device needs a web browser.');
