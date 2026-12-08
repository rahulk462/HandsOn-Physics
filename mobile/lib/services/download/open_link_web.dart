import 'package:web/web.dart' as web;

const supported = true;

void openLink(String url) => web.window.open(url, '_blank', 'noopener');
