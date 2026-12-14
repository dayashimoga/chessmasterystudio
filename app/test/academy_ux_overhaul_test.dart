import 'dart:io';

import 'package:chess_mastery_studio/src/adaptive/adaptive_models.dart';
import 'package:chess_mastery_studio/src/adaptive/adaptive_training_controller.dart';
import 'package:chess_mastery_studio/src/board/board_theme.dart';
import 'package:chess_mastery_studio/src/board/chess_board_widget.dart';
import 'package:chess_mastery_studio/src/bridge/bridge_models.dart';
import 'package:chess_mastery_studio/src/bridge/studio_bridge.dart';
import 'package:chess_mastery_studio/src/curriculum/curriculum_models.dart';
import 'package:chess_mastery_studio/src/curriculum/learning_path_models.dart';
import 'package:chess_mastery_studio/src/engine/engine_controller.dart';
import 'package:chess_mastery_studio/src/engine/engine_models.dart';
import 'package:chess_mastery_studio/src/engine/engine_service.dart';
import 'package:chess_mastery_studio/src/play/play_mode_controller.dart';
import 'package:chess_mastery_studio/src/play/play_models.dart';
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

class _OfflineEngineService implements EngineService {
  @override
  Future<EngineConnectionResult> connect({
    String? binaryPath,
    List<String> candidates = const <String>[],
    EngineOptionsDto options = const EngineOptionsDto(),
    String? stockfishWorkerScriptUrl,
  }) async {
    throw const BridgeException(
      code: 'BinaryNotFound',
      message: 'Stockfish unavailable in offline test environment.',
    );
  }

  @override
  Future<void> requestSearch({
    required int engineId,
    required int sessionId,
    required int stateEpoch,
    required String fen,
    int multipv = 1,
    SearchLimitDto limit = const DepthLimitDto(14),
    bool analyseMode = true,
  }) async {}

  @override
  Future<void> cancelStaleEpoch(int engineId, int currentEpoch) async {}

  @override
  Future<EnginePollResult> poll(int engineId) async => const EnginePollResult(
    status: EngineStatusReportDto(
      kind: EngineStateKind.disconnected,
      failureMessage: 'Offline',
    ),
    evaluations: <EngineEvaluationDto>[],
  );

  @override
  Future<void> disconnect(int engineId) async {}
}

