import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// Immutable timing sample for one Flutter UI build + raster frame.
class FrameBudgetSample {
  const FrameBudgetSample({
    required this.buildMicros,
    required this.rasterMicros,
    required this.totalMicros,
  });

  final int buildMicros;
  final int rasterMicros;
  final int totalMicros;

  double get buildMs => buildMicros / 1000.0;
  double get rasterMs => rasterMicros / 1000.0;
  double get totalMs => totalMicros / 1000.0;

  bool get exceeds60HzBudget => totalMicros > 16667;
  bool get exceeds120HzBudget => totalMicros > 8333;
}

/// Aggregated performance telemetry aligned with `ARCHITECTURE.md` §6.1
/// (`< 16.6 ms` 60fps baseline, `< 8.3 ms` 120Hz target, `< 1 ms` core transaction).
class FrameBudgetSnapshot {
  const FrameBudgetSnapshot({
    required this.frameCount,
    required this.jank60HzCount,
    required this.jank120HzCount,
    required this.avgBuildMs,
    required this.avgRasterMs,
    required this.p95TotalMs,
    required this.maxTotalMs,
    required this.coreSampleCount,
    required this.avgCoreTxMicros,
    required this.maxCoreTxMicros,
  });

  final int frameCount;
  final int jank60HzCount;
  final int jank120HzCount;
  final double avgBuildMs;
  final double avgRasterMs;
  final double p95TotalMs;
  final double maxTotalMs;
  final int coreSampleCount;
  final double avgCoreTxMicros;
  final int maxCoreTxMicros;

  bool get meets60HzBudget => frameCount == 0 || p95TotalMs <= 16.67;
  bool get meetsCore1MsBudget =>
      coreSampleCount == 0 || maxCoreTxMicros <= 1000;
}

/// Tracks Flutter frame timings (`SchedulerBinding`) and Rust FFI `chess_core`
/// transaction microsecond latencies across sliding windows (`NFR-01`).
class FrameBudgetMonitor extends ChangeNotifier {
  FrameBudgetMonitor({
    this.maxSamples = 120,
    this.timingsNotifyThrottle = const Duration(milliseconds: 500),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final int maxSamples;
  final Duration timingsNotifyThrottle;
  final DateTime Function() _clock;
  final ListQueue<FrameBudgetSample> _frames = ListQueue<FrameBudgetSample>();
  final ListQueue<int> _coreTxMicros = ListQueue<int>();

  bool _attached = false;
  bool _disposed = false;
  DateTime? _lastTimingsNotifyAt;

  bool get isAttachedToScheduler => _attached;

  void attachToScheduler() {
    if (_attached || _disposed) return;
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    _attached = true;
    notifyListeners();
  }

  void detachFromScheduler() {
    if (!_attached) return;
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    _attached = false;
    if (!_disposed) {
      notifyListeners();
    }
  }

  void _onTimings(List<FrameTiming> timings) {
    ingestSchedulerTimings(timings);
  }

  /// Records raw engine [FrameTiming] callbacks while throttling listener
  /// notifications so an open telemetry panel never triggers an idle
  /// frame -> timing -> rebuild feedback loop.
  @visibleForTesting
  void ingestSchedulerTimings(List<FrameTiming> timings) {
    if (_disposed || timings.isEmpty) return;
    for (final FrameTiming t in timings) {
      _pushFrame(
        FrameBudgetSample(
          buildMicros: t.buildDuration.inMicroseconds,
          rasterMicros: t.rasterDuration.inMicroseconds,
          totalMicros: t.totalSpan.inMicroseconds,
        ),
      );
    }
    if (!hasListeners) return;
    final DateTime now = _clock();
    if (_lastTimingsNotifyAt == null ||
        now.difference(_lastTimingsNotifyAt!) >= timingsNotifyThrottle) {
      _lastTimingsNotifyAt = now;
      notifyListeners();
    }
  }

  void recordFrameSample({
    required int buildMicros,
    required int rasterMicros,
    int? totalMicros,
  }) {
    final int resolvedTotal = totalMicros ?? (buildMicros + rasterMicros);
    _pushFrame(
      FrameBudgetSample(
        buildMicros: buildMicros,
        rasterMicros: rasterMicros,
        totalMicros: resolvedTotal,
      ),
    );
    if (!_disposed) notifyListeners();
  }

  void recordCoreTransactionMicros(int micros) {
    while (_coreTxMicros.length >= maxSamples) {
      _coreTxMicros.removeFirst();
    }
    _coreTxMicros.addLast(micros < 0 ? 0 : micros);
    if (!_disposed) notifyListeners();
  }

  void _pushFrame(FrameBudgetSample sample) {
    while (_frames.length >= maxSamples) {
      _frames.removeFirst();
    }
    _frames.addLast(sample);
  }

  void clearSamples() {
    _frames.clear();
    _coreTxMicros.clear();
    if (!_disposed) notifyListeners();
  }

  FrameBudgetSnapshot computeSnapshot() {
    final int n = _frames.length;
    double avgBuildMs = 0.0;
    double avgRasterMs = 0.0;
    double p95TotalMs = 0.0;
    double maxTotalMs = 0.0;
    int jank60 = 0;
    int jank120 = 0;

    if (n > 0) {
      int sumBuild = 0;
      int sumRaster = 0;
      final List<int> totals = <int>[];
      for (final FrameBudgetSample s in _frames) {
        sumBuild += s.buildMicros;
        sumRaster += s.rasterMicros;
        totals.add(s.totalMicros);
        if (s.exceeds60HzBudget) jank60++;
        if (s.exceeds120HzBudget) jank120++;
      }
      totals.sort();
      final int p95Idx = ((n - 1) * 0.95).floor().clamp(0, n - 1);
      avgBuildMs = (sumBuild / n) / 1000.0;
      avgRasterMs = (sumRaster / n) / 1000.0;
      p95TotalMs = totals[p95Idx] / 1000.0;
      maxTotalMs = totals.last / 1000.0;
    }

    final int cn = _coreTxMicros.length;
    double avgCoreUs = 0.0;
    int maxCoreUs = 0;
    if (cn > 0) {
      int sumUs = 0;
      for (final int u in _coreTxMicros) {
        sumUs += u;
        if (u > maxCoreUs) maxCoreUs = u;
      }
      avgCoreUs = sumUs / cn;
    }

    return FrameBudgetSnapshot(
      frameCount: n,
      jank60HzCount: jank60,
      jank120HzCount: jank120,
      avgBuildMs: avgBuildMs,
      avgRasterMs: avgRasterMs,
      p95TotalMs: p95TotalMs,
      maxTotalMs: maxTotalMs,
      coreSampleCount: cn,
      avgCoreTxMicros: avgCoreUs,
      maxCoreTxMicros: maxCoreUs,
    );
  }

  @override
  void dispose() {
    detachFromScheduler();
    _disposed = true;
    super.dispose();
  }
}
