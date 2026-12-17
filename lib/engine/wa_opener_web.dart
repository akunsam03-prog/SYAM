import 'dart:js_interop';

@JS('window.open')
external void _jsWindowOpen(JSString url, JSString target);

void openExternalUrl(String url) {
  _jsWindowOpen(url.toJS, '_blank'.toJS);
}