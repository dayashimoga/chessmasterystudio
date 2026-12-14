import 'dart:io';

import 'package:path_provider/path_provider.dart';

Future<String> saveOrDownloadTextArtifact({
  required String fileName,
  required String mimeType,
  required String contents,
  String? customDirectory,
}) async {
  final Directory baseDir;
  if (customDirectory != null && customDirectory.trim().isNotEmpty) {
    baseDir = Directory(customDirectory.trim());
  } else {
    final Directory docs = await getApplicationDocumentsDirectory();
    baseDir = Directory('${docs.path}${Platform.pathSeparator}ChessMasteryStudio${Platform.pathSeparator}certificates');
  }
  if (!baseDir.existsSync()) {
    await baseDir.create(recursive: true);
  }
  final String sep = Platform.pathSeparator;
  final File file = File('${baseDir.path}$sep$fileName');
  await file.writeAsString(contents, flush: true);
  return 'Saved certificate to ${file.path}';
}
