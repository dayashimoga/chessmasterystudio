import 'dart:js_interop';
import 'dart:js_interop_unsafe';

@JS('localStorage.getItem')
external JSString? _lsGetItem(JSString key);

@JS('localStorage.setItem')
external void _lsSetItem(JSString key, JSString value);

@JS('localStorage.removeItem')
external void _lsRemoveItem(JSString key);

bool get hasBrowserSqlJs {
  try {
    return globalContext.has('initSqlJs') &&
        globalContext.getProperty<JSAny?>('initSqlJs'.toJS) != null;
  } catch (_) {
    return false;
  }
}

bool get prefersWebKvStore => !hasBrowserSqlJs;

String? readWebKv(String key) {
  try {
    return _lsGetItem(key.toJS)?.toDart;
  } catch (_) {
    return null;
  }
}

void writeWebKv(String key, String value) {
  try {
    _lsSetItem(key.toJS, value.toJS);
  } catch (_) {}
}

void removeWebKv(String key) {
  try {
    _lsRemoveItem(key.toJS);
  } catch (_) {}
}
