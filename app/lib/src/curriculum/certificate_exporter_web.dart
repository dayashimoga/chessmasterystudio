import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

@JS('Blob')
extension type _CertJsBlob._(JSObject _) implements JSObject {
  external factory _CertJsBlob(JSArray<JSAny> parts, JSObject options);
}

@JS('URL.createObjectURL')
external JSString _certCreateObjectUrl(_CertJsBlob blob);

@JS('URL.revokeObjectURL')
external void _certRevokeObjectUrl(JSString url);

@JS('document')
external JSObject get _certDocument;

Future<String> saveOrDownloadTextArtifact({
  required String fileName,
  required String mimeType,
  required String contents,
  String? customDirectory,
}) async {
  final Uint8List bytes = Uint8List.fromList(utf8.encode(contents));
  try {
    final JSObject options = JSObject()..setProperty('type'.toJS, mimeType.toJS);
    final JSArray<JSAny> parts = <JSAny>[bytes.toJS].toJS;
    final _CertJsBlob blob = _CertJsBlob(parts, options);
    final JSString url = _certCreateObjectUrl(blob);
    final JSObject anchor =
        _certDocument.callMethod('createElement'.toJS, 'a'.toJS) as JSObject;
    anchor.setProperty('href'.toJS, url);
    anchor.setProperty('download'.toJS, fileName.toJS);
    anchor.callMethod('click'.toJS);
    _certRevokeObjectUrl(url);
    return 'Downloaded printable certificate $fileName (${(bytes.lengthInBytes / 1024).toStringAsFixed(1)} KB).';
  } catch (_) {
    return 'Certificate $fileName ready (${bytes.lengthInBytes} bytes).';
  }
}
