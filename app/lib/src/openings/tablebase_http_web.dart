import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

@JS('fetch')
external JSPromise<_JsFetchResponse> _jsFetch(
  JSString url,
  JSObject init,
);

@JS('AbortController')
extension type _JsAbortController._(JSObject _) implements JSObject {
  external factory _JsAbortController();
  external JSObject get signal;
  external void abort();
}

@JS()
extension type _JsFetchResponse._(JSObject _) implements JSObject {
  external bool get ok;
  external int get status;
  external JSPromise<JSString> text();
}

/// Performs a bounded HTTPS GET request on Web/WASM via `fetch` + 10s `AbortController`.
Future<String> fetchTablebaseJsonGet(Uri endpoint) async {
  final bool isHttps = endpoint.scheme == 'https';
  final bool isLoopback = endpoint.scheme == 'http' &&
      (endpoint.host == 'localhost' ||
          endpoint.host == '127.0.0.1' ||
          endpoint.host == '::1');
  if (!isHttps && !isLoopback) {
    throw const FormatException(
      'Online Syzygy tablebase probe requires HTTPS (or loopback test URL).',
    );
  }

  final _JsAbortController controller = _JsAbortController();
  final JSObject headers = JSObject()
    ..setProperty('Accept'.toJS, 'application/json'.toJS);
  final JSObject init = JSObject()
    ..setProperty('method'.toJS, 'GET'.toJS)
    ..setProperty('headers'.toJS, headers)
    ..setProperty('signal'.toJS, controller.signal);

  final Timer timer = Timer(
    const Duration(seconds: 10),
    () => controller.abort(),
  );
  try {
    final _JsFetchResponse res =
        await _jsFetch(endpoint.toString().toJS, init).toDart;
    final String body = (await res.text().toDart).toDart;
    if (!res.ok) {
      throw StateError('Tablebase endpoint returned HTTP ${res.status}');
    }
    return body;
  } finally {
    timer.cancel();
  }
}
