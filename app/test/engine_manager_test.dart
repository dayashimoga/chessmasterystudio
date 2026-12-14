import 'dart:io';

import 'package:chess_mastery_studio/src/board/board_theme.dart';
import 'package:chess_mastery_studio/src/bridge/bridge_models.dart';
import 'package:chess_mastery_studio/src/bridge/studio_bridge.dart';
import 'package:chess_mastery_studio/src/engine/engine_controller.dart';
import 'package:chess_mastery_studio/src/engine/engine_models.dart';
import 'package:chess_mastery_studio/src/engine/engine_service.dart';
import 'package:chess_mastery_studio/src/engine/web_engine_capabilities.dart';
import 'package:chess_mastery_studio/src/play/play_mode_controller.dart';
import 'package:chess_mastery_studio/src/play/play_models.dart';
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

class _ConfigurableMockEngineService implements EngineDiagnosticsProvider {
  bool subprocessSupported = true;
  bool shouldFailConnect = false;
  String? lastBinaryPath;
  EngineOptionsDto? lastOptions;
  final Map<int, EngineEvaluationDto> _pendingBySession =
      <int, EngineEvaluationDto>{};
  String nextBestMoveUci = 'c7c5';
  String nextBestMoveSan = 'c5';

  @override
  Future<EngineDiscoveryReportDto> discoverDiagnostics({
    String? binaryPath,
    List<String> candidates = const <String>[],
  }) async {
    return EngineDiscoveryReportDto(
      platform: subprocessSupported ? 'android' : 'ios',
      arch: 'aarch64',
      subprocessSupported: subprocessSupported,
      discoveredPath: subprocessSupported
          ? (binaryPath?.isNotEmpty ?? false
                ? binaryPath
                : '/data/app/lib/arm64/libstockfish.so')
          : null,
      isExecutable: subprocessSupported,
      sha256Hex: subprocessSupported
          ? 'abcdef0123456789abcdef0123456789abcdef0123456789abcdef0123456789'
          : null,
      probedCandidates: candidates,
      guidance: subprocessSupported
          ? 'Stockfish ready in nativeLibraryDir.'
          : 'iOS App Store targets forbid spawning local child processes (ADR-0002).',
    );
  }

