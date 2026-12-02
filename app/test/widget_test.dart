import 'dart:io';

import 'package:chess_mastery_studio/main.dart';
import 'package:chess_mastery_studio/src/board/vector_piece_painter.dart';
import 'package:chess_mastery_studio/src/bridge/studio_bridge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

String _resolveNativeLibraryPath() {
  final List<String> candidates = <String>[
    if (Platform.isWindows) ...<String>[
      '../target/release/studio_ffi.dll',
      '../target/debug/studio_ffi.dll',
      'target/release/studio_ffi.dll',
      'target/debug/studio_ffi.dll',
    ] else if (Platform.isMacOS) ...<String>[
      '../target/release/libstudio_ffi.dylib',
      '../target/debug/libstudio_ffi.dylib',
    ] else ...<String>[
      '../target/release/libstudio_ffi.so',
      '../target/debug/libstudio_ffi.so',
    ],
  ];

  for (final String path in candidates) {
    if (File(path).existsSync()) {
      return path;
    }
  }
  throw StateError('Compiled studio_ffi shared library not found.');
}

void main() {
  testWidgets('ChessMasteryStudioApp renders live Rust board snapshot', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final StudioBridge bridge = createStudioBridge(
      nativeLibraryPath: _resolveNativeLibraryPath(),
    );

    await tester.pumpWidget(ChessMasteryStudioApp(bridge: bridge));
    await tester.pumpAndSettle();

    expect(find.text('Chess Mastery Studio'), findsOneWidget);
    expect(find.byType(VectorPieceWidget), findsNWidgets(32));
    expect(find.textContaining('White to move'), findsOneWidget);
  });
}
