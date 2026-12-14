import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'theme_prefs_store.dart';

ThemePrefsStore createPlatformThemePrefsStore({Directory? customDirectory}) =>
    NativeFileThemePrefsStore(customDirectory: customDirectory);

/// Atomic file-backed preference store stored in OS application support dir
/// (`theme_prefs_v1.json`) for sub-millisecond boot hydration across restarts
/// and Android force-stops.
class NativeFileThemePrefsStore implements ThemePrefsStore {
  NativeFileThemePrefsStore({Directory? customDirectory})
      : _customDirectory = customDirectory;

  final Directory? _customDirectory;
  File? _cachedFile;
  Future<void> _writeChain = Future<void>.value();

  Future<File> _resolveFile() async {
    if (_cachedFile != null) return _cachedFile!;
    final Directory dir =
        _customDirectory ?? await getApplicationSupportDirectory();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _cachedFile = File(p.join(dir.path, 'chess_mastery_theme_prefs_v1.json'));
    return _cachedFile!;
  }

  @override
  Future<String?> loadRawJson() async {
    try {
      final File file = await _resolveFile();
      if (!await file.exists()) return null;
      final String text = await file.readAsString();
      return text.trim().isEmpty ? null : text;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveRawJson(String json) {
    final Future<void> next = _writeChain.then((_) async {
      final File file = await _resolveFile();
      await _atomicWrite(file, json);
    });
    _writeChain = next.catchError((_) {});
    return next;
  }

  @override
  void saveRawJsonSync(String json) {
    _cachedFile ??= _customDirectory == null
        ? null
        : File(
            p.join(_customDirectory.path, 'chess_mastery_theme_prefs_v1.json'),
          );
    final File? cached = _cachedFile;
    if (cached != null) {
      try {
        _atomicWriteSync(cached, json);
      } catch (_) {}
    }
  }

  static Future<void> _atomicWrite(File target, String content) async {
    final Directory parent = target.parent;
    if (!await parent.exists()) {
      await parent.create(recursive: true);
    }
    final File tmp = File('${target.path}.tmp');
    await tmp.writeAsString(content, flush: true);
    if (await target.exists()) {
      try {
        await tmp.rename(target.path);
        return;
      } catch (_) {
        await target.writeAsString(content, flush: true);
        if (await tmp.exists()) {
          await tmp.delete();
        }
        return;
      }
    }
    await tmp.rename(target.path);
  }

  static void _atomicWriteSync(File target, String content) {
    final Directory parent = target.parent;
    if (!parent.existsSync()) {
      parent.createSync(recursive: true);
    }
    final File tmp = File('${target.path}.tmp');
    tmp.writeAsStringSync(content, flush: true);
    try {
      tmp.renameSync(target.path);
    } catch (_) {
      target.writeAsStringSync(content, flush: true);
      if (tmp.existsSync()) {
        tmp.deleteSync();
      }
    }
  }
}
