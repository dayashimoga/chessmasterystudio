import 'dart:io';

import 'package:chess_mastery_studio/src/board/board_theme.dart';
import 'package:chess_mastery_studio/src/board/chess_board_widget.dart';
import 'package:chess_mastery_studio/src/bridge/bridge_models.dart';
import 'package:chess_mastery_studio/src/bridge/studio_bridge.dart';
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

          // 1. 1-click Quick Launch Bar is immediately visible
          expect(
            find.byKey(const ValueKey<String>('quick_launch_bar')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('quick_nav_academy')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('quick_nav_coach')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('quick_nav_gm_games')),
            findsOneWidget,
          );

          // 2. 1 click -> Academy shows 5-stage Beginner-to-GM path and filters cleanly
          await tester.runAsync(() async {
            await tester.tap(
              find.byKey(const ValueKey<String>('quick_nav_academy')),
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

          // 3. 1 click -> AI Coach, Quick Candidate Diagnose draws visual board arrow + shows Study Plan recommendations
          await tester.tap(
            find.byKey(const ValueKey<String>('quick_nav_coach')),
          );
          await tester.pumpAndSettle();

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
    },
  );
}
