import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

abstract interface class PlatformVideoFileSink {
  int get bytesWritten;
  Future<void> writeBytes(Uint8List bytes);
  Future<void> patchUint32BeAt(int offset, int value);
  Future<Uint8List?> commit();
  Future<void> abortAndDelete();
}

class NativeVideoFileSink implements PlatformVideoFileSink {
  NativeVideoFileSink(String finalPath)
      : finalPath = finalPath.trim(),
        partPath = '${finalPath.trim()}.part' {
    if (this.finalPath.isEmpty) {
      throw ArgumentError.value(finalPath, 'finalPath', 'must not be empty');
    }
  }

  final String finalPath;
  final String partPath;
  RandomAccessFile? _raf;
  int _bytesWritten = 0;
  bool _closed = false;

  @override
  int get bytesWritten => _bytesWritten;

  Future<RandomAccessFile> _ensureOpen() async {
    final RandomAccessFile? existing = _raf;
    if (existing != null) return existing;
    final File part = File(partPath);
    if (!part.parent.existsSync()) {
      await part.parent.create(recursive: true);
    }
    final RandomAccessFile opened = await part.open(mode: FileMode.write);
    _raf = opened;
    return opened;
  }

  @override
  Future<void> writeBytes(Uint8List bytes) async {
    if (bytes.isEmpty) return;
    final RandomAccessFile raf = await _ensureOpen();
    await raf.writeFrom(bytes);
    _bytesWritten += bytes.length;
  }

  @override
  Future<void> patchUint32BeAt(int offset, int value) async {
    final RandomAccessFile raf = await _ensureOpen();
    final int saved = await raf.position();
    final ByteData bd = ByteData(4)..setUint32(0, value, Endian.big);
    await raf.setPosition(offset);
    await raf.writeFrom(bd.buffer.asUint8List());
    await raf.setPosition(saved);
  }

  @override
  Future<Uint8List?> commit() async {
    if (!_closed) {
      await _raf?.flush();
      await _raf?.close();
      _raf = null;
      _closed = true;
    }
    final File part = File(partPath);
    if (await part.exists()) {
      final File target = File(finalPath);
      if (await target.exists()) {
        await target.delete();
      }
      await part.rename(finalPath);
    }
    return null;
  }

  @override
  Future<void> abortAndDelete() async {
    if (!_closed) {
      try {
        await _raf?.close();
      } catch (_) {}
      _raf = null;
      _closed = true;
    }
    final File part = File(partPath);
    if (await part.exists()) {
      await part.delete();
    }
  }
}

PlatformVideoFileSink createPlatformVideoSink(String outputPath) =>
    NativeVideoFileSink(outputPath);

Future<void> writeCompanionTextFile(String path, String contents) async {
  final File f = File(path);
  if (!f.parent.existsSync()) {
    await f.parent.create(recursive: true);
  }
  await f.writeAsString(contents);
}

Future<bool> pathExistsOnPlatform(String path) => File(path).exists();

bool pathExistsSyncOnPlatform(String path) =>
    path.trim().isNotEmpty && File(path.trim()).existsSync();

Future<int> fileSizeOnPlatform(String path) async {
  final File f = File(path);
  return (await f.exists()) ? await f.length() : 0;
}

