import 'dart:io';

import 'package:chess_mastery_studio/src/bridge/studio_bridge.dart';
import 'package:chess_mastery_studio/src/openings/master_games_controller.dart';
import 'package:chess_mastery_studio/src/openings/master_games_models.dart';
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

  group('Subphase 9.2 Master Games Archive & Tablebase FFI', () {
    test(
      'lists/filters annotated classics, enforces FIDE proof offline, and parses verified Syzygy JSON',
      () async {
        final List<MasterGameEntryDto> all = await bridge.listMasterGames();
        expect(all.length, equals(3));
        expect(all.first.id, equals('morphy_opera_1858'));

        final List<MasterGameEntryDto> endgames = await bridge.listMasterGames(
          theme: 'endgame',
        );
        expect(endgames.length, equals(1));
        expect(endgames.first.id, equals('lucena_rook_masterpiece'));

        // FIDE-proven insufficient material: K+N vs K
        final EndgameTablebaseReportDto fideDraw = await bridge
            .inspectTablebasePosition('4k3/8/8/8/8/8/4N3/4K3 w - - 0 1');
        expect(fideDraw.provenanceTag, equals('fide_rules_proven'));
        expect(fideDraw.fideProvenTerminal, isTrue);
        expect(fideDraw.category, equals('draw'));

        // Ongoing 5-man Lucena offline -> strictly tablebase_unavailable
        const String lucenaFen = '3K4/3P4/5k2/8/8/8/1R6/3r4 w - - 0 1';
        final EndgameTablebaseReportDto offline =
            await bridge.inspectTablebasePosition(lucenaFen);
        expect(offline.totalPieces, equals(5));
        expect(offline.eligible7ManSyzygy, isTrue);
        expect(offline.provenanceTag, equals('tablebase_unavailable'));
        expect(offline.category, isNull);

        // Parse Syzygy payload -> filters illegal moves cleanly
        const String mockSyzygy =
            '{"category":"win","dtz":21,"dtm":25,"moves":[{"uci":"b2f2","san":"Rf2+","category":"loss","dtz":-20,"dtm":-24},{"uci":"a1h8","san":"FakeMove","category":"win","dtz":1,"dtm":1}]}';
        final EndgameTablebaseReportDto verified =
            await bridge.parseTablebaseResponse(
          fen: lucenaFen,
          rawJson: mockSyzygy,
        );
        expect(verified.provenanceTag, equals('syzygy_tablebase_verified'));
        expect(verified.category, equals('win'));
        expect(verified.dtz, equals(21));
        expect(verified.topMoves.length, equals(1));
        expect(verified.topMoves.first.san, equals('Rf2+'));
      },
    );

    testWidgets(
      'StudioShell Master Games filters classics, steps annotations, probes honest/Syzygy tablebase, and loads into session',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1400, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        late GameSessionController session;
        late MasterGamesController masterCtrl;
        Uri? lastSyzygyUri;

        await tester.runAsync(() async {
          session = GameSessionController(bridge: bridge);
          await session.initialize();
          masterCtrl = MasterGamesController(
            bridge: bridge,
            sessionController: session,
            customHttpGet: (Uri endpoint) async {
              lastSyzygyUri = endpoint;
              return '{"category":"win","dtz":21,"dtm":25,"moves":[{"uci":"b2f2","san":"Rf2+","category":"loss","dtz":-20,"dtm":-24}]}';
            },
          );
          await masterCtrl.ensureLoaded();
        });

        await tester.pumpWidget(
          MaterialApp(
            home: StudioShell(
              bridge: bridge,
              controller: session,
              masterGamesController: masterCtrl,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Open Master Games & Tablebase from Board controls
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('open_master_games_button')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('open_master_games_button')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('master_games_panel')),
          findsOneWidget,
        );
        expect(find.textContaining('Morphy'), findsWidgets);

        // 2. Filter by Endgame theme -> Lucena Rook Endgame appears & steps annotations
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('master_theme_endgame')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 30));
        });
        await tester.pumpAndSettle();
        expect(find.textContaining('Lucena'), findsWidgets);

        // 3. Offline tablebase probe -> strictly tablebase_unavailable (zero fabrication!)
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('tablebase_probe_button')),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('tablebase_probe_button')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 30));
        });
        await tester.pumpAndSettle();
        expect(find.text('Provenance: tablebase_unavailable'), findsOneWidget);
        expect(lastSyzygyUri, isNull);

        // 4. Enable opt-in Online Syzygy probe & re-probe
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('tablebase_online_switch')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('tablebase_online_switch')),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('tablebase_probe_button')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 30));
        });
        await tester.pumpAndSettle();
        expect(lastSyzygyUri?.host, equals('tablebase.lichess.ovh'));
        expect(
          find.text('Provenance: syzygy_tablebase_verified'),
          findsOneWidget,
        );
        expect(find.textContaining('DTZ 21'), findsWidgets);

        // 5. Step Next & Load Game directly into Analysis Studio session
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('master_step_next_button')),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('master_step_next_button')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 20));
        });
        await tester.pumpAndSettle();
        expect(find.textContaining('1. Rf2+'), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('master_load_into_session_button')),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('master_load_into_session_button')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 30));
        });
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('master_games_panel')),
          findsNothing,
        );
        expect(session.pgnMainlineSan, contains('Rf2+'));

        await tester.runAsync(() async {
          masterCtrl.dispose();
          session.dispose();
        });
      },
    );
  });
}
