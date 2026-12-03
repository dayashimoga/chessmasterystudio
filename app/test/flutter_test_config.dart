import 'dart:async';

import 'flutter_test_config_stub.dart'
    if (dart.library.io) 'flutter_test_config_io.dart' as platform_cfg;

/// Configures strict 0% golden PNG comparison on the reference Windows baseline
/// while allowing tiny cross-OS FreeType/Skia font-rasterization variance
/// (<= 1.5%) on Linux/macOS CI runners.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  await platform_cfg.configureGoldenComparator();
  await testMain();
}
