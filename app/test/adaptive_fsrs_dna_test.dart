import 'dart:io';

import 'package:chess_mastery_studio/src/adaptive/adaptive_models.dart';
import 'package:chess_mastery_studio/src/adaptive/adaptive_training_controller.dart';
import 'package:chess_mastery_studio/src/bridge/bridge_models.dart';
import 'package:chess_mastery_studio/src/bridge/studio_bridge.dart';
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
  late StudioBridge bridge;

  setUpAll(() {
    bridge = createStudioBridge(nativeLibraryPath: _resolveNativeLibraryPath());
  });

  group('Subphase 10.1 FSRS Scheduler, Mistake DNA Profiler & Adaptive Queue FFI',
      () {
    test(
      'schedules FSRS intervals deterministically, aggregates Mistake DNA, and prioritizes due queue',
      () async {
        final FsrsCardStateDto freshCard = FsrsCardStateDto.fresh(
          cardId: 'tactic:pin_01',
          topicTag: 'pin',
          dueDay: 10,
        );

        final FsrsReviewOutcomeDto firstGood = await bridge.scheduleFsrsReview(
          card: freshCard,
          rating: FsrsRatingDto.good,
          reviewDay: 10,
        );
        expect(firstGood.updatedCard.reps, equals(1));
        expect(firstGood.updatedCard.lapses, equals(0));
        expect(firstGood.intervalDays, greaterThanOrEqualTo(1));
        expect(firstGood.nextDueDay, equals(10 + firstGood.intervalDays));

        final FsrsReviewOutcomeDto secondEasy = await bridge.scheduleFsrsReview(
          card: firstGood.updatedCard,
          rating: FsrsRatingDto.easy,
          reviewDay: firstGood.nextDueDay,
        );
        expect(secondEasy.updatedCard.reps, equals(2));
        expect(
          secondEasy.updatedCard.stability,
          greaterThan(firstGood.updatedCard.stability),
        );
        expect(
          secondEasy.updatedCard.difficulty,
          lessThan(firstGood.updatedCard.difficulty),
        );
        expect(secondEasy.intervalDays, greaterThan(firstGood.intervalDays));

        // Relapse with Again reduces stability, increments lapses, and resets to short interval = 1
        final FsrsReviewOutcomeDto lapse = await bridge.scheduleFsrsReview(
          card: secondEasy.updatedCard,
          rating: FsrsRatingDto.again,
          reviewDay: secondEasy.nextDueDay + 3,
        );
        expect(lapse.updatedCard.lapses, equals(1));
        expect(
          lapse.updatedCard.stability,
          lessThan(secondEasy.updatedCard.stability),
        );
        expect(lapse.intervalDays, equals(1));

        // Blank card_id cleanly rejects via BridgeException
        await expectLater(
          bridge.scheduleFsrsReview(
            card: FsrsCardStateDto.fresh(
              cardId: '   ',
              topicTag: 'pin',
              dueDay: 10,
            ),
            rating: FsrsRatingDto.good,
            reviewDay: 10,
          ),
          throwsA(isA<BridgeException>()),
        );

        // Mistake DNA profiler ranks 'pin' errors above clean 'endgame' drills
        final MistakeDnaProfileDto profile = await bridge.analyzeMistakeDna(
          events: const <StudyTelemetryEventDto>[
            StudyTelemetryEventDto(
              eventId: 'ev_1',
              phase: GamePhaseBucketDto.middlegame,
              motif: 'pin',
              correct: false,
              severityWinLossPct: 24.0,
              solveTimeMs: 18500,
              hintsUsed: 1,
              recordedDay: 11,
            ),
            StudyTelemetryEventDto(
              eventId: 'ev_2',
              phase: GamePhaseBucketDto.middlegame,
              motif: 'pin',
              correct: false,
              severityWinLossPct: 14.0,
              solveTimeMs: 15000,
              hintsUsed: 0,
              recordedDay: 12,
            ),
            StudyTelemetryEventDto(
              eventId: 'ev_3',
              phase: GamePhaseBucketDto.endgame,
              motif: 'fork',
              correct: true,
              severityWinLossPct: 0.0,
              solveTimeMs: 3100,
              hintsUsed: 0,
              recordedDay: 12,
            ),
          ],
        );
        expect(profile.totalEvents, equals(3));
        expect(profile.dominantWeaknessMotif, equals('pin'));
        expect(
          profile.dominantWeaknessPhase,
          equals(GamePhaseBucketDto.middlegame),
        );
        expect(profile.topWeaknesses.length, equals(2));
        expect(
          profile.topWeaknesses.first.weaknessScore,
          greaterThan(profile.topWeaknesses.last.weaknessScore),
        );

        // Adaptive queue ranks weak due 'pin' card ahead of far-future strong 'fork' card
        const FsrsCardStateDto futureFork = FsrsCardStateDto(
          cardId: 'tactic:fork_02',
          topicTag: 'fork',
          stability: 14.0,
          difficulty: 3.2,
          reps: 3,
          lapses: 0,
          elapsedDays: 2.0,
          scheduledDays: 14,
          dueDay: 40,
          lastReviewDay: 12,
          lastRating: FsrsRatingDto.easy,
        );
        final List<AdaptiveQueueItemDto> ranked =
            await bridge.rankAdaptiveQueue(
          cards: <FsrsCardStateDto>[futureFork, lapse.updatedCard],
          profile: profile,
          currentDay: lapse.nextDueDay + 4,
          maxItems: 10,
        );
        expect(ranked.length, equals(2));
        expect(ranked.first.cardId, equals('tactic:pin_01'));
        expect(ranked.first.dnaBoost, greaterThan(ranked.last.dnaBoost));
        expect(
          ranked.first.priorityScore,
          greaterThan(ranked.last.priorityScore),
        );
      },
    );
  });

  group('Subphase 10.2 StudioShell Adaptive Training Queue & Analytics Dashboard',
      () {
    testWidgets(
      'opens Adaptive Dashboard, rates FSRS cards, advances days, loads card FEN, and views Mistake DNA charts',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(1366, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final GameSessionController session = GameSessionController(
          bridge: bridge,
        );
        final AdaptiveTrainingController adaptive = AdaptiveTrainingController(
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
              adaptiveController: adaptive,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Open Adaptive Queue & Analytics Dashboard
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('open_adaptive_dashboard_button')),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(
              const ValueKey<String>('open_adaptive_dashboard_button'),
            ),
          );
          await Future<void>.delayed(const Duration(milliseconds: 80));
        });
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('adaptive_analytics_panel')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('adaptive_queue_card_0')),
          findsOneWidget,
        );
        expect(adaptive.queue.first.cardId, equals('tactic:pin_01'));
        expect(adaptive.telemetryEvents.length, equals(5));

        // 2. Rate top card 'Easy' -> FSRS schedules future review, logs telemetry, re-ranks queue
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('fsrs_rate_easy_0')),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('fsrs_rate_easy_0')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 60));
        });
        await tester.pumpAndSettle();

        expect(adaptive.telemetryEvents.length, equals(6));
        expect(adaptive.cardById('tactic:pin_01')!.reps, equals(3));
        expect(adaptive.queue.first.cardId, isNot(equals('tactic:pin_01')));

        // 3. Advance Day -> Day 13
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('adaptive_advance_day_button')),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('adaptive_advance_day_button')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 60));
        });
        await tester.pumpAndSettle();
        expect(adaptive.currentDay, equals(13));
        expect(find.text('Day 13 (+1d)'), findsOneWidget);

        // 4. Load top card FEN onto active session board
        final String expectedTopFen =
            adaptive.specForCard(adaptive.queue.first.cardId)!.fen;
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('adaptive_load_card_0')),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('adaptive_load_card_0')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 60));
        });
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('adaptive_analytics_panel')),
          findsNothing,
        );
        expect(session.snapshot!.fen, equals(expectedTopFen));

        // 5. Re-open & view Mistake DNA & Progress Analytics tab
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('open_adaptive_dashboard_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('open_adaptive_dashboard_button')),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('adaptive_tab_analytics')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('adaptive_tab_analytics')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('adaptive_dna_summary_card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('adaptive_phase_bar_middlegame')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('adaptive_weakness_row_0')),
          findsOneWidget,
        );

        // 6. Verify Post-Game Review ingestion feeds live Mistake DNA telemetry
        await tester.runAsync(() async {
          await adaptive.ingestPostGameReview(
            const PostGameReviewReportDto(
              provenanceTag: 'engine_grounded',
              engineName: 'Stockfish 17',
              white: SideReviewStatsDto(
                moveCount: 1,
                bestCount: 0,
                excellentCount: 0,
                goodCount: 0,
                inaccuracyCount: 0,
                mistakeCount: 0,
                blunderCount: 1,
                unreviewedCount: 0,
                missedWinCount: 1,
                missedDefenseCount: 0,
              ),
              black: SideReviewStatsDto(
                moveCount: 0,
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
              plies: <ReviewedPlySummaryDto>[
                ReviewedPlySummaryDto(
                  ply: 24,
                  nodeId: 24,
                  parentNodeId: 23,
                  moveSan: 'Qh5??',
                  moveUci: 'd1h5',
                  sideToMove: 'white',
                  fenBefore:
                      'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
                  fenAfter:
                      'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
                  classification: ReviewedMoveClassificationDto.blunder,
                  specialTag: ReviewedSpecialTagDto.missedWin,
                  engineGrounded: true,
                  winPctLoss: 32.0,
                  criticalMoment: true,
                ),
              ],
              criticalMoments: <ReviewedPlySummaryDto>[],
              mistakeDna: <MistakeDnaPatternDto>[],
              summary: '1 blunder detected.',
            ),
          );
        });
        expect(adaptive.telemetryEvents.length, equals(7));
        expect(
          adaptive.profile!.topWeaknesses.any(
            (MistakeDnaAxisStatsDto w) => w.axisKey == 'missed_win',
          ),
          isTrue,
        );

        await tester.runAsync(() async {
          adaptive.dispose();
          session.dispose();
        });
      },
    );

    testWidgets(
      'FSRS intervals, Mistake DNA telemetry, day epoch, and completed curriculum DAG modules survive real SQLite restart',
      (WidgetTester tester) async {
        final Directory tmpDir = Directory.systemTemp.createTempSync(
          'cms_subphase_6_1_1_',
        );
        addTearDown(() {
          if (tmpDir.existsSync()) {
            tmpDir.deleteSync(recursive: true);
          }
        });
        final String dbPath = '${tmpDir.path}/adaptive_restart.db';

        late int expectedDueDay;
        late double expectedStability;

        // Session 1: seed, rate FSRS card, advance day, and record completed curriculum module
        await tester.runAsync(() async {
          final StudioDatabase db1 = StudioDatabase.openFile(dbPath);
          final AdaptiveTrainingController ctrl1 = AdaptiveTrainingController(
            bridge: bridge,
            database: db1,
          );
          await ctrl1.ensureInitialized();
          expect(ctrl1.currentDay, equals(12));

          final FsrsReviewOutcomeDto? outcome = await ctrl1.submitCardReview(
            'tactic:pin_01',
            FsrsRatingDto.easy,
          );
          expect(outcome, isNotNull);
          expectedDueDay = outcome!.nextDueDay;
          expectedStability = outcome.updatedCard.stability;

          await ctrl1.advanceDay(1);
          await db1.saveCompletedModuleIds(const <String>['t1_movement_01']);

          ctrl1.dispose();
          await db1.close();
        });

        // Session 2 (simulated cold app restart on same SQLite file)
        await tester.runAsync(() async {
          final StudioDatabase db2 = StudioDatabase.openFile(dbPath);
          final AdaptiveTrainingController ctrl2 = AdaptiveTrainingController(
            bridge: bridge,
            database: db2,
          );
          await ctrl2.ensureInitialized();

          expect(ctrl2.currentDay, equals(13));
          final FsrsCardStateDto? reloadedCard = ctrl2.cardById('tactic:pin_01');
          expect(reloadedCard, isNotNull);
          expect(reloadedCard!.reps, equals(3));
          expect(reloadedCard.dueDay, equals(expectedDueDay));
          expect(reloadedCard.stability, closeTo(expectedStability, 0.0001));
          expect(ctrl2.telemetryEvents.length, equals(6));
          expect(ctrl2.statusMessage, contains('Reloaded'));

          final List<String> completed = await db2.loadCompletedModuleIds();
          expect(completed, equals(const <String>['t1_movement_01']));

          ctrl2.dispose();
          await db2.close();
        });
      },
    );
  });
}
