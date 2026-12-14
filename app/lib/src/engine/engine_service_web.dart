import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import '../bridge/bridge_models.dart';
import '../bridge/studio_bridge.dart';
import 'engine_models.dart';
import 'engine_service.dart';

@JS('chessStudioWasm.init')
external JSPromise<JSAny?> _wasmInit(JSString wasmUrl);

@JS('chessStudioWasm.uciCreate')
external JSString _wasmUciCreate(JSString configJson, JSNumber nowMs);

@JS('chessStudioWasm.uciOnLine')
external JSString _wasmUciOnLine(
  JSNumber midLo,
  JSNumber midHi,
  JSString line,
  JSNumber nowMs,
);

@JS('chessStudioWasm.uciRequestSearch')
external JSString _wasmUciRequestSearch(
  JSNumber midLo,
  JSNumber midHi,
  JSString reqJson,
  JSNumber nowMs,
);

@JS('chessStudioWasm.uciCancelEpoch')
external JSString _wasmUciCancelEpoch(
  JSNumber midLo,
  JSNumber midHi,
  JSNumber epLo,
  JSNumber epHi,
  JSNumber nowMs,
);

@JS('chessStudioWasm.uciCheckWatchdog')
external JSString _wasmUciCheckWatchdog(
  JSNumber midLo,
  JSNumber midHi,
  JSNumber nowMs,
);

@JS('chessStudioWasm.uciDestroy')
external JSString _wasmUciDestroy(JSNumber midLo, JSNumber midHi);

@JS('Worker')
extension type _JsWorker._(JSObject _) implements JSObject {
  external factory _JsWorker(JSString scriptUrl);
  external void postMessage(JSAny? message);
  external void terminate();
  external set onmessage(JSFunction? handler);
  external set onerror(JSFunction? handler);
}

class _WebWorkerSession {
  _WebWorkerSession({
    required this.machineId,
    required this.worker,
    required this.status,
  });

  final int machineId;
  final _JsWorker worker;
  EngineStatusReportDto status;
  final Queue<EngineEvaluationDto> pendingEvaluations =
      Queue<EngineEvaluationDto>();
}

/// WebAssembly Stockfish Worker bridge routing every incoming/outgoing line
/// strictly through Rust `engine_uci::UciStateMachine` in `studio_ffi.wasm`.
class WebEngineService implements EngineService, EngineDiagnosticsProvider {
  final Map<int, _WebWorkerSession> _sessions = <int, _WebWorkerSession>{};
  final Stopwatch _clock = Stopwatch()..start();

  static (int, int) _splitU64(int value) {
    final int lo = value & 0xFFFFFFFF;
    final int hi = (value ~/ 0x100000000) & 0xFFFFFFFF;
    return (lo, hi);
  }

  int _nowMs() => _clock.elapsedMilliseconds;

