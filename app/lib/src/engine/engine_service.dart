import 'engine_models.dart';
import 'engine_service_native.dart'
    if (dart.library.js_interop) 'engine_service_web.dart'
    as platform_engine;

/// Connected engine session descriptor returned by [`EngineService.connect`].
class EngineConnectionResult {
  const EngineConnectionResult({
    required this.engineId,
    required this.status,
  });

  final int engineId;
  final EngineStatusReportDto status;
}

/// Poll snapshot containing updated status and newly arrived evaluations.
class EnginePollResult {
  const EnginePollResult({
    required this.status,
    required this.evaluations,
  });

  final EngineStatusReportDto status;
  final List<EngineEvaluationDto> evaluations;
}

/// Platform-neutral UCI engine adapter (`dart:ffi` child process on native,
/// `stockfish_worker.js` + `studio_ffi.wasm` `UciStateMachine` on Web).
abstract interface class EngineService {
  Future<EngineConnectionResult> connect({
    String? binaryPath,
    List<String> candidates = const <String>[],
    EngineOptionsDto options = const EngineOptionsDto(),
    String? stockfishWorkerScriptUrl,
  });

  Future<void> requestSearch({
    required int engineId,
    required int sessionId,
    required int stateEpoch,
    required String fen,
    int multipv = 1,
    SearchLimitDto limit = const DepthLimitDto(14),
    bool analyseMode = true,
  });

  Future<void> cancelStaleEpoch(int engineId, int currentEpoch);

  Future<EnginePollResult> poll(int engineId);

  Future<void> disconnect(int engineId);
}

/// Optional cross-platform binary discovery & diagnostics interface implemented
/// by native FFI and WebWorker production engine services.
abstract interface class EngineDiagnosticsProvider implements EngineService {
  Future<EngineDiscoveryReportDto> discoverDiagnostics({
    String? binaryPath,
    List<String> candidates = const <String>[],
  });
}

EngineService createEngineService({String? nativeLibraryPath}) {
  return platform_engine.createPlatformEngineService(
    nativeLibraryPath: nativeLibraryPath,
  );
}
