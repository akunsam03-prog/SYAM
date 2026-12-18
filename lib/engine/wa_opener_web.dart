import 'dart:js_interop';
import 'dart:js_interop_unsafe';

@JS('window.open')
external void _jsWindowOpen(JSString url, JSString target);

@JS('document')
external JSObject get _jsDocument;

void openExternalUrl(String url) {
  _jsWindowOpen(url.toJS, '_blank'.toJS);
}

void downloadTextFile(String filename, String content) {
  final encoded = Uri.encodeComponent(content);
  final anchor = _jsDocument.callMethod<JSObject>('createElement'.toJS, 'a'.toJS);
  anchor.setProperty('href'.toJS, 'data:application/json;charset=utf-8,$encoded'.toJS);
  anchor.setProperty('download'.toJS, filename.toJS);
  anchor.callMethod<JSAny?>('click'.toJS);
}