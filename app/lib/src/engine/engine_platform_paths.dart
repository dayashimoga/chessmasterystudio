import 'engine_platform_paths_native.dart'
    if (dart.library.js_interop) 'engine_platform_paths_web.dart'
    as platform_paths;

/// Cross-platform Stockfish candidate path discovery and permission helper.
class EnginePlatformPaths {
  const EnginePlatformPaths._();

  /// Returns ordered platform-specific binary/directory candidates (Android
  /// `nativeLibraryDir`, app-private `engines/`, desktop executable directory).
  static Future<List<String>> discoverCandidatePaths() =>
      platform_paths.discoverCandidatePaths();

  /// Attempts to mark a user-space Stockfish binary executable (`chmod 0755`)
  /// on Unix/Android targets when needed.
  static Future<bool> ensureExecutable(String path) =>
      platform_paths.ensureExecutable(path);

  /// Returns active Android ABI list (empty outside Android).
  static Future<List<String>> supportedAbis() => platform_paths.supportedAbis();
}
