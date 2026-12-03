import 'package:drift/drift.dart';
// Web build currently uses Drift's synchronous WebDatabase backed by browser
// IndexedDB/LocalStorage until Stage 12 release packaging bundles sqlite3.wasm.
// ignore: deprecated_member_use
import 'package:drift/web.dart';

QueryExecutor createPlatformExecutor({
  String? customPath,
  bool inMemory = false,
  bool inBackground = true,
}) {
  if (inMemory) {
    // ignore: deprecated_member_use
    return WebDatabase.withStorage(DriftWebStorage.volatile());
  }
  // ignore: deprecated_member_use
  return WebDatabase('chess_mastery_studio_db');
}
