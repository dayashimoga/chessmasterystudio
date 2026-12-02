import 'dart:io';

import 'package:chess_mastery_studio/src/bridge/studio_bridge.dart';
import 'package:chess_mastery_studio/src/openings/opening_repertoire_controller.dart';
import 'package:chess_mastery_studio/src/openings/repertoire_models.dart';
import 'package:chess_mastery_studio/src/state/game_session_controller.dart';
import 'package:chess_mastery_studio/src/ui/studio_shell.dart';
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
  late StudioBridge bridge;

  setUpAll(() {
    bridge = createStudioBridge(nativeLibraryPath: _resolveNativeLibraryPath());
  });

  group('Subphase 9.1 Opening Repertoire & Transposition FFI', () {
    test('imports PGN, detects Zobrist transpositions, adds moves, and drills deviations', () async {
      final List<OpeningRepertoireDto> builtins =
          await bridge.listBuiltinRepertoires();
      expect(builtins.length, equals(3));

      final OpeningRepertoireDto d4Rep = builtins[2];
      expect(d4Rep.id, equals('rep_white_d4_transposition'));
      expect(d4Rep.transpositionCount, greaterThanOrEqualTo(2));

      // Extend custom PGN repertoire via Rust FFI
      OpeningRepertoireDto custom = await bridge.buildRepertoireFromPgn(
        id: 'rep_italian_test',
        name: 'Italian Test',
        side: RepertoireSideDto.white,
        pgn: '1. e4 e5 2. Nf3 Nc6 *',
      );
      final int tailId = custom.nodes.length - 1;
      custom = await bridge.addRepertoireMove(
        repertoire: custom,
        parentNodeId: tailId,
        moveUci: 'f1c4',
        comment: 'Giuoco Piano bishop',
      );
      expect(custom.nodes.last.moveSan, equals('Bc4'));

      // Drill mode: White at root (0) -> 1. e4 expects auto-reply 1... e5!
      final RepertoireDrillStepResultDto inBook =
          await bridge.evaluateRepertoireDrill(
        repertoire: custom,
        currentNodeId: 0,
        submittedUci: 'e2e4',
      );
      expect(inBook.inBook, isTrue);
      expect(inBook.expectedMove, isTrue);
      expect(inBook.deviationDetected, isFalse);
      expect(inBook.autoReplySan, equals('e5'));

      // Deviation: 1. c4 in an 1. e4 repertoire flags deviation cleanly
      final RepertoireDrillStepResultDto deviation =
          await bridge.evaluateRepertoireDrill(
        repertoire: custom,
        currentNodeId: 0,
        submittedUci: 'c2c4',
      );
      expect(deviation.inBook, isFalse);
      expect(deviation.expectedMove, isFalse);
      expect(deviation.deviationDetected, isTrue);
      expect(deviation.expectedMovesSan, contains('e4'));
    });

    testWidgets(
      'StudioShell Opening Repertoire Studio browses transpositions, builds custom PGN, and drills deviations on board',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1400, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        late GameSessionController session;
        late OpeningRepertoireController repCtrl;

        await tester.runAsync(() async {
          session = GameSessionController(bridge: bridge);
          await session.initialize();
          repCtrl = OpeningRepertoireController(bridge: bridge);
          await repCtrl.ensureLoaded();
        });

        await tester.pumpWidget(
          MaterialApp(
            home: StudioShell(
              bridge: bridge,
              controller: session,
              repertoireController: repCtrl,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Open Opening Repertoire Studio from Board controls tab
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('open_repertoires_button')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('open_repertoires_button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('opening_repertoire_panel')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('repertoire_meta_label')),
          findsOneWidget,
        );

        // 2. Switch to White 1. d4 Transposition repertoire and inspect transposition node
        await tester.runAsync(() async {
          await repCtrl.selectRepertoire(2);
        });
        await tester.pumpAndSettle();
        final RepertoireMoveNodeDto transNode = repCtrl.activeRepertoire!.nodes
            .firstWhere((RepertoireMoveNodeDto n) => n.transpositionNodeIds.isNotEmpty);
        await tester.runAsync(() async {
          await repCtrl.jumpToNode(transNode.nodeId);
        });
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('repertoire_transposition_badge')),
          findsOneWidget,
        );

        // 3. Switch back to 1. e4 Ruy Lopez & enter Drill Mode
        await tester.runAsync(() async {
          await repCtrl.selectRepertoire(0);
          await repCtrl.startDrillMode();
        });
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('repertoire_drill_stats_banner')),
          findsOneWidget,
        );

        // Play off-book deviation 1. d4 on the board -> flags Deviation!
        await tester.runAsync(() async {
          await repCtrl.handleBoardMove('d2', 'd4');
        });
        await tester.pumpAndSettle();
        expect(find.textContaining('Deviation!'), findsOneWidget);
        expect(find.textContaining('Deviations: 1'), findsOneWidget);

        // Play prepared 1. e4 -> auto-replies 1... e5!
        await tester.runAsync(() async {
          await repCtrl.handleBoardMove('e2', 'e4');
        });
        await tester.pumpAndSettle();
        expect(find.textContaining('Book hits: 1/2'), findsOneWidget);
        expect(find.textContaining('opponent replies e5'), findsOneWidget);

        // 4. Import Custom PGN Repertoire cleanly
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('repertoire_import_expander')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('repertoire_import_expander')),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const ValueKey<String>('repertoire_import_name')),
          'London Test',
        );
        await tester.enterText(
          find.byKey(const ValueKey<String>('repertoire_import_pgn')),
          '1. d4 d5 2. Bf4 *',
        );
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('repertoire_import_submit')),
        );
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('repertoire_import_submit')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 30));
        });
        await tester.pumpAndSettle();
        expect(find.textContaining('Imported "London Test"'), findsOneWidget);

        // Close cleanly back to Board controls
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('repertoire_close_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('repertoire_close_button')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('opening_repertoire_panel')),
          findsNothing,
        );

        await tester.runAsync(() async {
          repCtrl.dispose();
          session.dispose();
        });
      },
    );
  });
}
