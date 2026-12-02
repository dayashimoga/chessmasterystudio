import 'dart:async';

import 'package:flutter/material.dart';

import '../board/board_theme.dart';
import '../bridge/studio_bridge.dart';
import 'frame_budget_monitor.dart';

/// Stage 11.3 Frame-Budget Performance Profiler (`NFR-01`) & Optional 2.5D
/// Perspective Board Evaluation Panel (`ADR-0007`).
class Performance3dPanel extends StatelessWidget {
  const Performance3dPanel({
    super.key,
    required this.monitor,
    required this.bridge,
    required this.theme,
    required this.perspective3dMode,
    required this.onTogglePerspective3d,
    this.onClose,
  });

  final FrameBudgetMonitor monitor;
  final StudioBridge bridge;
  final StudioBoardTheme theme;
  final bool perspective3dMode;
  final ValueChanged<bool> onTogglePerspective3d;
  final VoidCallback? onClose;

  Future<void> _runCoreBenchmark() async {
    const String startFen =
        'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';
    final Stopwatch sw = Stopwatch();
    for (int i = 0; i < 8; i++) {
      sw
        ..reset()
        ..start();
      await bridge.validatePositionFen(startFen);
      sw.stop();
      monitor.recordCoreTransactionMicros(sw.elapsedMicroseconds);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color mutedText = theme.panelText.withValues(alpha: 0.72);
    return ListenableBuilder(
      listenable: monitor,
      builder: (BuildContext context, _) {
        final FrameBudgetSnapshot snap = monitor.computeSnapshot();
        return Column(
          key: const ValueKey<String>('performance_3d_panel'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Performance & 3D Evaluation',
                    style: TextStyle(
                      color: theme.panelText,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (onClose != null)
                  IconButton(
                    key: const ValueKey<String>('perf_panel_close_button'),
                    onPressed: onClose,
                    icon: Icon(Icons.close, color: mutedText),
                    tooltip: 'Close Performance Panel',
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              key: const ValueKey<String>('perf_metrics_card'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: theme.panelSurface.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: (snap.meets60HzBudget ? Colors.green : Colors.orange)
                      .withValues(alpha: 0.5),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    snap.frameCount == 0
                        ? 'Frame Telemetry Ready (RepaintBoundary Active)'
                        : (snap.meets60HzBudget
                            ? '60Hz Frame Budget (<16.6ms P95): PASS'
                            : '60Hz Frame Budget: JANK DETECTED'),
                    style: TextStyle(
                      color: snap.meets60HzBudget ? Colors.green : Colors.orange,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Frames: ${snap.frameCount} (60Hz jank: ${snap.jank60HzCount}, 120Hz >8.3ms: ${snap.jank120HzCount})\n'
                    'Avg Build: ${snap.avgBuildMs.toStringAsFixed(2)} ms  •  '
                    'Avg Raster: ${snap.avgRasterMs.toStringAsFixed(2)} ms\n'
                    'P95 Total: ${snap.p95TotalMs.toStringAsFixed(2)} ms  •  '
                    'Max: ${snap.maxTotalMs.toStringAsFixed(2)} ms',
                    style: TextStyle(color: theme.panelText, fontSize: 11.5),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Rust FFI Probes (${snap.coreSampleCount}): '
                    'Avg ${(snap.avgCoreTxMicros / 1000.0).toStringAsFixed(3)} ms  •  '
                    'Max ${(snap.maxCoreTxMicros / 1000.0).toStringAsFixed(3)} ms',
                    style: TextStyle(color: mutedText, fontSize: 11.5),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                FilledButton.icon(
                  key: const ValueKey<String>('perf_run_benchmark_button'),
                  onPressed: () => unawaited(_runCoreBenchmark()),
                  icon: const Icon(Icons.speed_outlined, size: 18),
                  label: const Text('Run FFI Latency Benchmark'),
                ),
                OutlinedButton.icon(
                  key: const ValueKey<String>('perf_clear_samples_button'),
                  onPressed: monitor.clearSamples,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Reset Samples'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SwitchListTile.adaptive(
              key: const ValueKey<String>('perf_25d_toggle'),
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(
                '2.5D Perspective Board Mode (ADR-0007)',
                style: TextStyle(
                  color: theme.panelText,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              value: perspective3dMode,
              onChanged: onTogglePerspective3d,
            ),
            const SizedBox(height: 6),
            Container(
              key: const ValueKey<String>('perf_adr_0007_card'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: theme.panelSurface.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: mutedText.withValues(alpha: 0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'ADR-0007: 3D Board Rendering Evaluation',
                    style: TextStyle(
                      color: theme.panelText,
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '• Default: 2D Flutter CustomPainter + RepaintBoundary + mapEquals/setEquals guards (<8.3ms target).\n'
                    '• Optional: Pure-Flutter Matrix4 2.5D perspective tilt (0 extra binary dependencies).\n'
                    '• External WebGL/3D engines deferred to avoid shader fragmentation & preserve X-Ray clarity.',
                    style: TextStyle(color: theme.panelText, fontSize: 11.5),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
