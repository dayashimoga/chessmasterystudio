import 'dart:js_interop';

import 'theme_prefs_store.dart';

@JS('window.localStorage')
external _JsStorage get _localStorage;

@JS()
extension type _JsStorage._(JSObject _) implements JSObject {
  external JSString? getItem(JSString key);
  external void setItem(JSString key, JSString value);
}

ThemePrefsStore createPlatformThemePrefsStore() => WebThemePrefsStore();

/// Browser `localStorage` preference store returning synchronously before Frame 1.
class WebThemePrefsStore implements ThemePrefsStore {
  static const String _storageKey = 'chess_mastery_studio_theme_prefs_v1';

  @override
  Future<String?> loadRawJson() async {
    try {
      final JSString? value = _localStorage.getItem(_storageKey.toJS);
      final String? raw = value?.toDart;
      return (raw == null || raw.trim().isEmpty) ? null : raw;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveRawJson(String json) async {
    saveRawJsonSync(json);
  }

  @override
  void saveRawJsonSync(String json) {
    try {
      _localStorage.setItem(_storageKey.toJS, json.toJS);
    } catch (_) {}
  }
}
