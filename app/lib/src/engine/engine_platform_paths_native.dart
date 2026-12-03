import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

const MethodChannel _androidEngineChannel = MethodChannel(
  'com.chessmasterystudio.chess_mastery_studio/platform_engine',
);

Future<List<String>> discoverCandidatePaths() async {
  final List<String> candidates = <String>[];
  if (Platform.isAndroid) {
    try {
      final Map<Object?, Object?>? info = await _androidEngineChannel
          .invokeMapMethod<Object?, Object?>('getEnginePaths');
      if (info != null) {
        final String? nativeDir = info['nativeLibraryDir'] as String?;
        final String? engineBinDir = info['engineBinDir'] as String?;
        final String? filesDir = info['filesDir'] as String?;
        if (nativeDir != null && nativeDir.isNotEmpty) {
          candidates.add(p.join(nativeDir, 'libstockfish.so'));
          candidates.add(p.join(nativeDir, 'stockfish'));
          candidates.add(nativeDir);
        }
        if (engineBinDir != null && engineBinDir.isNotEmpty) {
          candidates.add(p.join(engineBinDir, 'stockfish'));
          candidates.add(p.join(engineBinDir, 'libstockfish.so'));
        }
        if (filesDir != null && filesDir.isNotEmpty) {
          candidates.add(p.join(filesDir, 'stockfish'));
        }
      }
    } on MissingPluginException {
      // Headless tests without Android embedding ignore cleanly.
    } catch (_) {}
    candidates.add('/data/local/tmp/stockfish');
    return candidates;
  }

  try {
    final String exeDir = p.dirname(Platform.resolvedExecutable);
    if (Platform.isWindows) {
      candidates.addAll(<String>[
        p.join(exeDir, 'stockfish.exe'),
        p.join(exeDir, 'engines', 'stockfish.exe'),
        p.join(exeDir, 'bin', 'stockfish.exe'),
      ]);
    } else if (Platform.isMacOS) {
      candidates.addAll(<String>[
        p.join(exeDir, 'stockfish'),
        p.normalize(p.join(exeDir, '..', 'Resources', 'stockfish')),
        p.normalize(p.join(exeDir, '..', 'Frameworks', 'stockfish')),
      ]);
    } else if (Platform.isLinux) {
      candidates.addAll(<String>[
        p.join(exeDir, 'stockfish'),
        p.join(exeDir, 'lib', 'libstockfish.so'),
        p.join(exeDir, 'engines', 'stockfish'),
      ]);
    }
  } catch (_) {}

  return candidates;
}

Future<bool> ensureExecutable(String path) async {
  if (path.trim().isEmpty) return false;
  if (Platform.isWindows) {
    return File(path).existsSync();
  }
  if (Platform.isAndroid) {
    try {
      final bool? ok = await _androidEngineChannel.invokeMethod<bool>(
        'ensureExecutable',
        <String, Object?>{'path': path},
      );
      if (ok != null) return ok;
    } on MissingPluginException {
      // Ignore outside Android runtime.
    } catch (_) {}
  }
  try {
    final ProcessResult res = await Process.run('chmod', <String>['0755', path]);
    return res.exitCode == 0;
  } catch (_) {
    return false;
  }
}

Future<List<String>> supportedAbis() async {
  if (!Platform.isAndroid) return const <String>[];
  try {
    final Map<Object?, Object?>? info = await _androidEngineChannel
        .invokeMapMethod<Object?, Object?>('getEnginePaths');
    final Object? raw = info?['supportedAbis'];
    if (raw is List<Object?>) {
      return raw.whereType<String>().toList(growable: false);
    }
  } catch (_) {}
  return const <String>[];
}
