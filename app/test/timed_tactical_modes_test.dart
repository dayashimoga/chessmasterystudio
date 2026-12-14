import 'dart:io';

import 'package:chess_mastery_studio/src/adaptive/adaptive_models.dart';
import 'package:chess_mastery_studio/src/adaptive/adaptive_training_controller.dart';
import 'package:chess_mastery_studio/src/adaptive/timed_tactical_panel.dart';
import 'package:chess_mastery_studio/src/board/board_theme.dart';
import 'package:chess_mastery_studio/src/board/chess_board_widget.dart';
import 'package:chess_mastery_studio/src/bridge/studio_bridge.dart';
import 'package:chess_mastery_studio/src/curriculum/curriculum_models.dart';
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

  setUpAll(() async {
    bridge = createStudioBridge(nativeLibraryPath: _resolveNativeLibraryPath());
    await bridge.ensureInitialized();
  });

  group('Subphase 15.1.2 Timed Tactical Modes (Rust FFI + FSRS + Mistake DNA)', () {
    test(
      'fetches sorted tactical ladder and feeds timed run results into FSRS and Mistake DNA',
      () async {
        final List<TacticalLadderPuzzleDto> ladder =
            await bridge.getTimedTacticalLadder();
        expect(ladder.length, greaterThanOrEqualTo(25));
        for (int i = 1; i < ladder.length; i++) {
          expect(ladder[i].tier, greaterThanOrEqualTo(ladder[i - 1].tier));
        }

        final TacticalLadderPuzzleDto first = ladder.first;
        final TacticalLadderPuzzleDto pinPuzzle = ladder.firstWhere(
          (TacticalLadderPuzzleDto p) => p.motif == 'pin',
        );

        final TimedTacticalRunSummaryDto summary =
            await bridge.completeTimedTacticalRun(
          mode: TimedTacticsModeDto.rush5m,
          currentDay: 15,
          elapsedMs: 32000,
          attempts: <TimedTacticalAttemptDto>[
            TimedTacticalAttemptDto(
              moduleId: first.moduleId,
              itemId: first.itemId,
              motif: first.motif,
              phase: first.phase,
              solved: true,
              wrongMoves: 0,
              solveTimeMs: 3200,
            ),
            TimedTacticalAttemptDto(
              moduleId: pinPuzzle.moduleId,
              itemId: pinPuzzle.itemId,
              motif: pinPuzzle.motif,
              phase: pinPuzzle.phase,
              solved: false,
              wrongMoves: 1,
              solveTimeMs: 16500,
            ),
          ],
          existingCards: const <FsrsCardStateDto>[],
          existingEvents: const <StudyTelemetryEventDto>[],
        );

        expect(summary.mode, TimedTacticsModeDto.rush5m);
        expect(summary.solvedCount, 1);
        expect(summary.failedCount, 1);
        expect(summary.bestStreak, 1);
        expect(summary.accuracyPct, 50);
        expect(summary.recordedEvents, hasLength(2));
        expect(summary.updatedCards, hasLength(2));
        expect(summary.updatedProfile.dominantWeaknessMotif, 'pin');
        expect(summary.updatedQueue.first.cardId, pinPuzzle.cardId);
      },
    );

    testWidgets(
      'Survival 3-Strikes drives live ExerciseSession, stops at 3 strikes, and updates FSRS + Mistake DNA',
      (WidgetTester tester) async {
        final StudioDatabase db = StudioDatabase.inMemory();
        final AdaptiveTrainingController adaptive = AdaptiveTrainingController(
          bridge: bridge,
          database: db,
        );
        await tester.runAsync(() => adaptive.ensureInitialized());

        LessonBoardPresentation? latestPresentation;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: TimedTacticalPanel(
                  controller: adaptive,
                  theme: BoardThemeRegistry.byPreset(BoardThemePreset.classic),
                  onPresentationChanged: (LessonBoardPresentation? p) {
                    latestPresentation = p;
                  },
                ),
              ),
            ),
          ),
        );
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 80));
        });
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey<String>('tactics_mode_survival')),
        );
        await tester.pump();
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('tactics_start_button')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 80));
        });
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('tactics_live_hud')),
          findsOneWidget,
        );

        // Solve puzzle #1 (`t1_board_basics_01` or `t1_movement_01`), then strike out 3 times.
        final Map<String, (String, String)> knownSolutions =
            <String, (String, String)>{
          '3q2k1/8/8/8/8/8/8/3RK3': ('d1', 'd8'),
          'r3k3/8/8/3N4/8/8/8/4K3': ('d5', 'c7'),
          'r2k4/2N5/8/8/8/8/8/4K3': ('c7', 'a8'),
          'r3k3/2N5/8/8/8/8/8/4K3': ('c7', 'a8'),
          'r7/2N1k3/8/8/8/8/8/4K3': ('c7', 'a8'),
          '4k3/8/8/3n4/4P3/8/8/4K3': ('e4', 'd5'),
        };

        // Solve first puzzle cleanly.
        int guard = 0;
        while (guard < 3) {
          guard++;
          final LessonBoardPresentation cur = latestPresentation!;
          final MapEntry<String, (String, String)>? sol = knownSolutions.entries
              .cast<MapEntry<String, (String, String)>?>()
              .firstWhere(
                (MapEntry<String, (String, String)>? e) =>
                    cur.snapshot.fen.startsWith(e!.key),
                orElse: () => null,
              );
          if (sol == null) break;
          await tester.runAsync(() async {
            await cur.onExerciseMove!(sol.value.$1, sol.value.$2);
            await Future<void>.delayed(const Duration(milliseconds: 60));
          });
          await tester.pumpAndSettle();
          final int solvedText = find
              .textContaining('Solved: 1')
              .evaluate()
              .length;
          if (solvedText > 0) break;
        }
        expect(find.textContaining('Solved: 1'), findsOneWidget);

        // Now trigger 3 legal-but-wrong tactical moves -> strikes reach 3/3 and end Survival.
        for (int strike = 0; strike < 3; strike++) {
          final LessonBoardPresentation? cur = latestPresentation;
          if (cur == null || cur.onExerciseMove == null) break;
          final wrongMove = cur.legalMoves.last;
          await tester.runAsync(() async {
            await cur.onExerciseMove!(wrongMove.from, wrongMove.to);
            await Future<void>.delayed(const Duration(milliseconds: 80));
          });
          await tester.pumpAndSettle();
        }

        expect(
          find.byKey(const ValueKey<String>('tactics_run_summary_card')),
          findsOneWidget,
        );
        expect(find.textContaining('3 strike(s)'), findsOneWidget);
        expect(
          adaptive.cards.any((FsrsCardStateDto c) => c.cardId.startsWith('rush:')),
          isTrue,
        );

        await tester.runAsync(() async {
          adaptive.dispose();
          await db.close();
        });
      },
    );

    testWidgets(
      'StudioShell Puzzles & DNA integrates Puzzle Rush countdown and Mistake DNA navigation',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1440, 960);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final GameSessionController session = GameSessionController(bridge: bridge);
        await tester.runAsync(() => session.initialize());

        await tester.pumpWidget(
          MaterialApp(
            home: StudioShell(
              bridge: bridge,
              controller: session,
              initialTheme: BoardThemePreset.classic,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey<String>('quick_nav_puzzles')),
        );
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 80));
        });
        await tester.pumpAndSettle();

        final Finder timedTab = find.byKey(
          const ValueKey<String>('adaptive_tab_timed_tactics'),
        );
        expect(timedTab, findsOneWidget);
        await tester.ensureVisible(timedTab);
        await tester.tap(timedTab);
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 80));
        });
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('timed_tactical_panel')),
          findsOneWidget,
        );

        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('tactics_start_button')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 80));
        });
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('tactics_clock_text')),
          findsOneWidget,
        );
        // Active Puzzle Rush board presents a tactical challenge right inside StudioShell.
        final ChessBoardView board = tester.widget<ChessBoardView>(
          find.byType(ChessBoardView),
        );
        expect(board.snapshot.fen, isNotEmpty);

        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('tactics_end_run_button')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 100));
        });
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('tactics_run_summary_card')),
          findsOneWidget,
        );

        final Finder dnaBtn = find.byKey(
          const ValueKey<String>('tactics_view_dna_button'),
        );
        await tester.ensureVisible(dnaBtn);
        await tester.tap(dnaBtn);
        await tester.pumpAndSettle();
        expect(find.textContaining('Mistake DNA'), findsWidgets);

        await tester.runAsync(() async {
          session.dispose();
        });
      },
    );
  });
}
