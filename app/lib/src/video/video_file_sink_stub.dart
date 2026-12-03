import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

@JS('Blob')
extension type _JsBlob._(JSObject _) implements JSObject {
  external factory _JsBlob(JSArray<JSAny> parts, JSObject options);
}

@JS('URL.createObjectURL')
external JSString _createObjectUrl(_JsBlob blob);

@JS('URL.revokeObjectURL')
external void _revokeObjectUrl(JSString url);

@JS('document')
external JSObject get _document;

abstract interface class PlatformVideoFileSink {
  int get bytesWritten;
  Future<void> writeBytes(Uint8List bytes);
  Future<void> patchUint32BeAt(int offset, int value);
  Future<Uint8List?> commit();
  Future<void> abortAndDelete();
}

class MemoryVideoFileSink implements PlatformVideoFileSink {
  final BytesBuilder _builder = BytesBuilder(copy: false);
  final List<({int offset, int value})> _patches = <({int offset, int value})>[];
  bool _aborted = false;

  @override
  int get bytesWritten => _builder.length;

  @override
  Future<void> writeBytes(Uint8List bytes) async {
    if (_aborted || bytes.isEmpty) return;
    _builder.add(Uint8List.fromList(bytes));
  }

  @override
  Future<void> patchUint32BeAt(int offset, int value) async {
    _patches.add((offset: offset, value: value));
  }

  @override
  Future<Uint8List?> commit() async {
    if (_aborted) return null;
    final Uint8List raw = _builder.takeBytes();
    final ByteData view = ByteData.view(raw.buffer);
    for (final ({int offset, int value}) p in _patches) {
      if (p.offset + 4 <= raw.lengthInBytes) {
        view.setUint32(p.offset, p.value, Endian.big);
      }
    }
    return raw;
  }

  @override
  Future<void> abortAndDelete() async {
    _aborted = true;
    _builder.clear();
  }
}

PlatformVideoFileSink createPlatformVideoSink(String outputPath) =>
    MemoryVideoFileSink();

Future<void> writeCompanionTextFile(String path, String contents) async {}

Future<bool> pathExistsOnPlatform(String path) async => false;

bool pathExistsSyncOnPlatform(String path) => false;

Future<int> fileSizeOnPlatform(String path) async => 0;

Future<
    ({
      bool hasFtyp,
      bool hasMdat,
      bool hasMoov,
      List<String> topLevelBoxTypes,
      Uint8List? moovBodyBytes,
      int totalBytes,
    })> inspectMp4FileAtomsOnPlatform(String path) async => (
      hasFtyp: false,
      hasMdat: false,
      hasMoov: false,
      topLevelBoxTypes: const <String>[],
      moovBodyBytes: null,
      totalBytes: 0,
    );

String? findExternalCommandOnPath(List<String> names) => null;

Future<String> defaultVideoExportDirectoryOnPlatform() async =>
    'memory://chess_mastery_studio';

Future<String?> readLocalTextFileOnPlatform(String path) async => null;

Future<String> shareOrDownloadExportOnPlatform({
  required Uint8List? webMp4Bytes,
  required String outputPath,
  String? suggestedFilename,
}) async {
  if (webMp4Bytes == null || webMp4Bytes.isEmpty) {
    return 'No in-memory MP4 bytes available to download.';
  }
  final String fileName = (suggestedFilename != null &&
          suggestedFilename.trim().isNotEmpty)
      ? suggestedFilename.trim()
      : 'chess_mastery_video.mp4';
  try {
    final JSObject options = JSObject()
      ..setProperty('type'.toJS, 'video/mp4'.toJS);
    final JSArray<JSAny> parts = <JSAny>[webMp4Bytes.toJS].toJS;
    final _JsBlob blob = _JsBlob(parts, options);
    final JSString url = _createObjectUrl(blob);
    final JSObject anchor =
        _document.callMethod('createElement'.toJS, 'a'.toJS) as JSObject;
    anchor.setProperty('href'.toJS, url);
    anchor.setProperty('download'.toJS, fileName.toJS);
    anchor.callMethod('click'.toJS);
    _revokeObjectUrl(url);
    return 'Browser download triggered ($fileName, ${(webMp4Bytes.lengthInBytes / 1024).toStringAsFixed(1)} KB).';
  } catch (e) {
    return 'In-memory MP4 ready ($fileName, ${webMp4Bytes.lengthInBytes} bytes).';
  }
}
