import 'dart:io';

import 'package:chess_mastery_studio/src/bridge/bridge_models.dart';
import 'package:chess_mastery_studio/src/bridge/studio_bridge.dart';
import 'package:chess_mastery_studio/src/engine/engine_controller.dart';
import 'package:chess_mastery_studio/src/engine/engine_models.dart';
import 'package:chess_mastery_studio/src/engine/engine_service.dart';
import 'package:chess_mastery_studio/src/review/post_game_review_controller.dart';
import 'package:chess_mastery_studio/src/review/review_models.dart';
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

class _StubReviewEngineService implements EngineService {
  _StubReviewEngineService(this.evalsByFenPrefix);

  /// Prefix match on FEN placements (first field) -> synthetic UCI eval fixture.
  final Map<String, ({NormalizedScoreDto score, String bestUci, String bestSan})>
      evalsByFenPrefix;

  final List<EngineEvaluationDto> _pending = <EngineEvaluationDto>[];

  @override
  Future<EngineConnectionResult> connect({
    String? binaryPath,
    List<String> candidates = const <String>[],
    EngineOptionsDto options = const EngineOptionsDto(),
    String? stockfishWorkerScriptUrl,
  }) async {
    return const EngineConnectionResult(
      engineId: 77,
      status: EngineStatusReportDto(
        kind: EngineStateKind.ready,
        engineName: 'Stockfish 17 Review Fixture',
        supportsWdl: true,
      ),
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
  }) async {
    final String boardField = fen.split(' ').first;
    final match = evalsByFenPrefix[boardField];
    if (match != null) {
      _pending.add(
        EngineEvaluationDto(
          sessionId: sessionId,
          stateEpoch: stateEpoch,
          searchId: stateEpoch,
          depth: 12,
          seldepth: 14,
          nodes: 2400,
          nps: 120000,
          timeMs: 20,
          lines: <PvLineDto>[
            PvLineDto(
              multipv: 1,
              score: match.score,
              bound: 'Exact',
              wdl: null,
              uciMoves: <String>[match.bestUci],
              sanMoves: <String>[match.bestSan],
            ),
          ],
          bestMoveUci: match.bestUci,
          ponderMoveUci: null,
          isComplete: true,
        ),
      );
    }
  }

  @override
  Future<void> cancelStaleEpoch(int engineId, int currentEpoch) async {}

  @override
  Future<EnginePollResult> poll(int engineId) async {
    final List<EngineEvaluationDto> batch = List<EngineEvaluationDto>.from(
      _pending,
    );
    _pending.clear();
    return EnginePollResult(
      status: const EngineStatusReportDto(
        kind: EngineStateKind.ready,
        engineName: 'Stockfish 17 Review Fixture',
        supportsWdl: true,
      ),
      evaluations: batch,
    );
  }

  @override
  Future<void> disconnect(int engineId) async {}
}

