import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

@JS('fetch')
external JSPromise<_JsSyncResponse> _jsFetch(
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
extension type _JsSyncResponse._(JSObject _) implements JSObject {
  external bool get ok;
  external int get status;
  external JSPromise<JSString> text();
}

/// Bounded optional self-hosted HTTPS (or loopback test HTTP) sync POST request
/// on Web/PWA with 10s `AbortController` timeout.
Future<String> postSelfHostedSyncBundle(
  Uri endpoint,
  String jsonBody,
) async {
  final bool isHttps = endpoint.scheme == 'https';
  final bool isLoopback = endpoint.scheme == 'http' &&
      (endpoint.host == 'localhost' ||
          endpoint.host == '127.0.0.1' ||
          endpoint.host == '::1');
  if (!isHttps && !isLoopback) {
    throw const FormatException(
      'Self-hosted sync requires https:// (or loopback http://localhost / http://127.0.0.1).',
    );
  }

  final _JsAbortController controller = _JsAbortController();
  final JSObject headers = JSObject()
    ..setProperty('Accept'.toJS, 'application/json'.toJS)
    ..setProperty('Content-Type'.toJS, 'application/json'.toJS);
  final JSObject init = JSObject()
    ..setProperty('method'.toJS, 'POST'.toJS)
    ..setProperty('headers'.toJS, headers)
    ..setProperty('body'.toJS, jsonBody.toJS)
    ..setProperty('signal'.toJS, controller.signal);

  final Timer timer = Timer(const Duration(seconds: 10), () {
    controller.abort();
  });
  try {
    final _JsSyncResponse response = await _jsFetch(
      endpoint.toString().toJS,
      init,
    ).toDart;
    if (!response.ok) {
      throw Exception(
        'Self-hosted sync server returned HTTP ${response.status}',
      );
    }
    return (await response.text().toDart).toDart;
  } finally {
    timer.cancel();
  }
}
