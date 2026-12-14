import 'theme_prefs_store_native.dart'
    if (dart.library.js_interop) 'theme_prefs_store_web.dart' as platform_store;

/// Lightweight pre-first-frame key-value persistence backend for saved theme
/// and workspace display preferences (`P0 — Theme`).
abstract class ThemePrefsStore {
  /// Reads previously saved raw JSON preferences string (null when unset).
  Future<String?> loadRawJson();

  /// Persists raw JSON preferences string atomically so force-stops never
  /// corrupt or lose user theme state.
  Future<void> saveRawJson(String json);

  /// Synchronous write helper when the underlying platform supports atomic disk
  /// / localStorage flush on user tap.
  void saveRawJsonSync(String json);

  static ThemePrefsStore createPlatformDefault() =>
      platform_store.createPlatformThemePrefsStore();
}
