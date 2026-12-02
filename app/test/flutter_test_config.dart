import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Configures strict 0% golden PNG comparison on the reference Windows baseline
/// while allowing tiny cross-OS FreeType/Skia font-rasterization variance
/// (<= 1.5%) on Linux/macOS CI runners.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  final GoldenFileComparator previous = goldenFileComparator;
  if (!Platform.isWindows && previous is LocalFileComparator) {
    goldenFileComparator = _CrossOsGoldenComparator(
      previous.basedir.resolve('_test_file.dart'),
      precisionTolerance: 0.015,
    );
  }
  await testMain();
}

class _CrossOsGoldenComparator extends LocalFileComparator {
  _CrossOsGoldenComparator(
    super.testFile, {
    required double precisionTolerance,
  }) : _precisionTolerance = precisionTolerance;

  final double _precisionTolerance;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final ComparisonResult result = await GoldenFileComparator.compareLists(
      imageBytes,
      await getGoldenBytes(golden),
    );
    final bool passed =
        result.passed || result.diffPercent <= _precisionTolerance;
    if (passed) {
      result.dispose();
      return true;
    }
    final String error = await generateFailureOutput(result, golden, basedir);
    result.dispose();
    throw FlutterError(error);
  }
}
