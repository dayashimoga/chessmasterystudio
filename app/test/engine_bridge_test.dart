import 'dart:io';

import 'package:chess_mastery_studio/src/engine/engine_controller.dart';
import 'package:chess_mastery_studio/src/engine/engine_models.dart';
import 'package:chess_mastery_studio/src/engine/engine_service.dart';
import 'package:chess_mastery_studio/src/engine/engine_service_native.dart';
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

class _FakeEngineService implements EngineService {
  final List<(int epoch, String fen)> submittedSearches =
      <(int, String)>[];
  final List<int> cancelledEpochs = <int>[];
  List<EngineEvaluationDto> queuedPolls = <EngineEvaluationDto>[];

  @override
  Future<EngineConnectionResult> connect({
    String? binaryPath,
    List<String> candidates = const <String>[],
    EngineOptionsDto options = const EngineOptionsDto(),
    String? stockfishWorkerScriptUrl,
  }) async {
    return const EngineConnectionResult(
      engineId: 42,
      status: EngineStatusReportDto(
        kind: EngineStateKind.ready,
        engineName: 'MockStockfish 17',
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
    submittedSearches.add((stateEpoch, fen));
  }

  @override
  Future<void> cancelStaleEpoch(int engineId, int currentEpoch) async {
    cancelledEpochs.add(currentEpoch);
  }

  @override
  Future<EnginePollResult> poll(int engineId) async {
    final List<EngineEvaluationDto> out = List<EngineEvaluationDto>.from(
      queuedPolls,
    );
    queuedPolls.clear();
    return EnginePollResult(
      status: const EngineStatusReportDto(
        kind: EngineStateKind.ready,
        engineName: 'MockStockfish 17',
        supportsWdl: true,
      ),
      evaluations: out,
    );
  }

  @override
  Future<void> disconnect(int engineId) async {}
}

void main() {
  group('EngineService & EngineController', () {
    test('live Rust FFI handles missing Stockfish binary honestly without fabrication', () async {
      final EngineService service = createEngineService(
        nativeLibraryPath: _resolveNativeLibraryPath(),
      );
      final EngineController controller = EngineController(service: service);
      addTearDown(controller.dispose);

      final bool connected = await controller.connect(
        binaryPath: 'definitely_missing_stockfish_binary_xyz.exe',
      );
      expect(connected, isFalse);
      expect(controller.isAvailable, isFalse);
      expect(controller.status.kind, EngineStateKind.failed);
      expect(controller.unavailableReason, contains('not found'));
      expect(controller.latestEvaluation, isNull);
    });

    test('debounces rapid scrubbing and discards stale epoch evaluations', () async {
      final _FakeEngineService fake = _FakeEngineService();
      final EngineController controller = EngineController(service: fake);
      addTearDown(controller.dispose);

      final bool connected = await controller.connect();
      expect(connected, isTrue);
      expect(controller.isAvailable, isTrue);

      await controller.scheduleAnalysis(
        sessionId: 1,
        stateEpoch: 1,
        fen: 'fen1',
        debounce: const Duration(milliseconds: 80),
      );
      await controller.scheduleAnalysis(
        sessionId: 1,
        stateEpoch: 2,
        fen: 'fen2',
        debounce: const Duration(milliseconds: 80),
      );
      await controller.scheduleAnalysis(
        sessionId: 1,
        stateEpoch: 3,
        fen: 'fen3',
        debounce: const Duration(milliseconds: 80),
      );

      // Nothing submitted before 80ms debounce expires!
      expect(fake.submittedSearches, isEmpty);
      expect(fake.cancelledEpochs, <int>[1, 2, 3]);

      await Future<void>.delayed(const Duration(milliseconds: 110));
      // Only latest epoch 3 search was dispatched
      expect(fake.submittedSearches, <(int, String)>[(3, 'fen3')]);

      // Late evaluation from stale epoch 1 must be ignored; epoch 3 accepted cleanly.
      fake.queuedPolls = <EngineEvaluationDto>[
        const EngineEvaluationDto(
          sessionId: 1,
          stateEpoch: 1,
          searchId: 1,
          depth: 10,
          seldepth: 12,
          nodes: 500,
          nps: 10000,
          timeMs: 50,
          lines: <PvLineDto>[
            PvLineDto(
              multipv: 1,
              score: CentipawnScoreDto(value: 99),
              bound: 'exact',
              wdl: null,
              uciMoves: <String>['e2e4'],
              sanMoves: <String>['e4'],
            ),
          ],
          bestMoveUci: 'e2e4',
          ponderMoveUci: null,
          isComplete: true,
        ),
        const EngineEvaluationDto(
          sessionId: 1,
          stateEpoch: 3,
          searchId: 2,
          depth: 14,
          seldepth: 18,
          nodes: 4200,
          nps: 80000,
          timeMs: 52,
          lines: <PvLineDto>[
            PvLineDto(
              multipv: 1,
              score: MateInScoreDto(moves: -2),
              bound: 'exact',
              wdl: WinDrawLossDto(win: 0, draw: 0, loss: 1000),
              uciMoves: <String>['d8h4'],
              sanMoves: <String>['Qh4+'],
            ),
          ],
          bestMoveUci: 'd8h4',
          ponderMoveUci: null,
          isComplete: true,
        ),
      ];

      await controller.pollOnce();
      expect(controller.latestEvaluation, isNotNull);
      expect(controller.latestEvaluation!.stateEpoch, 3);
      expect(
        controller.latestEvaluation!.lines.first.score,
        isA<MateInScoreDto>().having((MateInScoreDto m) => m.moves, 'moves', -2),
      );
      expect(controller.latestEvaluation!.lines.first.sanMoves, <String>['Qh4+']);

      // Switching to a new game session whose stateEpoch resets to 0 must clear
      // and discard evaluations belonging to the previous sessionId.
      await controller.scheduleAnalysis(
        sessionId: 2,
        stateEpoch: 0,
        fen: 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
        debounce: Duration.zero,
      );
      expect(controller.latestEvaluation, isNull);

      fake.queuedPolls = <EngineEvaluationDto>[
        const EngineEvaluationDto(
          sessionId: 1,
          stateEpoch: 0,
          searchId: 9,
          depth: 12,
          seldepth: 14,
          nodes: 900,
          nps: 30000,
          timeMs: 30,
          lines: <PvLineDto>[
            PvLineDto(
              multipv: 1,
              score: CentipawnScoreDto(value: 200),
              bound: 'exact',
              wdl: null,
              uciMoves: <String>['e2e4'],
              sanMoves: <String>['e4'],
            ),
          ],
          bestMoveUci: 'e2e4',
          ponderMoveUci: null,
          isComplete: true,
        ),
      ];
      await controller.pollOnce();
      expect(controller.latestEvaluation, isNull);
    });

    test(
      'NativeEngineService exposes cross-platform discovery diagnostics cleanly',
      () async {
        final NativeEngineService nativeService = NativeEngineService(
          nativeLibraryPath: _resolveNativeLibraryPath(),
        );
        final EngineDiscoveryReportDto report =
            await nativeService.discoverDiagnostics(
          candidates: const <String>[r'Z:\nonexistent\stockfish'],
        );
        expect(report.platform, isNotEmpty);
        expect(report.arch, isNotEmpty);
        expect(report.probedCandidates, isNotEmpty);
        expect(report.guidance, isNotEmpty);

        final EngineController nativeCtrl = EngineController(
          service: nativeService,
        );
        addTearDown(nativeCtrl.dispose);
        final EngineDiscoveryReportDto? ctrlReport =
            await nativeCtrl.refreshDiagnostics(
          candidates: const <String>[r'Z:\nonexistent\stockfish'],
        );
        expect(ctrlReport, isNotNull);
        expect(ctrlReport!.guidance, isNotEmpty);
      },
    );
  });
}
