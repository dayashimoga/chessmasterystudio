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

/// Posts JSON to an optional configured LLM endpoint on Web/WASM via `fetch`
/// with a strict 25-second `AbortController` timeout matching native hygiene.
Future<String> postLlmJson(
  Uri endpoint,
  Map<String, String> headers,
  String jsonBody,
) async {
  final _JsAbortController controller = _JsAbortController();
  final JSObject jsHeaders = JSObject();
  headers.forEach((String k, String v) {
    jsHeaders.setProperty(k.toJS, v.toJS);
  });
  jsHeaders.setProperty('Content-Type'.toJS, 'application/json'.toJS);

  final JSObject init = JSObject()
    ..setProperty('method'.toJS, 'POST'.toJS)
    ..setProperty('headers'.toJS, jsHeaders)
    ..setProperty('body'.toJS, jsonBody.toJS)
    ..setProperty('signal'.toJS, controller.signal);

  final Timer timer = Timer(
    const Duration(seconds: 25),
    () => controller.abort(),
  );
  try {
    final _JsFetchResponse response = await _jsFetch(
      endpoint.toString().toJS,
      init,
    ).toDart.timeout(const Duration(seconds: 25));
    final String text =
        (await response.text().toDart.timeout(const Duration(seconds: 25)))
            .toDart;
    if (!response.ok) {
      throw StateError(
        'LLM endpoint HTTP ${response.status}: ${text.length > 240 ? text.substring(0, 240) : text}',
      );
    }
    return text;
  } finally {
    timer.cancel();
  }
}