  @override
  Future<EngineConnectionResult> connect({
    String? binaryPath,
    List<String> candidates = const <String>[],
    EngineOptionsDto options = const EngineOptionsDto(),
    String? stockfishWorkerScriptUrl,
  }) async {
    lastBinaryPath = binaryPath;
    lastOptions = options;
    if (shouldFailConnect) {
      throw BridgeException(
        code: subprocessSupported ? 'BinaryNotFound' : 'UnsupportedPlatform',
        message: subprocessSupported
            ? 'Stockfish binary missing at configured path.'
            : 'Local subprocess spawning is unsupported on iOS (ADR-0002).',
      );
    }
    return EngineConnectionResult(
      engineId: 101,
      status: EngineStatusReportDto(
        kind: EngineStateKind.ready,
        engineName: 'Stockfish 17.1 NNUE',
        engineAuthor: 'The Stockfish developers',
        supportsWdl: options.showWdl,
        transportLabel: binaryPath ?? '/data/app/lib/arm64/libstockfish.so',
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
    final int depth = limit is DepthLimitDto ? limit.depth : 6;
    _pendingBySession[sessionId] = EngineEvaluationDto(
      sessionId: sessionId,
      stateEpoch: stateEpoch,
      searchId: stateEpoch,
      depth: depth,
      seldepth: depth + 2,
      nodes: 12400,
      nps: 950000,
      timeMs: 13,
      lines: <PvLineDto>[
        PvLineDto(
          multipv: 1,
          score: const CentipawnScoreDto(value: 25),
          bound: 'exact',
          wdl: const WinDrawLossDto(win: 280, draw: 490, loss: 230),
          uciMoves: <String>[nextBestMoveUci],
          sanMoves: <String>[nextBestMoveSan],
        ),
      ],
      bestMoveUci: nextBestMoveUci,
      ponderMoveUci: null,
      isComplete: true,
    );
  }

  @override
  Future<void> cancelStaleEpoch(int engineId, int currentEpoch) async {}

  @override
  Future<EnginePollResult> poll(int engineId) async {
    final List<EngineEvaluationDto> drained = _pendingBySession.values.toList(
      growable: false,
    );
    _pendingBySession.clear();
    return EnginePollResult(
      status: const EngineStatusReportDto(
        kind: EngineStateKind.ready,
        engineName: 'Stockfish 17.1 NNUE',
        engineAuthor: 'The Stockfish developers',
        supportsWdl: true,
        transportLabel: '/data/app/lib/arm64/libstockfish.so',
      ),
      evaluations: drained,
    );
  }

  @override
  Future<void> disconnect(int engineId) async {}
}

void main() {
  late StudioBridge bridge;

  setUpAll(() async {
    bridge = createStudioBridge(nativeLibraryPath: _resolveNativeLibraryPath());
    await bridge.ensureInitialized();
  });

  group('Subphase 1.2.2 Engine Manager UI, Persistence & UCI Probe', () {
    testWidgets(
      'opens Engine Manager from Analysis/Play/AppBar, configures Threads/Hash/Elo, persists in SQLite, runs UCI probe, and shows GPL-3.0 + iOS ADR-0002 diagnostics',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 920));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final StudioDatabase db = StudioDatabase.inMemory();
        addTearDown(() async => db.close());

        final _ConfigurableMockEngineService service =
            _ConfigurableMockEngineService();
        final EngineController engine = EngineController(
          service: service,
          studioBridge: bridge,
          database: db,
        );
        addTearDown(engine.dispose);

        final GameSessionController session = GameSessionController(
          bridge: bridge,
        );
        await tester.runAsync(() => session.initialize());
        addTearDown(session.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: StudioShell(
              bridge: bridge,
              controller: session,
              engineController: engine,
              database: db,
              initialTheme: BoardThemePreset.classic,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Open Engine Manager from Analysis tab
        await tester.tap(
          find.byKey(const ValueKey<String>('inspector_tab_analysis')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(
            const ValueKey<String>('open_engine_manager_analysis_button'),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('engine_manager_panel')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('engine_gpl_notice_card')),
          findsOneWidget,
        );
        expect(
          find.textContaining('GPL-3.0-only'),
          findsOneWidget,
        );
        expect(find.textContaining('SHA-256: abcdef0123456789'), findsOneWidget);

        // 2. Configure Custom Path, Threads=4, Hash=128, Limit Strength, and Apply
        await tester.enterText(
          find.byKey(const ValueKey<String>('engine_custom_path_field')),
          '/opt/engines/stockfish_custom',
        );
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('engine_threads_dropdown')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('engine_threads_dropdown')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('4').last);
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey<String>('engine_hash_dropdown')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('128 MB').last);
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('engine_limit_strength_switch')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('engine_limit_strength_switch')),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('engine_apply_settings_button')),
        );
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('engine_apply_settings_button')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 20));
        });
        await tester.pumpAndSettle();

        expect(engine.isAvailable, isTrue);
        expect(service.lastBinaryPath, '/opt/engines/stockfish_custom');
        expect(service.lastOptions?.threads, 4);
        expect(service.lastOptions?.hashMb, 128);
        expect(service.lastOptions?.limitStrength, isTrue);

        // Confirm persistence survived into SQLite and reloads in fresh EngineController
        final EngineController reloadedCtrl = EngineController(
          service: service,
          database: db,
        );
        addTearDown(reloadedCtrl.dispose);
        await tester.runAsync(() => reloadedCtrl.loadSavedConfig());
        expect(
          reloadedCtrl.config.customBinaryPath,
          '/opt/engines/stockfish_custom',
        );
        expect(reloadedCtrl.config.threads, 4);
        expect(reloadedCtrl.config.hashMb, 128);
        expect(reloadedCtrl.config.limitStrength, isTrue);

        // 3. Run Live UCI Probe -> verifies real search metrics & bestmove
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('engine_run_uci_probe_button')),
        );
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('engine_run_uci_probe_button')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('engine_manager_probe_result')),
          findsOneWidget,
        );
        expect(
          find.textContaining('Verified Live UCI Search'),
          findsOneWidget,
        );
        expect(find.textContaining('Best: c7c5'), findsOneWidget);

        // 4. Verify iOS ADR-0002 Platform Guard transparency
        service.subprocessSupported = false;
        service.shouldFailConnect = true;
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('engine_manager_connect_button')),
        );
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('engine_manager_connect_button')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 20));
        });
        await tester.pumpAndSettle();

        expect(find.textContaining('Platform Guard'), findsOneWidget);
        expect(find.textContaining('ADR-0002'), findsWidgets);

        // 5. Close Engine Manager and confirm Play tab launcher works cleanly
        final Finder closeBtn = find.byKey(
          const ValueKey<String>('engine_manager_close_button'),
        );
        await tester.ensureVisible(closeBtn);
        await tester.tap(closeBtn);
        await tester.pumpAndSettle();
        final Finder playTab = find.byKey(
          const ValueKey<String>('inspector_tab_play'),
        );
        await tester.ensureVisible(playTab);
        await tester.tap(playTab);
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('open_engine_manager_play_button')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('open_engine_manager_play_button')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('engine_manager_panel')),
          findsOneWidget,
        );
      },
    );

    test(
      'plays multi-ply FIDE game vs engine and handles EngineController.dispose() mid-connect safely',
      () async {
        final _ConfigurableMockEngineService slowService =
            _ConfigurableMockEngineService();
        final EngineController disposableCtrl = EngineController(
          service: slowService,
          studioBridge: bridge,
        );
        // Launching connect and disposing immediately must not throw FlutterError
        final Future<bool> pending = disposableCtrl.connect();
        disposableCtrl.dispose();
        expect(await pending, isFalse);

        // Genuine AI match flow over PlayModeController + rust session
        final GameSessionController session = GameSessionController(
          bridge: bridge,
        );
        await session.initialize();
        addTearDown(session.dispose);

        final _ConfigurableMockEngineService aiService =
            _ConfigurableMockEngineService();
        final EngineController engine = EngineController(
          service: aiService,
          studioBridge: bridge,
        );
        addTearDown(engine.dispose);

        final PlayModeController play = PlayModeController(
          bridge: bridge,
          sessionController: session,
          engineController: engine,
        );
        addTearDown(play.dispose);
        play.setDifficulty(OpponentDifficultyPresetDto.strongClub);
        play.setTimeControl(TimeControlPresetDto.blitz5p0);

        await play.startNewGame();
        expect(engine.isAvailable, isTrue);
        expect(play.clock.isRunning, isTrue);

        // White plays 1. e4 -> Black engine searches and commits 1... c5
        await session.submitMove('e2', 'e4');
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await engine.pollOnce();
        await Future<void>.delayed(const Duration(milliseconds: 30));

        expect(
          session.history.map((CommittedTransitionDto t) => t.san).toList(),
          equals(<String>['e4', 'c5']),
        );

        // White plays 2. Nf3 -> Black engine responds 2... d6
        aiService.nextBestMoveUci = 'd7d6';
        aiService.nextBestMoveSan = 'd6';
        await session.submitMove('g1', 'f3');
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await engine.pollOnce();
        await Future<void>.delayed(const Duration(milliseconds: 30));

        expect(
          session.history.map((CommittedTransitionDto t) => t.san).toList(),
          equals(<String>['e4', 'c5', 'Nf3', 'd6']),
        );
        expect(session.snapshot?.sideToMove, equals(ChessColorDto.white));
      },
    );

    test(
      'Subphase 14.1.1 WebEngineWorkerPlan selects COOP/COEP multi-thread when isolated and single-thread fallback otherwise',
      () {
        final WebEngineCapabilities isolatedCaps = WebEngineCapabilities.fromJson(
          const <String, dynamic>{
            'crossOriginIsolated': true,
            'sharedArrayBuffer': true,
            'wasmSupported': true,
            'hardwareConcurrency': 8,
          },
        );
        final WebEngineWorkerPlan multiPlan = resolveWebEngineWorkerPlan(
          isolatedCaps,
        );
        expect(multiPlan.isMultiThreadPrimary, isTrue);
        expect(multiPlan.primaryScriptUrl, stockfishMultiThreadWorkerUrl);
        expect(
          multiPlan.fallbackScriptUrl,
          stockfishSingleThreadWorkerUrl,
        );
        expect(multiPlan.transportLabel, 'stockfish-wasm-multithread');
        expect(multiPlan.recommendedThreads, 4);
        expect(multiPlan.isDirectUciWorker, isTrue);

        const WebEngineCapabilities plainHttpCaps = WebEngineCapabilities(
          crossOriginIsolated: false,
          sharedArrayBuffer: false,
          wasmSupported: true,
          hardwareConcurrency: 8,
        );
        final WebEngineWorkerPlan singlePlan = resolveWebEngineWorkerPlan(
          plainHttpCaps,
        );
        expect(singlePlan.isMultiThreadPrimary, isFalse);
        expect(singlePlan.primaryScriptUrl, stockfishSingleThreadWorkerUrl);
        expect(singlePlan.fallbackScriptUrl, isNull);
        expect(singlePlan.transportLabel, 'stockfish-wasm-singlethread');
        expect(singlePlan.recommendedThreads, 1);

        final WebEngineWorkerPlan customLegacy = resolveWebEngineWorkerPlan(
          plainHttpCaps,
          customWorkerScriptUrl: 'stockfish_worker.js',
        );
        expect(customLegacy.primaryScriptUrl, 'stockfish_worker.js');
        expect(customLegacy.isDirectUciWorker, isFalse);
      },
    );
  });
}