/// Streams only top-level ISO-BMFF box headers (8/16 bytes) and the compact
/// `moov` atom from disk via `RandomAccessFile.setPosition`, seeking straight
/// over `mdat` payloads in constant bounded memory (`O(moov)`).
Future<
    ({
      bool hasFtyp,
      bool hasMdat,
      bool hasMoov,
      List<String> topLevelBoxTypes,
      Uint8List? moovBodyBytes,
      int totalBytes,
    })> inspectMp4FileAtomsOnPlatform(String path) async {
  final File f = File(path);
  if (!await f.exists()) {
    return (
      hasFtyp: false,
      hasMdat: false,
      hasMoov: false,
      topLevelBoxTypes: const <String>[],
      moovBodyBytes: null,
      totalBytes: 0,
    );
  }
  final RandomAccessFile raf = await f.open(mode: FileMode.read);
  try {
    final int totalLen = await raf.length();
    final List<String> topTypes = <String>[];
    bool hasFtyp = false;
    bool hasMdat = false;
    bool hasMoov = false;
    Uint8List? moovBodyBytes;

    int pos = 0;
    while (pos + 8 <= totalLen) {
      await raf.setPosition(pos);
      final Uint8List hdr = await raf.read(8);
      if (hdr.lengthInBytes < 8) break;
      final ByteData view = ByteData.sublistView(hdr);
      int size = view.getUint32(0, Endian.big);
      final String type = String.fromCharCodes(hdr.sublist(4, 8));
      int headerLen = 8;
      if (size == 1 && pos + 16 <= totalLen) {
        final Uint8List ext = await raf.read(8);
        if (ext.lengthInBytes < 8) break;
        size = ByteData.sublistView(ext).getUint64(0, Endian.big);
        headerLen = 16;
      } else if (size == 0) {
        size = totalLen - pos;
      }
      if (size < headerLen || pos + size > totalLen) break;

      topTypes.add(type);
      if (type == 'ftyp') hasFtyp = true;
      if (type == 'mdat') hasMdat = true;
      if (type == 'moov') {
        hasMoov = true;
        final int bodyLen = size - headerLen;
        // Guard against malformed oversized moov atoms (16 MiB cap).
        if (bodyLen >= 0 && bodyLen <= 16 * 1024 * 1024) {
          moovBodyBytes = await raf.read(bodyLen);
        }
      }
      pos += size;
    }

    return (
      hasFtyp: hasFtyp,
      hasMdat: hasMdat,
      hasMoov: hasMoov,
      topLevelBoxTypes: topTypes,
      moovBodyBytes: moovBodyBytes,
      totalBytes: totalLen,
    );
  } finally {
    await raf.close();
  }
}

String? findExternalCommandOnPath(List<String> names) {
  final String pathEnv = Platform.environment['PATH'] ?? '';
  final String sep = Platform.isWindows ? ';' : ':';
  for (final String dir in pathEnv.split(sep)) {
    final String cleanDir = dir.trim();
    if (cleanDir.isEmpty) continue;
    for (final String name in names) {
      final String candidate = Platform.isWindows
          ? '$cleanDir\\$name.exe'
          : '$cleanDir/$name';
      if (File(candidate).existsSync()) {
        return candidate;
      }
    }
  }
  return null;
}

Future<String> defaultVideoExportDirectoryOnPlatform() async {
  try {
    final Directory docs = await getApplicationDocumentsDirectory();
    final Directory target = Directory(
      '${docs.path}${Platform.pathSeparator}ChessMasteryStudioVideos',
    );
    if (!await target.exists()) {
      await target.create(recursive: true);
    }
    return target.path;
  } catch (_) {
    final Directory fallback = Directory(
      '${Directory.systemTemp.path}${Platform.pathSeparator}ChessMasteryStudioVideos',
    );
    if (!await fallback.exists()) {
      await fallback.create(recursive: true);
    }
    return fallback.path;
  }
}

/// Bounded local `.pgn` text loader (`<= 4 MiB` DoS guard).
Future<String?> readLocalTextFileOnPlatform(String path) async {
  final String trimmed = path.trim();
  if (trimmed.isEmpty) return null;
  final File file = File(trimmed);
  if (!await file.exists()) return null;
  final int len = await file.length();
  if (len > 4 * 1024 * 1024) {
    throw const FormatException('PGN file exceeds 4 MiB import limit.');
  }
  return file.readAsString();
}

Future<String> shareOrDownloadExportOnPlatform({
  required Uint8List? webMp4Bytes,
  required String outputPath,
  String? suggestedFilename,
}) async {
  final File file = File(outputPath);
  if (!await file.exists()) {
    return 'Export file not found on disk: $outputPath';
  }
  final int sizeBytes = await file.length();
  return 'Ready on disk (${(sizeBytes / 1024).toStringAsFixed(1)} KB): $outputPath';
}
