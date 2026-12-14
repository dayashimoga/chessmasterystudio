import 'dart:io';

import 'package:chess_mastery_studio/src/adaptive/adaptive_models.dart';
import 'package:chess_mastery_studio/src/adaptive/adaptive_training_controller.dart';
import 'package:chess_mastery_studio/src/bridge/studio_bridge.dart';
import 'package:chess_mastery_studio/src/onboarding/onboarding_models.dart';
import 'package:chess_mastery_studio/src/openings/opening_repertoire_panel.dart';
import 'package:chess_mastery_studio/src/review/review_models.dart';
import 'package:chess_mastery_studio/src/state/game_session_controller.dart';
import 'package:chess_mastery_studio/src/storage/studio_database.dart';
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
  TestWidgetsFlutterBinding.ensureInitialized();
  late StudioBridge bridge;

  setUpAll(() {
    bridge = createStudioBridge(nativeLibraryPath: _resolveNativeLibraryPath());
  });

  group('Subphase 9.1.1 Onboarding Wizard, Prep-to-Repertoire & Prep-to-FSRS Pipeline', () {
    testWidgets(
      'auto-shows 3-step onboarding on first launch, persists completion in SQLite across restart, and re-opens via Workspace Hub',
      (WidgetTester tester) async {
        final Directory tempDir =
            Directory.systemTemp.createTempSync('cms_onboard_911_');
        final String dbPath =
            '${tempDir.path}${Platform.pathSeparator}onboarding_911.sqlite';
        StudioDatabase db1 = StudioDatabase.openFile(dbPath);
        StudioDatabase? db2;
        addTearDown(() async {
          await db1.close();
          await db2?.close();
          if (tempDir.existsSync()) {
            tempDir.deleteSync(recursive: true);
          }
        });

        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final GameSessionController session1 = GameSessionController(bridge: bridge);
        await session1.initialize();

        await tester.pumpWidget(
          MaterialApp(
            home: StudioShell(
              bridge: bridge,
              controller: session1,
              database: db1,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // First run auto-presents Step 1 of 3.
        expect(
          find.byKey(const ValueKey<String>('onboarding_wizard_card')),
          findsOneWidget,
        );
        expect(find.textContaining('Step 1 of 3'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey<String>('onboarding_skill_advanced')),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey<String>('onboarding_next_button')),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('Step 2 of 3'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey<String>('onboarding_board_colorblindSafe')),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey<String>('onboarding_next_button')),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('Step 3 of 3'), findsOneWidget);

        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('onboarding_save_stay_button')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 120));
        });
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('onboarding_wizard_card')),
          findsNothing,
        );
        final OnboardingStateDto saved = await tester.runAsync(
          () => db1.loadOnboardingState(),
        ) as OnboardingStateDto;
        expect(saved.completed, isTrue);
        expect(saved.skillLevel, equals(OnboardingSkillLevel.advanced));

        // Simulate cold restart with fresh SQLite handle -> returning user NOT interrupted!
        await tester.runAsync(() async {
          await db1.close();
          db2 = StudioDatabase.openFile(dbPath);
        });
        session1.dispose();

        final GameSessionController session2 = GameSessionController(bridge: bridge);
        await tester.runAsync(() => session2.initialize());

        await tester.pumpWidget(
          MaterialApp(
            home: StudioShell(
              bridge: bridge,
              controller: session2,
              database: db2,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('onboarding_wizard_card')),
          findsNothing,
        );

        // User can intentionally re-open Onboarding anytime via Workspace Hub.
        await tester.tap(
          find.byKey(const ValueKey<String>('open_workspace_hub_appbar_button')),
        );
        await tester.pumpAndSettle();
        final Finder reopenBtn =
            find.byKey(const ValueKey<String>('open_onboarding_button'));
        await tester.ensureVisible(reopenBtn);
        await tester.tap(reopenBtn);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('onboarding_wizard_card')),
          findsOneWidget,
        );

        session2.dispose();
      },
    );

    testWidgets(
      'exports Opponent Prep openings to Repertoire and persisted FSRS drills, and turns post-game blunders into playable FSRS cards',
      (WidgetTester tester) async {
        final Directory tempDir =
            Directory.systemTemp.createTempSync('cms_prep_fsrs_911_');
        final String dbPath =
            '${tempDir.path}${Platform.pathSeparator}prep_fsrs_911.sqlite';
        final StudioDatabase db = StudioDatabase.openFile(dbPath);
        addTearDown(() async {
          await db.close();
          if (tempDir.existsSync()) {
            tempDir.deleteSync(recursive: true);
          }
        });

        // Mark onboarding complete so returning workflow starts directly cleanly.
        await db.saveOnboardingState(
          const OnboardingStateDto(
            completed: true,
            skillLevel: OnboardingSkillLevel.advanced,
          ),
        );

        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final GameSessionController session = GameSessionController(bridge: bridge);
        await session.initialize();

        final AdaptiveTrainingController adaptive = AdaptiveTrainingController(
          bridge: bridge,
          sessionController: session,
          database: db,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: StudioShell(
              bridge: bridge,
              controller: session,
              adaptiveController: adaptive,
              database: db,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Open Prep Studio & Notebook -> Sample Dossier loads Rival, Elena openings.
        await tester.tap(
          find.byKey(const ValueKey<String>('open_workspace_hub_appbar_button')),
        );
        await tester.pumpAndSettle();
        final Finder openPrepBtn =
            find.byKey(const ValueKey<String>('open_prep_notebook_button'));
        await tester.ensureVisible(openPrepBtn);
        await tester.runAsync(() async {
          await tester.tap(openPrepBtn);
          await Future<void>.delayed(const Duration(milliseconds: 120));
        });
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('prep_dossier_summary_card')),
          findsOneWidget,
        );

        // 2. Export first opening directly to FSRS Drills (strictly via chess_core parsePgn + validatePositionFen).
        final Finder exportSingleFsrs =
            find.byKey(const ValueKey<String>('prep_export_fsrs_0'));
        await tester.ensureVisible(exportSingleFsrs);
        await tester.runAsync(() async {
          await tester.tap(exportSingleFsrs);
          await Future<void>.delayed(const Duration(milliseconds: 150));
        });
        await tester.pumpAndSettle();

        final bool hasPrepCard = adaptive.cards.any(
          (FsrsCardStateDto c) =>
              c.cardId.startsWith('prep:') && c.topicTag == 'opponent_prep',
        );
        expect(hasPrepCard, isTrue);
        final FsrsCardStateDto prepCard = adaptive.cards.firstWhere(
          (FsrsCardStateDto c) => c.cardId.startsWith('prep:'),
        );
        expect(adaptive.specForCard(prepCard.cardId), isNotNull);

        // Launch custom prep drill onto live session board.
        await tester.runAsync(
          () => adaptive.loadCardPositionToBoard(prepCard.cardId),
        );
        expect(session.snapshot?.fen, isNotEmpty);

        // 3. Send opening to Opening Repertoire Manager.
        final Finder sendRepBtn =
            find.byKey(const ValueKey<String>('prep_send_repertoire_0'));
        await tester.ensureVisible(sendRepBtn);
        await tester.runAsync(() async {
          await tester.tap(sendRepBtn);
          await Future<void>.delayed(const Duration(milliseconds: 150));
        });
        await tester.pumpAndSettle();

        // Opening Repertoire panel opens cleanly with imported prep repertoire.
        expect(
          find.byType(OpeningRepertoirePanel),
          findsOneWidget,
        );
        expect(find.textContaining('Prep (Rival, Elena)'), findsWidgets);

        // 4. Verify blunder deck creation from Post-Game Review + restart persistence.
        const ReviewedPlySummaryDto blunderPly = ReviewedPlySummaryDto(
          ply: 4,
          nodeId: 4,
          parentNodeId: 3,
          moveSan: 'Qh5',
          moveUci: 'd1h5',
          sideToMove: 'white',
          fenBefore:
              'rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2',
          fenAfter:
              'rnbqkbnr/pppp1ppp/8/4p2Q/4P3/8/PPPP1PPP/RNB1KBNR b KQkq - 1 2',
          classification: ReviewedMoveClassificationDto.blunder,
          specialTag: ReviewedSpecialTagDto.none,
          engineGrounded: true,
          winPctBefore: 54.0,
          winPctAfter: 29.0,
          winPctLoss: 25.0,
          moveAccuracyPct: 45.0,
          bestMoveSan: 'Nf3',
          bestMoveUci: 'g1f3',
          criticalMoment: true,
          criticalReason: 'Blunder',
        );
        const PostGameReviewReportDto reviewWithBlunder =
            PostGameReviewReportDto(
          provenanceTag: 'engine_grounded',
          engineName: 'Stockfish',
          plies: <ReviewedPlySummaryDto>[blunderPly],
          criticalMoments: <ReviewedPlySummaryDto>[blunderPly],
          white: SideReviewStatsDto(
            moveCount: 1,
            accuracyPct: 45.0,
            bestCount: 0,
            excellentCount: 0,
            goodCount: 0,
            inaccuracyCount: 0,
            mistakeCount: 0,
            blunderCount: 1,
            unreviewedCount: 0,
            missedWinCount: 0,
            missedDefenseCount: 0,
          ),
          black: SideReviewStatsDto(
            moveCount: 0,
            accuracyPct: null,
            bestCount: 0,
            excellentCount: 0,
            goodCount: 0,
            inaccuracyCount: 0,
            mistakeCount: 0,
            blunderCount: 0,
            unreviewedCount: 0,
            missedWinCount: 0,
            missedDefenseCount: 0,
          ),
          mistakeDna: <MistakeDnaPatternDto>[],
          summary: 'Test blunder review',
        );
        await tester.runAsync(
          () => adaptive.ingestPostGameReview(reviewWithBlunder),
        );
        expect(adaptive.specForCard('review:ply_4'), isNotNull);

        // Fresh AdaptiveTrainingController against same SQLite restores custom Prep & Blunder cards!
        final AdaptiveTrainingController reloadedAdaptive =
            AdaptiveTrainingController(
          bridge: bridge,
          sessionController: session,
          database: db,
        );
        await tester.runAsync(() => reloadedAdaptive.ensureInitialized());
        expect(reloadedAdaptive.specForCard(prepCard.cardId), isNotNull);
        expect(reloadedAdaptive.specForCard('review:ply_4'), isNotNull);

        reloadedAdaptive.dispose();
        adaptive.dispose();
        session.dispose();
      },
    );
  });
}
