import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

QueryExecutor createPlatformExecutor({
  String? customPath,
  bool inMemory = false,
}) {
  if (inMemory) {
    return NativeDatabase.memory();
  }
  return LazyDatabase(() async {
    final String dbPath;
    if (customPath != null && customPath.trim().isNotEmpty) {
      dbPath = customPath.trim();
    } else {
      final Directory dir = await getApplicationSupportDirectory();
      dbPath = p.join(dir.path, 'chess_mastery_studio.sqlite');
    }
    return NativeDatabase.createInBackground(File(dbPath));
  });
}
