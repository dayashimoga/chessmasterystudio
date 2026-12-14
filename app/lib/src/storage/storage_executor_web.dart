import 'package:drift/drift.dart';
// ignore: deprecated_member_use
import 'package:drift/web.dart';

import 'storage_web_kv_stub.dart'
    if (dart.library.js_interop) 'storage_web_kv_web.dart' as web_kv;

QueryExecutor createPlatformExecutor({
  String? customPath,
  bool inMemory = false,
  bool inBackground = true,
}) {
  return LazyDatabase(() async {
    if (inMemory || !web_kv.hasBrowserSqlJs) {
      // ignore: deprecated_member_use
      return WebDatabase.withStorage(DriftWebStorage.volatile());
    }
    // ignore: deprecated_member_use
    return WebDatabase('chess_mastery_studio_db');
  });
}