void main() {
  late StudioBridge bridge;

  setUpAll(() {
    bridge = createStudioBridge(nativeLibraryPath: _resolveNativeLibraryPath());
  });

  group('Subphase 8.2 Post-Game Review controller & FFI', () {
    test('0-ply game returns clean empty offline report without throwing', () async {
      final GameSessionController session = GameSessionController(bridge: bridge);
      await session.initialize();

      final EngineController engine = EngineController(
        service: _StubReviewEngineService(const {}),
        studioBridge: bridge,
      );
      final PostGameReviewController review = PostGameReviewController(
        sessionController: session,
        engineController: engine,
      );

      final PostGameReviewReportDto? report = await review.runReview();
      expect(report, isNotNull);
      expect(review.errorMessage, isNull);
      expect(report!.provenanceTag, equals('structural_facts_only'));
      expect(report.isEngineGrounded, isFalse);
      expect(report.white.accuracyPct, isNull);
      expect(report.black.accuracyPct, isNull);
      expect(report.plies, isEmpty);

      review.dispose();
      engine.dispose();
      session.dispose();
    });

    test('offline review never fabricates accuracy or classifications', () async {
      final GameSessionController session = GameSessionController(bridge: bridge);
      await session.initialize();
      await session.submitMove('e2', 'e4');
      await session.submitMove('e7', 'e5');

      final EngineController engine = EngineController(
        service: _StubReviewEngineService(const {}),
        studioBridge: bridge,
      );
      final PostGameReviewController review = PostGameReviewController(
        sessionController: session,
        engineController: engine,
      );

      final PostGameReviewReportDto? report = await review.runReview();
      expect(report, isNotNull);
      expect(report!.provenanceTag, equals('structural_facts_only'));
      expect(report.isEngineGrounded, isFalse);
      expect(report.white.accuracyPct, isNull);
      expect(report.black.accuracyPct, isNull);
      expect(report.plies.length, equals(2));
      expect(
        report.plies.every(
          (ReviewedPlySummaryDto p) =>
              p.classification == ReviewedMoveClassificationDto.unreviewed,
        ),
        isTrue,
      );

      review.dispose();
      engine.dispose();
      session.dispose();
    });

    test(
      'engine-grounded review classifies moves, aggregates Mistake DNA, and steps critical moments on board',
      () async {
        final GameSessionController session = GameSessionController(bridge: bridge);
        await session.initialize();
        // 1. e4 e5 2. Qh5 Nc6 3. Bc4 Nf6? (allows Qxf7#)
        await session.submitMove('e2', 'e4');
        await session.submitMove('e7', 'e5');
        await session.submitMove('d1', 'h5');
        await session.submitMove('b8', 'c6');
        await session.submitMove('f1', 'c4');
        await session.submitMove('g8', 'f6');

        final List<String> boardFens = session.variationTree!.nodes
            .map((VariationNodeDto n) => n.fen.split(' ').first)
            .toList(growable: false);
        expect(boardFens.length, equals(7));

        final _StubReviewEngineService stubService = _StubReviewEngineService(
          <String, ({NormalizedScoreDto score, String bestUci, String bestSan})>{
            boardFens[0]: (
              score: const CentipawnScoreDto(value: 20),
              bestUci: 'e2e4',
              bestSan: 'e4',
            ),
            boardFens[1]: (
              score: const CentipawnScoreDto(value: 20),
              bestUci: 'e7e5',
              bestSan: 'e5',
            ),
            boardFens[2]: (
              score: const CentipawnScoreDto(value: 10),
              bestUci: 'd1h5',
              bestSan: 'Qh5',
            ),
            boardFens[3]: (
              score: const CentipawnScoreDto(value: 15),
              bestUci: 'b8c6',
              bestSan: 'Nc6',
            ),
            boardFens[4]: (
              score: const CentipawnScoreDto(value: 30),
              bestUci: 'f1c4',
              bestSan: 'Bc4',
            ),
            // After 3. Bc4, position is roughly equal if Black defends with g6.
            boardFens[5]: (
              score: const CentipawnScoreDto(value: 25),
              bestUci: 'g7g6',
              bestSan: 'g6',
            ),
            // After 3... Nf6?? White has 4. Qxf7#.
            boardFens[6]: (
              score: const MateInScoreDto(moves: 1),
              bestUci: 'h5f7',
              bestSan: 'Qxf7#',
            ),
          },
        );

        final EngineController engine = EngineController(
          service: stubService,
          studioBridge: bridge,
        );
        await engine.connect();

        final PostGameReviewController review = PostGameReviewController(
          sessionController: session,
          engineController: engine,
        );
        final PostGameReviewReportDto? report = await review.runReview();

        expect(report, isNotNull);
        expect(report!.isEngineGrounded, isTrue);
        expect(report.provenanceTag, equals('engine_grounded'));
        expect(report.white.accuracyPct, isNotNull);
        expect(report.black.accuracyPct, isNotNull);
        expect(report.white.accuracyPct!, greaterThan(report.black.accuracyPct!));
        expect(report.black.blunderCount, equals(1));
        expect(report.black.missedDefenseCount, equals(1));

        expect(report.criticalMoments, isNotEmpty);
        expect(report.criticalMoments.first.ply, equals(6));
        expect(
          report.criticalMoments.first.specialTag,
          equals(ReviewedSpecialTagDto.missedDefense),
        );
        expect(
          report.mistakeDna.any((MistakeDnaPatternDto b) => b.patternKey == 'missed_defense'),
          isTrue,
        );

        // Jump to critical moment pre-move board (nodeId 5: before 3... Nf6)
        await review.selectCriticalMoment(0, jumpBeforeMove: true);
        expect(
          session.variationTree!.currentNodeId,
          equals(report.criticalMoments.first.parentNodeId),
        );

        // Jump to played blunder board (nodeId 6: after 3... Nf6)
        await review.jumpToReviewedPly(report.criticalMoments.first);
        expect(
          session.variationTree!.currentNodeId,
          equals(report.criticalMoments.first.nodeId),
        );

        review.dispose();
        await engine.disconnect();
        engine.dispose();
        session.dispose();
      },
    );

    test(
      'Black checkmate (mate 0 / terminal FEN) scores Best with 100% accuracy',
      () async {
        final GameSessionController session = GameSessionController(bridge: bridge);
        await session.initialize();
        // Fool's mate: 1. f3 e5 2. g4 Qh4#
        await session.submitMove('f2', 'f3');
        await session.submitMove('e7', 'e5');
        await session.submitMove('g2', 'g4');
        await session.submitMove('d8', 'h4');

        final List<String> boardFens = session.variationTree!.nodes
            .map((VariationNodeDto n) => n.fen.split(' ').first)
            .toList(growable: false);
        expect(boardFens.length, equals(5));

        final _StubReviewEngineService stubService = _StubReviewEngineService(
          <String, ({NormalizedScoreDto score, String bestUci, String bestSan})>{
            boardFens[0]: (
              score: const CentipawnScoreDto(value: 0),
              bestUci: 'e2e4',
              bestSan: 'e4',
            ),
            boardFens[1]: (
              score: const CentipawnScoreDto(value: -30),
              bestUci: 'e7e5',
              bestSan: 'e5',
            ),
            boardFens[2]: (
              score: const CentipawnScoreDto(value: -35),
              bestUci: 'd7d5',
              bestSan: 'd5',
            ),
            // After 2. g4, Black has forced mate in 1 (2... Qh4#).
            boardFens[3]: (
              score: const MateInScoreDto(moves: -1),
              bestUci: 'd8h4',
              bestSan: 'Qh4#',
            ),
            // Terminal checkmate FEN emits Stockfish `score mate 0` (MateIn(0)).
            boardFens[4]: (
              score: const MateInScoreDto(moves: 0),
              bestUci: '(none)',
              bestSan: '(none)',
            ),
          },
        );

        final EngineController engine = EngineController(
          service: stubService,
          studioBridge: bridge,
        );
        await engine.connect();

        final PostGameReviewController review = PostGameReviewController(
          sessionController: session,
          engineController: engine,
        );
        final PostGameReviewReportDto? report = await review.runReview();

        expect(report, isNotNull);
        expect(report!.plies.length, equals(4));
        final ReviewedPlySummaryDto checkmatePly = report.plies.last;
        expect(checkmatePly.moveSan, equals('Qh4#'));
        expect(
          checkmatePly.classification,
          equals(ReviewedMoveClassificationDto.best),
        );
        expect(checkmatePly.winPctAfter, equals(100.0));
        expect(report.black.blunderCount, equals(0));
        expect(report.black.accuracyPct, equals(100.0));

        review.dispose();
        await engine.disconnect();
        engine.dispose();
        session.dispose();
      },
    );
  });

  group('Subphase 8.2 StudioShell Post-Game Review integration', () {
    testWidgets(
      '1-click review transition from Play/Tree opens walkthrough and steps board cleanly',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1400, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        late GameSessionController session;
        late EngineController engine;
        late PostGameReviewController review;

        await tester.runAsync(() async {
          session = GameSessionController(bridge: bridge);
          await session.initialize();
          await session.submitMove('e2', 'e4');
          await session.submitMove('e7', 'e5');
          await session.submitMove('d1', 'h5');
          await session.submitMove('b8', 'c6');
          await session.submitMove('f1', 'c4');
          await session.submitMove('g8', 'f6');

          final List<String> boardFens = session.variationTree!.nodes
              .map((VariationNodeDto n) => n.fen.split(' ').first)
              .toList(growable: false);

          engine = EngineController(
            service: _StubReviewEngineService(
              <String, ({NormalizedScoreDto score, String bestUci, String bestSan})>{
                boardFens[0]: (
                  score: const CentipawnScoreDto(value: 20),
                  bestUci: 'e2e4',
                  bestSan: 'e4',
                ),
                boardFens[1]: (
                  score: const CentipawnScoreDto(value: 20),
                  bestUci: 'e7e5',
                  bestSan: 'e5',
                ),
                boardFens[2]: (
                  score: const CentipawnScoreDto(value: 10),
                  bestUci: 'd1h5',
                  bestSan: 'Qh5',
                ),
                boardFens[3]: (
                  score: const CentipawnScoreDto(value: 15),
                  bestUci: 'b8c6',
                  bestSan: 'Nc6',
                ),
                boardFens[4]: (
                  score: const CentipawnScoreDto(value: 30),
                  bestUci: 'f1c4',
                  bestSan: 'Bc4',
                ),
                boardFens[5]: (
                  score: const CentipawnScoreDto(value: 25),
                  bestUci: 'g7g6',
                  bestSan: 'g6',
                ),
                boardFens[6]: (
                  score: const MateInScoreDto(moves: 1),
                  bestUci: 'h5f7',
                  bestSan: 'Qxf7#',
                ),
              },
            ),
            studioBridge: bridge,
          );
          await engine.connect();
          review = PostGameReviewController(
            sessionController: session,
            engineController: engine,
          );
        });

        await tester.pumpWidget(
          MaterialApp(
            home: StudioShell(
              bridge: bridge,
              controller: session,
              engineController: engine,
              reviewController: review,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Open Play tab and verify 1-click transition button exists.
        await tester.tap(find.byKey(const ValueKey<String>('inspector_tab_play')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('play_open_review_button')),
          findsOneWidget,
        );

        // Switch to Tree tab and click 1-click Review Game button.
        await tester.tap(find.byKey(const ValueKey<String>('inspector_tab_tree')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('tree_open_review_button')),
        );
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('tree_open_review_button')),
          );
          await tester.pump(const Duration(milliseconds: 50));
          // Wait briefly for the 7-FEN stubbed review sweep to finish cleanly.
          for (int i = 0; i < 40 && review.isAnalyzing; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 25));
          }
        });
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('post_game_review_panel')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('review_provenance_badge')),
          findsOneWidget,
        );
        expect(find.textContaining('Engine Grounded'), findsOneWidget);
        expect(
          find.byKey(const ValueKey<String>('review_white_accuracy_card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('review_black_accuracy_card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('review_mistake_dna_chips')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('review_critical_headline')),
          findsOneWidget,
        );
        expect(find.textContaining('Missed Defense'), findsWidgets);

        // Step to "Inspect Before" critical board via FFI jump.
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('review_jump_before_button')),
        );
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('review_jump_before_button')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 30));
        });
        await tester.pumpAndSettle();
        expect(session.variationTree!.currentNodeId, equals(5));

        // Close back to Tree tab cleanly.
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('review_close_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey<String>('review_close_button')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('post_game_review_panel')),
          findsNothing,
        );

        await tester.runAsync(() async {
          review.dispose();
          await engine.disconnect();
          engine.dispose();
          session.dispose();
        });
      },
    );
  });
}
