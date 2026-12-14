/// Pure-Dart browser WebWorker capability & zero-config Stockfish WASM resolution
/// (`Subphase 14.1.1`: COOP/COEP multi-thread detection with single-thread fallback).
library;

class WebEngineCapabilities {
  const WebEngineCapabilities({
    this.crossOriginIsolated = false,
    this.sharedArrayBuffer = false,
    this.wasmSupported = false,
    this.hardwareConcurrency = 1,
  });

  factory WebEngineCapabilities.fromJson(Map<String, dynamic> json) {
    return WebEngineCapabilities(
      crossOriginIsolated: json['crossOriginIsolated'] as bool? ?? false,
      sharedArrayBuffer: json['sharedArrayBuffer'] as bool? ?? false,
      wasmSupported: json['wasmSupported'] as bool? ?? false,
      hardwareConcurrency:
          (json['hardwareConcurrency'] as num?)?.toInt().clamp(1, 32) ?? 1,
    );
  }

  final bool crossOriginIsolated;
  final bool sharedArrayBuffer;
  final bool wasmSupported;
  final int hardwareConcurrency;

  bool get multiThreadReady =>
      crossOriginIsolated && sharedArrayBuffer && wasmSupported;
}

class WebEngineWorkerPlan {
  const WebEngineWorkerPlan({
    required this.primaryScriptUrl,
    this.fallbackScriptUrl,
    required this.transportLabel,
    required this.recommendedThreads,
    required this.recommendedHashMb,
    required this.isMultiThreadPrimary,
    required this.isDirectUciWorker,
    required this.guidance,
  });

  final String primaryScriptUrl;
  final String? fallbackScriptUrl;
  final String transportLabel;
  final int recommendedThreads;
  final int recommendedHashMb;
  final bool isMultiThreadPrimary;
  final bool isDirectUciWorker;
  final String guidance;
}

const String stockfishMultiThreadWorkerUrl = 'stockfish/stockfish-19-lite.js';
const String stockfishSingleThreadWorkerUrl =
    'stockfish/stockfish-19-lite-single.js';

WebEngineWorkerPlan resolveWebEngineWorkerPlan(
  WebEngineCapabilities caps, {
  String? customWorkerScriptUrl,
  int requestedThreads = 1,
  int requestedHashMb = 64,
}) {
  final String custom = (customWorkerScriptUrl ?? '').trim();
  if (custom.isNotEmpty) {
    final bool directWorker = !custom.endsWith('stockfish_worker.js');
    return WebEngineWorkerPlan(
      primaryScriptUrl: custom,
      transportLabel: 'stockfish-web-worker-custom',
      recommendedThreads: caps.multiThreadReady
          ? requestedThreads.clamp(1, 4)
          : 1,
      recommendedHashMb: requestedHashMb.clamp(1, 128),
      isMultiThreadPrimary: caps.multiThreadReady,
      isDirectUciWorker: directWorker,
      guidance: 'Using configured Stockfish WebWorker script ($custom).',
    );
  }

  if (caps.multiThreadReady) {
    final int autoThreads = (caps.hardwareConcurrency ~/ 2).clamp(1, 4);
    final int effectiveThreads = requestedThreads > 1
        ? requestedThreads.clamp(1, 4)
        : autoThreads;
    return WebEngineWorkerPlan(
      primaryScriptUrl: stockfishMultiThreadWorkerUrl,
      fallbackScriptUrl: stockfishSingleThreadWorkerUrl,
      transportLabel: 'stockfish-wasm-multithread',
      recommendedThreads: effectiveThreads,
      recommendedHashMb: requestedHashMb.clamp(16, 64),
      isMultiThreadPrimary: true,
      isDirectUciWorker: true,
      guidance:
          'COOP/COEP cross-origin isolation active (SharedArrayBuffer available): running Multi-Thread NNUE Stockfish WASM ($effectiveThreads thread${effectiveThreads == 1 ? "" : "s"}) with single-thread fallback ready.',
    );
  }

  return WebEngineWorkerPlan(
    primaryScriptUrl: stockfishSingleThreadWorkerUrl,
    transportLabel: 'stockfish-wasm-singlethread',
    recommendedThreads: 1,
    recommendedHashMb: requestedHashMb.clamp(16, 32),
    isMultiThreadPrimary: false,
    isDirectUciWorker: true,
    guidance:
        'Single-Thread Stockfish 19 WASM fallback active (crossOriginIsolated=false — COOP/COEP headers absent; works zero-config on standard HTTP/HTTPS).',
  );
}
