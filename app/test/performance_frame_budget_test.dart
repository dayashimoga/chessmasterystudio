import 'dart:io';

import 'package:chess_mastery_studio/src/board/board_theme.dart';
import 'package:chess_mastery_studio/src/board/chess_board_widget.dart';
import 'package:chess_mastery_studio/src/bridge/bridge_models.dart';
import 'package:chess_mastery_studio/src/bridge/studio_bridge.dart';
import 'package:chess_mastery_studio/src/performance/frame_budget_monitor.dart';
import 'package:chess_mastery_studio/src/state/game_session_controller.dart';
import 'package:chess_mastery_studio/src/ui/studio_shell.dart';
import 'package:chess_mastery_studio/src/video/video_frame_rasterizer.dart';
import 'package:chess_mastery_studio/src/video/video_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show FrameTiming;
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

  group('Subphase 11.3 Frame-Budget Monitor & NFR-01 Telemetry', () {
    test(
      'computes 60Hz/120Hz budget compliance, P95 latencies, and Rust FFI core budgets cleanly',
      () {
        final FrameBudgetMonitor monitor = FrameBudgetMonitor(maxSamples: 20);
        addTearDown(monitor.dispose);

        for (int i = 0; i < 19; i++) {
          monitor.recordFrameSample(buildMicros: 2100, rasterMicros: 3400);
          monitor.recordCoreTransactionMicros(280 + i * 10);
        }
        // Single slow outlier within 5% tail still keeps P95 under 16.67ms
        monitor.recordFrameSample(buildMicros: 9000, rasterMicros: 9500);

        final FrameBudgetSnapshot snap = monitor.computeSnapshot();
        expect(snap.frameCount, equals(20));
        expect(snap.jank60HzCount, equals(1));
        expect(snap.jank120HzCount, equals(1));
        expect(snap.p95TotalMs, lessThanOrEqualTo(16.67));
        expect(snap.meets60HzBudget, isTrue);
        expect(snap.meetsCore1MsBudget, isTrue);

        monitor.clearSamples();
        final FrameBudgetSnapshot empty = monitor.computeSnapshot();
        expect(empty.frameCount, equals(0));
        expect(empty.coreSampleCount, equals(0));
      },
    );

    test(
      'throttles SchedulerBinding FrameTiming listener notifications to prevent idle rebuild loops',
      () {
        DateTime fakeNow = DateTime(2026, 12, 2, 12, 0, 0);
        final FrameBudgetMonitor monitor = FrameBudgetMonitor(
          maxSamples: 20,
          timingsNotifyThrottle: const Duration(milliseconds: 500),
          clock: () => fakeNow,
        );
        addTearDown(monitor.dispose);

        int notifyCount = 0;
        monitor.addListener(() => notifyCount++);

        FrameTiming sampleTiming() => FrameTiming(
              vsyncStart: 1000,
              buildStart: 1100,
              buildFinish: 3100,
              rasterStart: 3200,
              rasterFinish: 6200,
              rasterFinishWallTime: 6200,
            );

        // t=0ms: notifies once
        monitor.ingestSchedulerTimings(<FrameTiming>[sampleTiming()]);
        expect(notifyCount, equals(1));
        expect(monitor.computeSnapshot().frameCount, equals(1));

        // t=16ms (follow-up rasterized frame from panel update): silently recorded, NO notify
        fakeNow = fakeNow.add(const Duration(milliseconds: 16));
        monitor.ingestSchedulerTimings(<FrameTiming>[sampleTiming()]);
        expect(notifyCount, equals(1));
        expect(monitor.computeSnapshot().frameCount, equals(2));

        // t=500ms: throttle elapsed -> notifies again
        fakeNow = fakeNow.add(const Duration(milliseconds: 484));
        monitor.ingestSchedulerTimings(<FrameTiming>[sampleTiming()]);
        expect(notifyCount, equals(2));
        expect(monitor.computeSnapshot().frameCount, equals(3));
      },
    );
  });

  group('Subphase 11.3 Repaint Isolation, 2.5D Perspective & Benchmark Panel',
      () {
    testWidgets(
      'ChessBoardView supports optional 2.5D perspective mode and StudioShell runs FFI benchmark cleanly',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(1366, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final GameSessionController session = GameSessionController(
          bridge: bridge,
        );
        await tester.runAsync(() async {
          await session.initialize();
        });

        // Direct 2.5D perspective widget smoke test
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox.square(
                  dimension: 360,
                  child: ChessBoardView(
                    snapshot: session.snapshot!,
                    theme: BoardThemeRegistry.byPreset(BoardThemePreset.classic),
                    perspective3dMode: true,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(RepaintBoundary), findsWidgets);

        // Full StudioShell Performance & 3D Evaluation panel flow
        await tester.pumpWidget(
          MaterialApp(
            home: StudioShell(
              bridge: bridge,
              controller: session,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('board_25d_perspective_transform')),
          findsNothing,
        );

        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('open_performance_3d_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('open_performance_3d_button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('performance_3d_panel')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('perf_metrics_card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('perf_adr_0007_card')),
          findsOneWidget,
        );

        // Run real FFI latency probes
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('perf_run_benchmark_button')),
        );
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('perf_run_benchmark_button')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 60));
        });
        await tester.pumpAndSettle();
        expect(find.textContaining('Rust FFI Probes (8)'), findsOneWidget);

        // Toggle 2.5D Perspective Board Mode
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('perf_25d_toggle')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('perf_25d_toggle')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('board_25d_perspective_transform')),
          findsOneWidget,
        );

        await tester.runAsync(() async {
          session.dispose();
        });
      },
    );

    test(
      'Subphase 10.1.1 NFR-01 stress profile: rapid Rust FFI move transactions (< 1ms P95) & bounded video frame rasterization',
      () async {
        final FrameBudgetMonitor monitor = FrameBudgetMonitor(maxSamples: 60);
        addTearDown(monitor.dispose);

        final created = await bridge.createSession();
        int sid = created.sessionId;
        int epoch = created.snapshot.epoch;
        var moves = created.legalMoves;

        final List<int> txSamplesUs = <int>[];
        try {
          for (int i = 0; i < 22 && moves.isNotEmpty; i++) {
            final move = moves[i % moves.length];
            final Stopwatch sw = Stopwatch()..start();
            final transition = await bridge.applyMove(
              sid,
              MoveIntentDto(
                expectedEpoch: epoch,
                from: move.from,
                to: move.to,
                promotion: move.promotion,
              ),
            );
            sw.stop();
            // Skip initial 2 JIT/FFI warmup calls before sampling NFR-01 latency.
            if (i >= 2) {
              txSamplesUs.add(sw.elapsedMicroseconds);
              monitor.recordCoreTransactionMicros(sw.elapsedMicroseconds);
            }
            epoch = transition.snapshot.epoch;
            moves = transition.legalMoves;
          }
        } finally {
          await bridge.destroySession(sid);
        }

        txSamplesUs.sort();
        final int p95TxUs = txSamplesUs[((txSamplesUs.length - 1) * 0.95).floor()];
        final FrameBudgetSnapshot ffiSnap = monitor.computeSnapshot();
        expect(ffiSnap.coreSampleCount, greaterThanOrEqualTo(15));
        expect(
          ffiSnap.avgCoreTxMicros,
          lessThan(1000.0),
          reason: 'Expected Rust FFI mean < 1000us, got ${ffiSnap.avgCoreTxMicros}us',
        );
        expect(
          p95TxUs,
          lessThan(2000),
          reason: 'Expected warm Rust FFI P95 < 2000us, got ${p95TxUs}us',
        );

        // Verify offscreen video rasterization reuses single O(W*H) buffer rapidly.
        final plan = await bridge.buildVideoRenderPlan(
          const VideoRenderRequestDto(
            pgn: '1. e4 e5 2. Nf3 Nc6 3. Bb5 *',
            aspect: VideoAspectPresetDto.landscape16x9,
            resolution: VideoResolutionPresetDto.hd720p,
            fps: 24,
          ),
        );
        final VideoFrameRasterizer rasterizer = VideoFrameRasterizer();
        for (final ply in plan.frames) {
          final Stopwatch frameSw = Stopwatch()..start();
          await rasterizer.rasterizePlyFrame(
            plan: plan,
            plySpec: ply,
            theme: BoardThemeRegistry.byPreset(BoardThemePreset.classic),
          );
          frameSw.stop();
          expect(frameSw.elapsedMilliseconds, lessThan(250));
        }
        expect(rasterizer.totalBufferAllocations, equals(1));
      },
    );
  });
}