void main() {
  late StudioBridge bridge;

  setUpAll(() async {
    bridge = createStudioBridge(nativeLibraryPath: _resolveNativeLibraryPath());
    await bridge.ensureInitialized();
  });

  group(
    'Subphase 12.3.1 Beginner-to-GM Academy, Visual Coach & Low-Click UX',
    () {
      test(
        '5 AcademyStage mappings cover tiers 1..9 & FIDE simulations validate cleanly via chess_core',
        () async {
          for (int tier = 1; tier <= 9; tier++) {
            final AcademyStage stage = AcademyStage.forTier(tier);
            expect(stage.containsTier(tier), isTrue);
            expect(stage.recommendedGmGameId, isNotEmpty);
            expect(stage.simulationFen, isNotEmpty);
          }

          for (final GuidedSimulationPreset sim
              in GuidedSimulationPreset.presets) {
            final SessionCreatedDto created =
                await bridge.createSession(fen: sim.fen);
            expect(created.snapshot.pieces, isNotEmpty, reason: sim.id);
            await bridge.destroySession(created.sessionId);
          }
        },
      );

      testWidgets(
        'Quick Launch bar provides 1-click access to Academy 5-Stage Path, Visual Coach arrows, Recommendations & Guided Simulations',
        (WidgetTester tester) async {
          tester.view.physicalSize = const Size(1440, 960);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final GameSessionController session =
              GameSessionController(bridge: bridge);
          final EngineController engine = EngineController(
            service: _OfflineEngineService(),
            studioBridge: bridge,
          );
          final PlayModeController play = PlayModeController(
            bridge: bridge,
            sessionController: session,
            engineController: engine,
            opponentMode: PlayOpponentMode.autoPreferStockfish,
          );

          await tester.runAsync(() => session.initialize());

          await tester.pumpWidget(
            MaterialApp(
              home: StudioShell(
                bridge: bridge,
                controller: session,
                engineController: engine,
                playController: play,
                initialTheme: BoardThemePreset.classic,
              ),
            ),
          );
          await tester.pumpAndSettle();

          // 1. Unified single-tier primary navigation is visible (no duplicate quick_nav_play/learn/coach rows)
          expect(
            find.byKey(const ValueKey<String>('primary_nav_bar')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('inspector_tab_learn')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('inspector_tab_coach')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('quick_nav_gm_games')),
            findsOneWidget,
          );

          // 2. 1 click -> Academy shows 5-stage Beginner-to-GM path and filters cleanly
          await tester.runAsync(() async {
            await tester.tap(
              find.byKey(const ValueKey<String>('inspector_tab_learn')),
            );
          });
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey<String>('academy_learning_path_card')),
            findsOneWidget,
          );
          final Finder gmStageChip = find.byKey(
            const ValueKey<String>('academy_stage_grandmaster'),
          );
          await tester.ensureVisible(gmStageChip);
          await tester.tap(gmStageChip);
          await tester.pumpAndSettle();
          expect(
            find.byKey(
              const ValueKey<String>('learn_module_t9_rook_endgames_01'),
            ),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('learn_module_t1_movement_01')),
            findsNothing,
          );

          // Reset to All Stages -> T1 module visible again
          final Finder allStagesChip = find.byKey(
            const ValueKey<String>('academy_stage_all'),
          );
          await tester.ensureVisible(allStagesChip);
          await tester.tap(allStagesChip);
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey<String>('learn_module_t1_movement_01')),
            findsOneWidget,
          );
          // 13.1.2: Developer metadata (schema v...) must never leak in user-facing lesson headers
          expect(find.textContaining('schema v'), findsNothing);

          // 3. 1 click -> Coach, Explain Position is prominent above focus/settings, Quick Candidate Diagnose draws visual board arrow
          await tester.tap(
            find.byKey(const ValueKey<String>('inspector_tab_coach')),
          );
          await tester.pumpAndSettle();

          final Rect explainBtnRect = tester.getRect(
            find.byKey(const ValueKey<String>('coach_explain_button')),
          );
          final Rect focusStripRect = tester.getRect(
            find.byKey(const ValueKey<String>('coach_focus_strip')),
          );
          final Rect settingsCardRect = tester.getRect(
            find.byKey(const ValueKey<String>('coach_provider_settings_card')),
          );
          expect(explainBtnRect.top, lessThan(focusStripRect.top));
          expect(focusStripRect.top, lessThan(settingsCardRect.top));

          expect(
            find.byKey(const ValueKey<String>('coach_quick_candidates_row')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('coach_recommendations_card')),
            findsOneWidget,
          );

          final Finder firstQuickDiag = find
              .descendant(
                of: find.byKey(
                  const ValueKey<String>('coach_quick_candidates_row'),
                ),
                matching: find.byType(ActionChip),
              )
              .first;
          await tester.ensureVisible(firstQuickDiag);
          await tester.runAsync(() async {
            await tester.tap(firstQuickDiag);
          });
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey<String>('coach_diagnosis_card')),
            findsOneWidget,
          );
          final ChessBoardView boardWithArrow = tester.widget<ChessBoardView>(
            find.byType(ChessBoardView),
          );
          expect(boardWithArrow.arrows, isNotEmpty);

          // 4. Launch Guided Simulation from Coach Recommendation -> switches to Play AI with loaded scenario
          final Finder simBtn = find.byKey(
            const ValueKey<String>('coach_rec_sim_button'),
          );
          await tester.ensureVisible(simBtn);
          await tester.runAsync(() async {
            await tester.tap(simBtn);
          });
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey<String>('play_mode_panel')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('play_simulation_card')),
            findsOneWidget,
          );
          expect(play.isGameActive, isTrue);

          // 5. Switch to Lucena Rook Endgame simulation directly from Play Mode card
          final Finder lucenaSimChip = find.byKey(
            const ValueKey<String>('play_sim_sim_lucena'),
          );
          await tester.ensureVisible(lucenaSimChip);
          await tester.runAsync(() async {
            await tester.tap(lucenaSimChip);
          });
          await tester.pumpAndSettle();
          expect(session.snapshot?.fen, GuidedSimulationPreset.presets[2].fen);

          await tester.runAsync(() async {
            play.stopPlayingMode();
            play.dispose();
            engine.dispose();
            session.dispose();
          });
        },
      );

      for (final Size viewport in const <Size>[
        Size(1280, 720),
        Size(1920, 1080),
        Size(768, 1024),
        Size(360, 800),
      ]) {
        testWidgets(
          '13.1.1 responsive layout fits cleanly with unclipped AppBar flip icon & zero dead desktop gap at ${viewport.width.toInt()}x${viewport.height.toInt()}',
          (WidgetTester tester) async {
            tester.view.physicalSize = viewport;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(() {
              tester.view.resetPhysicalSize();
              tester.view.resetDevicePixelRatio();
            });

            final GameSessionController session =
                GameSessionController(bridge: bridge);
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

            final Rect flipRect = tester.getRect(
              find.byKey(const ValueKey<String>('flip_board_button')),
            );
            expect(flipRect.right, lessThanOrEqualTo(viewport.width - 6.0));
            expect(tester.takeException(), isNull);

            if (viewport.width >= 900) {
              final Rect boardRect = tester.getRect(find.byType(ChessBoardView));
              final Rect panelRect = tester.getRect(
                find.byKey(const ValueKey<String>('desktop_inspector_container')),
              );
              final Rect gmChipRect = tester.getRect(
                find.byKey(const ValueKey<String>('quick_nav_gm_games')),
              );
              // Proportional desktop width & tight 24px gap between board and workspace panel
              expect(panelRect.width, greaterThanOrEqualTo(430.0));
              expect(panelRect.left - boardRect.right, lessThanOrEqualTo(36.0));
              expect(gmChipRect.right, lessThanOrEqualTo(panelRect.right));
            }

            await tester.runAsync(() async {
              session.dispose();
            });
          },
        );
      }

      test(
        'Subphase 14.2.2 motif-to-moduleId routing resolves strictly to real built-in curriculum modules',
        () async {
          final List<CompiledCurriculumModuleDto> catalog =
              await bridge.listBuiltinCurriculum();
          final Set<String> knownIds = catalog
              .map((CompiledCurriculumModuleDto m) => m.moduleId)
              .toSet();

          final Map<String, String> expectedRoutes = <String, String>{
            'pin': 't4_pins_01',
            'fork': 't4_forks_and_skewers_01',
            'skewer': 't4_forks_and_skewers_01',
            'discovered': 't4_discovered_and_deflection_01',
            'hanging': 't4_tactical_patterns_01',
            'repertoire_deviation': 't3_opening_principles_01',
            'endgame_opposition': 't6_opposition_endgames_01',
            'endgame_technique': 't6_endgames_01',
            'rook_endgame': 't9_rook_endgames_01',
            'prophylaxis': 't8_prophylaxis_01',
            'outpost': 't8_weak_squares_outposts_01',
            'imbalance': 't8_imbalances_01',
            'pawn_break': 't7_pawn_break_trainer_01',
            'pawn_structure': 't6_pawn_structures_01',
            'blunder': 't5_calculation_scan_01',
            'king_safety': 't2_check_and_defense_01',
            'stalemate': 't9_defensive_resources_01',
          };

          for (final MapEntry<String, String> entry
              in expectedRoutes.entries) {
            final LessonRecommendationTarget target =
                AcademyStage.resolveForMotif(entry.key);
            expect(target.moduleId, entry.value, reason: entry.key);
            expect(
              knownIds.contains(target.moduleId),
              isTrue,
              reason: '${entry.key} -> ${target.moduleId} missing from catalog',
            );
          }
        },
      );

      testWidgets(
        'Subphase 14.2.2 Coach Study Plan deep-links directly into t4_pins_01 on fresh Academy mount',
        (WidgetTester tester) async {
          tester.view.physicalSize = const Size(1440, 960);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          const String pinFen =
              'r3k2r/ppp2ppp/2n5/1B2p3/4P3/5N2/PPPP1PPP/R1BQK2R b KQkq - 0 1';
          final GameSessionController session =
              GameSessionController(bridge: bridge);
          await tester.runAsync(() => session.initialize(fen: pinFen));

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
            find.byKey(const ValueKey<String>('inspector_tab_coach')),
          );
          await tester.pumpAndSettle();

          await tester.runAsync(() async {
            await tester.tap(
              find.byKey(const ValueKey<String>('coach_explain_button')),
            );
            await Future<void>.delayed(const Duration(milliseconds: 60));
          });
          await tester.pumpAndSettle();

          final Finder recLessonBtn = find.byKey(
            const ValueKey<String>('coach_rec_lesson_button'),
          );
          expect(recLessonBtn, findsOneWidget);
          expect(
            find.descendant(
              of: recLessonBtn,
              matching: find.textContaining('Absolute & Relative Pins'),
            ),
            findsOneWidget,
          );

          await tester.ensureVisible(recLessonBtn);
          await tester.runAsync(() async {
            await tester.tap(recLessonBtn);
            await Future<void>.delayed(const Duration(milliseconds: 120));
          });
          await tester.pumpAndSettle();

          // Must open LessonPlayerWidget directly on t4_pins_01 (Tier 4), never default t1_movement_01.
          expect(
            find.byKey(const ValueKey<String>('learn_module_metadata_card')),
            findsOneWidget,
          );
          expect(find.textContaining('Stage 2 · Tier 4'), findsOneWidget);
          expect(
            find.byKey(const ValueKey<String>('learn_module_t4_pins_01')),
            findsOneWidget,
          );

          await tester.runAsync(() async {
            session.dispose();
          });
        },
      );

      testWidgets(
        'Subphase 14.2.2 Mistake DNA weakness routes Coach Study Plan directly to matching module',
        (WidgetTester tester) async {
          tester.view.physicalSize = const Size(1440, 960);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final GameSessionController session =
              GameSessionController(bridge: bridge);
          final AdaptiveTrainingController adaptive =
              AdaptiveTrainingController(
            bridge: bridge,
            sessionController: session,
          );
          await tester.runAsync(() async {
            await session.initialize();
            await adaptive.ensureInitialized();
            await adaptive.submitCardReview(
              'tactic:pin_01',
              FsrsRatingDto.easy,
              solveTimeMs: 1200,
              hintsUsed: 0,
            );
            await adaptive.upsertCustomDrillCard(
              cardId: 'custom:opp_weakness',
              title: 'King Opposition Practice',
              prompt: 'Find the winning opposition square.',
              fen: '8/8/8/4k3/8/4K3/4P3/8 w - - 0 1',
              phase: GamePhaseBucketDto.endgame,
              motif: 'endgame_opposition',
            );
            await adaptive.submitCardReview(
              'custom:opp_weakness',
              FsrsRatingDto.again,
              solveTimeMs: 26000,
              hintsUsed: 3,
            );
            await adaptive.submitCardReview(
              'custom:opp_weakness',
              FsrsRatingDto.again,
              solveTimeMs: 26000,
              hintsUsed: 3,
            );
          });

          expect(adaptive.profile?.dominantWeaknessMotif, 'endgame_opposition');

          await tester.pumpWidget(
            MaterialApp(
              home: StudioShell(
                bridge: bridge,
                controller: session,
                adaptiveController: adaptive,
                initialTheme: BoardThemePreset.classic,
              ),
            ),
          );
          await tester.pumpAndSettle();

          await tester.tap(
            find.byKey(const ValueKey<String>('inspector_tab_coach')),
          );
          await tester.pumpAndSettle();

          expect(
            find.textContaining('Mistake DNA Plan'),
            findsOneWidget,
          );
          final Finder recLessonBtn = find.byKey(
            const ValueKey<String>('coach_rec_lesson_button'),
          );
          expect(
            find.descendant(
              of: recLessonBtn,
              matching: find.textContaining('King Opposition'),
            ),
            findsOneWidget,
          );

          await tester.ensureVisible(recLessonBtn);
          await tester.runAsync(() async {
            await tester.tap(recLessonBtn);
            await Future<void>.delayed(const Duration(milliseconds: 120));
          });
          await tester.pumpAndSettle();

          expect(
            find.byKey(
              const ValueKey<String>('learn_module_t6_opposition_endgames_01'),
            ),
            findsOneWidget,
          );
          expect(find.textContaining('Stage 3 · Tier 6'), findsOneWidget);

          await tester.runAsync(() async {
            adaptive.dispose();
            session.dispose();
          });
        },
      );
    },
  );
}