  @override
  Future<EngineConnectionResult> connect({
    String? binaryPath,
    List<String> candidates = const <String>[],
    EngineOptionsDto options = const EngineOptionsDto(),
    String? stockfishWorkerScriptUrl,
  }) async {
    await _wasmInit('assets/assets/wasm/studio_ffi.wasm'.toJS).toDart;

    final String cfgJson = jsonEncode(<String, dynamic>{
      'options': options.toJson(),
      'transport_label': 'stockfish-web-worker',
    });
    final String rawCreated = _wasmUciCreate(cfgJson.toJS, _nowMs().toJS).toDart;
    final Map<String, dynamic> created = decodeBridgeEnvelope(
      rawCreated,
      (dynamic d) => d as Map<String, dynamic>,
    );
    final int machineId = created['machine_id'] as int;
    final Map<String, dynamic> initStep =
        created['step'] as Map<String, dynamic>;
    final EngineStatusReportDto initStatus = EngineStatusReportDto.fromJson(
      initStep['status'] as Map<String, dynamic>,
    );

    final Completer<EngineConnectionResult> readyCompleter =
        Completer<EngineConnectionResult>();
    final _JsWorker worker = _JsWorker('stockfish_worker.js'.toJS);
    final _WebWorkerSession session = _WebWorkerSession(
      machineId: machineId,
      worker: worker,
      status: initStatus,
    );
    _sessions[machineId] = session;

    worker.onmessage = ((JSObject event) {
      final JSAny? rawData = event.getProperty<JSAny?>('data'.toJS);
      if (rawData == null || !rawData.isA<JSObject>()) return;
      final JSObject data = rawData as JSObject;
      final String? msgType =
          (data.getProperty<JSAny?>('type'.toJS) as JSString?)?.toDart;

      if (msgType == 'ready') {
        final List<String> cmds = (initStep['outgoing_commands'] as List<dynamic>)
            .cast<String>();
        for (final String cmd in cmds) {
          worker.postMessage(
            <String, Object?>{'type': 'uci', 'command': cmd}.jsify(),
          );
        }
        return;
      }

      if (msgType == 'unavailable') {
        final String reason =
            (data.getProperty<JSAny?>('reason'.toJS) as JSString?)?.toDart ??
                'Stockfish WASM worker unavailable.';
        if (!readyCompleter.isCompleted) {
          disconnect(machineId);
          readyCompleter.completeError(
            BridgeException(code: 'BinaryNotFound', message: reason),
          );
        } else {
          session.status = EngineStatusReportDto(
            kind: EngineStateKind.failed,
            failureMessage: reason,
          );
        }
        return;
      }

      if (msgType == 'uci') {
        final String line =
            (data.getProperty<JSAny?>('line'.toJS) as JSString?)?.toDart ?? '';
        final (int lo, int hi) = _splitU64(machineId);
        final String rawStep = _wasmUciOnLine(
          lo.toJS,
          hi.toJS,
          line.toJS,
          _nowMs().toJS,
        ).toDart;
        try {
          final Map<String, dynamic> step = decodeBridgeEnvelope(
            rawStep,
            (dynamic d) => d as Map<String, dynamic>,
          );
          session.status = EngineStatusReportDto.fromJson(
            step['status'] as Map<String, dynamic>,
          );
          if (step['evaluation'] != null) {
            session.pendingEvaluations.add(
              EngineEvaluationDto.fromJson(
                step['evaluation'] as Map<String, dynamic>,
              ),
            );
          }
          final List<String> outgoing =
              (step['outgoing_commands'] as List<dynamic>).cast<String>();
          for (final String cmd in outgoing) {
            worker.postMessage(
              <String, Object?>{'type': 'uci', 'command': cmd}.jsify(),
            );
          }
          if (!readyCompleter.isCompleted && session.status.isReadyOrSearching) {
            readyCompleter.complete(
              EngineConnectionResult(
                engineId: machineId,
                status: session.status,
              ),
            );
          }
        } catch (e) {
          if (!readyCompleter.isCompleted) {
            readyCompleter.completeError(e);
          }
        }
      }
    }).toJS;

    worker.onerror = ((JSObject _) {
      if (!readyCompleter.isCompleted) {
        disconnect(machineId);
        readyCompleter.completeError(
          const BridgeException(
            code: 'ProcessSpawnFailed',
            message: 'WebWorker failed to initialize Stockfish.',
          ),
        );
      }
    }).toJS;

    worker.postMessage(
      <String, Object?>{
        'type': 'init',
        'stockfishScriptUrl': stockfishWorkerScriptUrl ?? '',
      }.jsify(),
    );

    return readyCompleter.future.timeout(
      const Duration(seconds: 5),
      onTimeout: () {
        disconnect(machineId);
        throw const BridgeException(
          code: 'HandshakeTimeout',
          message: 'Timed out waiting for Stockfish WebWorker handshake.',
        );
      },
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
    final _WebWorkerSession? session = _sessions[engineId];
    if (session == null) {
      throw BridgeException(
        code: 'InvalidEngineId',
        message: 'Unknown WebWorker engine_id $engineId',
      );
    }
    final (int lo, int hi) = _splitU64(engineId);
    final String reqJson = jsonEncode(<String, dynamic>{
      'session_id': sessionId,
      'state_epoch': stateEpoch,
      'fen': fen,
      'multipv': multipv,
      'limit': limit.toJson(),
      'analyse_mode': analyseMode,
    });
    final String raw = _wasmUciRequestSearch(
      lo.toJS,
      hi.toJS,
      reqJson.toJS,
      _nowMs().toJS,
    ).toDart;
    final Map<String, dynamic> step = decodeBridgeEnvelope(
      raw,
      (dynamic d) => d as Map<String, dynamic>,
    );
    session.status = EngineStatusReportDto.fromJson(
      step['status'] as Map<String, dynamic>,
    );
    for (final String cmd in (step['outgoing_commands'] as List<dynamic>).cast<String>()) {
      session.worker.postMessage(
        <String, Object?>{'type': 'uci', 'command': cmd}.jsify(),
      );
    }
  }

  @override
  Future<void> cancelStaleEpoch(int engineId, int currentEpoch) async {
    final _WebWorkerSession? session = _sessions[engineId];
    if (session == null) return;
    final (int mLo, int mHi) = _splitU64(engineId);
    final (int eLo, int eHi) = _splitU64(currentEpoch);
    final String raw = _wasmUciCancelEpoch(
      mLo.toJS,
      mHi.toJS,
      eLo.toJS,
      eHi.toJS,
      _nowMs().toJS,
    ).toDart;
    final Map<String, dynamic> step = decodeBridgeEnvelope(
      raw,
      (dynamic d) => d as Map<String, dynamic>,
    );
    session.status = EngineStatusReportDto.fromJson(
      step['status'] as Map<String, dynamic>,
    );
    for (final String cmd in (step['outgoing_commands'] as List<dynamic>).cast<String>()) {
      session.worker.postMessage(
        <String, Object?>{'type': 'uci', 'command': cmd}.jsify(),
      );
    }
  }

  @override
  Future<EnginePollResult> poll(int engineId) async {
    final _WebWorkerSession? session = _sessions[engineId];
    if (session == null) {
      throw BridgeException(
        code: 'InvalidEngineId',
        message: 'Unknown WebWorker engine_id $engineId',
      );
    }
    final (int lo, int hi) = _splitU64(engineId);
    final String wdRaw = _wasmUciCheckWatchdog(
      lo.toJS,
      hi.toJS,
      _nowMs().toJS,
    ).toDart;
    session.status = EngineStatusReportDto.fromJson(
      decodeBridgeEnvelope(wdRaw, (dynamic d) => d as Map<String, dynamic>),
    );
    final List<EngineEvaluationDto> drained =
        session.pendingEvaluations.toList(growable: false);
    session.pendingEvaluations.clear();
    return EnginePollResult(status: session.status, evaluations: drained);
  }

  @override
  Future<void> disconnect(int engineId) async {
    final _WebWorkerSession? session = _sessions.remove(engineId);
    if (session == null) return;
    session.worker.terminate();
    final (int lo, int hi) = _splitU64(engineId);
    _wasmUciDestroy(lo.toJS, hi.toJS);
  }

  @override
  Future<EngineDiscoveryReportDto> discoverDiagnostics({
    String? binaryPath,
    List<String> candidates = const <String>[],
  }) async {
    return EngineDiscoveryReportDto(
      platform: 'web',
      arch: 'wasm32',
      subprocessSupported: false,
      discoveredPath: binaryPath,
      isExecutable: false,
      sha256Hex: null,
      probedCandidates: candidates.isNotEmpty
          ? candidates
          : const <String>['stockfish_worker.js'],
      guidance:
          'Web/PWA runs Stockfish inside an isolated WebWorker (stockfish_worker.js) communicating over UCI postMessage (ADR-0002). Configure a hosted/local Stockfish WASM worker bundle URL to enable live Web analysis.',
    );
  }
}

EngineService createPlatformEngineService({String? nativeLibraryPath}) {
  return WebEngineService();
}
