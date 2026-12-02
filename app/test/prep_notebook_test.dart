import 'dart:io';

import 'package:chess_mastery_studio/src/bridge/bridge_models.dart';
import 'package:chess_mastery_studio/src/bridge/studio_bridge.dart';
import 'package:chess_mastery_studio/src/openings/prep_notebook_controller.dart';
import 'package:chess_mastery_studio/src/openings/prep_notebook_models.dart';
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

  group('Subphase 9.3 Opponent PGN Prep, Deep Calc & Notebook FFI', () {
    test(
      'analyzes multi-game PGN dossier, verifies multi-branch calc, and validates study notes via chess_core',
      () async {
        final String samplePgn = await bridge.getSampleOpponentPrepPgn();
        expect(samplePgn, contains('Rival, Elena'));

        final OpponentPgnDossierDto dossier = await bridge.analyzeOpponentPgn(
          targetOpponent: 'Rival, Elena',
          multiPgn: samplePgn,
        );
        expect(dossier.totalGames, equals(3));
        expect(dossier.whiteGames, equals(0));
        expect(dossier.blackGames, equals(3));
        expect(dossier.topOpenings, isNotEmpty);
        expect(dossier.prepNotes, isNotEmpty);

        const String startFen =
            'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';
        final DeepCalculationReportDto calc =
            await bridge.verifyDeepCalculation(
          rootFen: startFen,
          branches: const <CalculationBranchInputDto>[
            CalculationBranchInputDto(
              label: 'Scholar Mate',
              moves: <String>['e4', 'e5', 'Bc4', 'Nc6', 'Qh5', 'Nf6', 'Qxf7#'],
            ),
            CalculationBranchInputDto(
              label: 'Illegal Move',
              moves: <String>['e4', 'e4'],
            ),
          ],
        );
        expect(calc.branches.length, equals(2));
        expect(calc.branches[0].valid, isTrue);
        expect(calc.branches[0].endsInCheckmate, isTrue);
        expect(calc.branches[0].depthPlies, equals(7));
        expect(calc.branches[1].valid, isFalse);
        expect(calc.branches[1].errorMessage, isNotNull);

        final StudyNotebookNoteDto validNote = await bridge.validateStudyNote(
          id: 'note_italian_pin',
          title: 'Italian Pin Idea',
          fen: startFen,
          tag: 'Opening',
          body: 'Watch for Ng5 and Qb3 pressure against f7.',
          linePgn: '1. e4 e5 2. Nf3 Nc6 3. Bc4 Bc5',
        );
        expect(validNote.title, equals('Italian Pin Idea'));
        expect(validNote.id, equals('note_italian_pin'));
        expect(validNote.tag, equals('opening'));

        await expectLater(
          bridge.validateStudyNote(
            id: 'bad_fen',
            title: 'Invalid FEN Note',
            fen: 'not-a-valid-fen',
            tag: 'Opening',
            body: 'Should fail validation.',
          ),
          throwsA(isA<BridgeException>()),
        );
      },
    );
  });

  group('Subphase 9.3 StudioShell Prep Studio & Study Notebook UI', () {
    testWidgets(
      'opens Prep Studio, scouts sample dossier, verifies calc tree, and saves/loads Study Notes',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(1366, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final GameSessionController session = GameSessionController(
          bridge: bridge,
        );
        final PrepNotebookController prepCtrl = PrepNotebookController(
          bridge: bridge,
          sessionController: session,
        );

        await tester.runAsync(() async {
          await session.initialize();
        });

        await tester.pumpWidget(
          MaterialApp(
            home: StudioShell(
              bridge: bridge,
              controller: session,
              prepNotebookController: prepCtrl,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Open Prep Studio & Notebook from Board tab
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('open_prep_notebook_button')),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('open_prep_notebook_button')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 80));
        });
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('prep_notebook_panel')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('prep_dossier_summary_card')),
          findsOneWidget,
        );
        expect(
          find.textContaining('Dossier: Rival, Elena (3 games)'),
          findsOneWidget,
        );

        // 2. Load top opening sample game into active session board
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('prep_load_opening_0')),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('prep_load_opening_0')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 60));
        });
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('prep_notebook_panel')),
          findsNothing,
        );
        expect(session.pgnMainlineSan, isNotEmpty);
        expect(session.pgnMainlineSan.first, equals('e4'));

        // 3. Reset session to start FEN & re-open Prep Studio -> Deep Calc tab
        await tester.runAsync(() async {
          await session.initialize();
        });
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('inspector_tab_controls')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('inspector_tab_controls')),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('open_prep_notebook_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('open_prep_notebook_button')),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('prep_tab_calculation')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('prep_tab_calculation')),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const ValueKey<String>('calc_branch_1_moves')),
          'e4 e5 Bc4 Nc6 Qh5 Nf6 Qxf7#',
        );
        await tester.enterText(
          find.byKey(const ValueKey<String>('calc_branch_2_moves')),
          'e4 e4',
        );
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('calc_verify_button')),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('calc_verify_button')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 60));
        });
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('calc_branch_result_0')),
          findsOneWidget,
        );
        expect(find.textContaining('CHECKMATE'), findsOneWidget);
        expect(find.textContaining('ILLEGAL'), findsOneWidget);
        // Active session remains strictly unmutated on starting position
        expect(
          session.snapshot!.fen,
          equals('rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1'),
        );

        // 4. Switch to Study Notebook -> save verified note anchored to after 1. e4 e5, then Load FEN onto board
        const String afterE4E5Fen =
            'rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq e6 0 2';
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('prep_tab_notebook')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('prep_tab_notebook')),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const ValueKey<String>('notebook_title_field')),
          'Open Game Symmetry Check',
        );
        await tester.enterText(
          find.byKey(const ValueKey<String>('notebook_fen_field')),
          afterE4E5Fen,
        );
        await tester.enterText(
          find.byKey(const ValueKey<String>('notebook_body_field')),
          'Remember 2. Nf3 attacks e5 cleanly.',
        );
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('notebook_save_button')),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('notebook_save_button')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 60));
        });
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('notebook_note_card_0')),
          findsOneWidget,
        );
        expect(
          find.text('Open Game Symmetry Check [opening]'),
          findsOneWidget,
        );

        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('notebook_search_field')),
        );
        await tester.enterText(
          find.byKey(const ValueKey<String>('notebook_search_field')),
          'zzz_no_match',
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('notebook_note_card_0')),
          findsNothing,
        );

        await tester.enterText(
          find.byKey(const ValueKey<String>('notebook_search_field')),
          'Symmetry',
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('notebook_note_card_0')),
          findsOneWidget,
        );

        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('notebook_load_fen_0')),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('notebook_load_fen_0')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 60));
        });
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('prep_notebook_panel')),
          findsNothing,
        );
        expect(session.snapshot!.fen, contains('4p3/4P3'));

        await tester.runAsync(() async {
          prepCtrl.dispose();
          session.dispose();
        });
      },
    );
  });
}
