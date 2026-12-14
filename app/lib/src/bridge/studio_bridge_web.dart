import 'dart:convert';
import 'dart:js_interop';

import '../adaptive/adaptive_models.dart';
import '../analysis/xray_models.dart';
import '../coach/coach_models.dart';
import '../curriculum/curriculum_models.dart';
import '../engine/engine_models.dart';
import '../labs/labs_models.dart';
import '../openings/master_games_models.dart';
import '../openings/prep_notebook_models.dart';
import '../openings/repertoire_models.dart';
import '../play/play_models.dart';
import '../review/review_models.dart';
import '../storage/storage_models.dart';
import '../video/video_models.dart';
import 'bridge_models.dart';
import 'studio_bridge.dart';

@JS('chessStudioWasm.init')
external JSPromise<JSAny?> _wasmInit(JSString wasmUrl);

@JS('chessStudioWasm.createSession')
external JSString _wasmCreateSession(JSString fen);

@JS('chessStudioWasm.destroySession')
external JSString _wasmDestroySession(JSNumber sidLo, JSNumber sidHi);

@JS('chessStudioWasm.snapshot')
external JSString _wasmSnapshot(JSNumber sidLo, JSNumber sidHi);

@JS('chessStudioWasm.legalMoves')
external JSString _wasmLegalMoves(JSNumber sidLo, JSNumber sidHi);

@JS('chessStudioWasm.applyMove')
external JSString _wasmApplyMove(
  JSNumber sidLo,
  JSNumber sidHi,
  JSString payloadJson,
);

@JS('chessStudioWasm.undo')
external JSString _wasmUndo(
  JSNumber sidLo,
  JSNumber sidHi,
  JSNumber epLo,
  JSNumber epHi,
);

@JS('chessStudioWasm.redo')
external JSString _wasmRedo(
  JSNumber sidLo,
  JSNumber sidHi,
  JSNumber epLo,
  JSNumber epHi,
  JSNumber childIndex,
);

@JS('chessStudioWasm.jumpToNode')
external JSString _wasmJumpToNode(
  JSNumber sidLo,
  JSNumber sidHi,
  JSNumber epLo,
  JSNumber epHi,
  JSNumber nodeId,
);

@JS('chessStudioWasm.previewFromSession')
external JSString _wasmPreviewFromSession(
  JSNumber sidLo,
  JSNumber sidHi,
  JSString payloadJson,
);

@JS('chessStudioWasm.previewFromFen')
external JSString _wasmPreviewFromFen(JSString payloadJson);

@JS('chessStudioWasm.parsePgn')
external JSString _wasmParsePgn(JSString pgn);

@JS('chessStudioWasm.nullMoveFen')
external JSString _wasmNullMoveFen(JSString fen);

@JS('chessStudioWasm.validatePositionFen')
external JSString _wasmValidatePositionFen(JSString fen);

@JS('chessStudioWasm.analyzePosition')
external JSString _wasmAnalyzePosition(JSString fen);

@JS('chessStudioWasm.getVariationTree')
external JSString _wasmGetVariationTree(JSNumber sidLo, JSNumber sidHi);

@JS('chessStudioWasm.promoteVariation')
external JSString _wasmPromoteVariation(
  JSNumber sidLo,
  JSNumber sidHi,
  JSNumber epLo,
  JSNumber epHi,
  JSNumber nodeId,
);

@JS('chessStudioWasm.deleteVariation')
external JSString _wasmDeleteVariation(
  JSNumber sidLo,
  JSNumber sidHi,
  JSNumber epLo,
  JSNumber epHi,
  JSNumber nodeId,
);

@JS('chessStudioWasm.setNodeComment')
external JSString _wasmSetNodeComment(
  JSNumber sidLo,
  JSNumber sidHi,
  JSNumber epLo,
  JSNumber epHi,
  JSNumber nodeId,
  JSString payloadJson,
);

@JS('chessStudioWasm.setNodeNags')
external JSString _wasmSetNodeNags(
  JSNumber sidLo,
  JSNumber sidHi,
  JSNumber epLo,
  JSNumber epHi,
  JSNumber nodeId,
  JSString payloadJson,
);

@JS('chessStudioWasm.listBuiltinCurriculum')
external JSString _wasmListBuiltinCurriculum();

@JS('chessStudioWasm.compileCurriculumModule')
external JSString _wasmCompileCurriculumModule(JSString moduleJson);

@JS('chessStudioWasm.startExercise')
external JSString _wasmStartExercise(JSString payloadJson);

@JS('chessStudioWasm.submitExerciseMove')
external JSString _wasmSubmitExerciseMove(
  JSNumber exLo,
  JSNumber exHi,
  JSString payloadJson,
);

@JS('chessStudioWasm.requestExerciseHint')
external JSString _wasmRequestExerciseHint(
  JSNumber exLo,
  JSNumber exHi,
  JSNumber maxLimit,
);

@JS('chessStudioWasm.destroyExercise')
external JSString _wasmDestroyExercise(JSNumber exLo, JSNumber exHi);

@JS('chessStudioWasm.evaluateCheckpoint')
external JSString _wasmEvaluateCheckpoint(JSString payloadJson);

@JS('chessStudioWasm.getStudyAtlas')
external JSString _wasmGetStudyAtlas(JSString completedModulesJson);

@JS('chessStudioWasm.explainPosition')
external JSString _wasmExplainPosition(JSString payloadJson);

@JS('chessStudioWasm.diagnoseCandidateMove')
external JSString _wasmDiagnoseCandidateMove(JSString payloadJson);

@JS('chessStudioWasm.rankCandidateMoves')
external JSString _wasmRankCandidateMoves(JSString payloadJson);

@JS('chessStudioWasm.buildLlmCoachPrompt')
external JSString _wasmBuildLlmCoachPrompt(JSString payloadJson);

@JS('chessStudioWasm.evaluateGmWorkflow')
external JSString _wasmEvaluateGmWorkflow(JSString payloadJson);

@JS('chessStudioWasm.selectStyleMove')
external JSString _wasmSelectStyleMove(JSString payloadJson);

@JS('chessStudioWasm.selectSparringMove')
external JSString _wasmSelectSparringMove(JSString payloadJson);

@JS('chessStudioWasm.evaluatePostGameReview')
external JSString _wasmEvaluatePostGameReview(JSString payloadJson);

@JS('chessStudioWasm.getVisualizationLabs')
external JSString _wasmGetVisualizationLabs();

@JS('chessStudioWasm.checkKnightHop')
external JSString _wasmCheckKnightHop(JSString payloadJson);

@JS('chessStudioWasm.gradeMemoryReconstruction')
external JSString _wasmGradeMemoryReconstruction(JSString payloadJson);

@JS('chessStudioWasm.listBuiltinRepertoires')
external JSString _wasmListBuiltinRepertoires();

@JS('chessStudioWasm.buildRepertoireFromPgn')
external JSString _wasmBuildRepertoireFromPgn(JSString payloadJson);

@JS('chessStudioWasm.addRepertoireMove')
external JSString _wasmAddRepertoireMove(JSString payloadJson);

@JS('chessStudioWasm.evaluateRepertoireDrill')
external JSString _wasmEvaluateRepertoireDrill(JSString payloadJson);

@JS('chessStudioWasm.listMasterGames')
external JSString _wasmListMasterGames(JSString payloadJson);

@JS('chessStudioWasm.inspectTablebasePosition')
external JSString _wasmInspectTablebasePosition(JSString payloadJson);

@JS('chessStudioWasm.parseTablebaseResponse')
external JSString _wasmParseTablebaseResponse(JSString payloadJson);

@JS('chessStudioWasm.sampleOpponentPrepPgn')
external JSString _wasmSampleOpponentPrepPgn();

@JS('chessStudioWasm.analyzeOpponentPgn')
external JSString _wasmAnalyzeOpponentPgn(JSString payloadJson);

@JS('chessStudioWasm.verifyDeepCalculation')
external JSString _wasmVerifyDeepCalculation(JSString payloadJson);

@JS('chessStudioWasm.validateStudyNote')
external JSString _wasmValidateStudyNote(JSString payloadJson);

@JS('chessStudioWasm.scheduleFsrsReview')
external JSString _wasmScheduleFsrsReview(JSString payloadJson);

@JS('chessStudioWasm.analyzeMistakeDna')
external JSString _wasmAnalyzeMistakeDna(JSString payloadJson);

@JS('chessStudioWasm.rankAdaptiveQueue')
external JSString _wasmRankAdaptiveQueue(JSString payloadJson);

@JS('chessStudioWasm.exportSyncBundle')
external JSString _wasmExportSyncBundle(JSString payloadJson);

@JS('chessStudioWasm.verifyAndMergeSyncBundle')
external JSString _wasmVerifyAndMergeSyncBundle(JSString payloadJson);

@JS('chessStudioWasm.buildVideoRenderPlan')
external JSString _wasmBuildVideoRenderPlan(JSString payloadJson);

@JS('chessStudioWasm.getCertificationOverview')
external JSString _wasmGetCertificationOverview(JSString payloadJson);

@JS('chessStudioWasm.evaluateCertificationExam')
external JSString _wasmEvaluateCertificationExam(JSString payloadJson);

@JS('chessStudioWasm.getTimedTacticalLadder')
external JSString _wasmGetTimedTacticalLadder();

@JS('chessStudioWasm.completeTimedTacticalRun')
external JSString _wasmCompleteTimedTacticalRun(JSString payloadJson);

/// Web WASM (`dart:js_interop` + `WebAssembly`) implementation of [`StudioBridge`].
class WebStudioBridge implements StudioBridge {
  bool _initialized = false;

  static (JSNumber, JSNumber) _splitU64(int value) {
    final lo = value & 0xFFFFFFFF;
    final hi = (value ~/ 0x100000000) & 0xFFFFFFFF;
    return (lo.toJS, hi.toJS);
  }

  @override
  Future<void> ensureInitialized() async {
    if (_initialized) return;
    await _wasmInit('assets/assets/wasm/studio_ffi.wasm'.toJS).toDart;
    _initialized = true;
  }

  @override
  Future<SessionCreatedDto> createSession({String? fen}) async {
    await ensureInitialized();
    final raw = _wasmCreateSession((fen ?? '').toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => SessionCreatedDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<bool> destroySession(int sessionId) async {
    await ensureInitialized();
    final (lo, hi) = _splitU64(sessionId);
    final raw = _wasmDestroySession(lo, hi).toDart;
    return decodeBridgeEnvelope(raw, (d) => d as bool);
  }

  @override
  Future<BoardSnapshotDto> snapshot(int sessionId) async {
    await ensureInitialized();
    final (lo, hi) = _splitU64(sessionId);
    final raw = _wasmSnapshot(lo, hi).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => BoardSnapshotDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<List<LegalMoveDto>> legalMoves(int sessionId) async {
    await ensureInitialized();
    final (lo, hi) = _splitU64(sessionId);
    final raw = _wasmLegalMoves(lo, hi).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => (d as List<dynamic>)
          .map((e) => LegalMoveDto.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
    );
  }

  @override
  Future<CommittedTransitionDto> applyMove(
    int sessionId,
    MoveIntentDto intent,
  ) async {
    await ensureInitialized();
    final (lo, hi) = _splitU64(sessionId);
    final raw = _wasmApplyMove(lo, hi, jsonEncode(intent.toJson()).toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => CommittedTransitionDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<CommittedTransitionDto> undo(int sessionId, int expectedEpoch) async {
    await ensureInitialized();
    final (sLo, sHi) = _splitU64(sessionId);
    final (eLo, eHi) = _splitU64(expectedEpoch);
    final raw = _wasmUndo(sLo, sHi, eLo, eHi).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => CommittedTransitionDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<CommittedTransitionDto> redo(
    int sessionId,
    int expectedEpoch, {
    int childIndex = 0,
  }) async {
    await ensureInitialized();
    final (sLo, sHi) = _splitU64(sessionId);
    final (eLo, eHi) = _splitU64(expectedEpoch);
    final raw = _wasmRedo(sLo, sHi, eLo, eHi, childIndex.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => CommittedTransitionDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<BoardSnapshotDto> jumpToNode(
    int sessionId,
    int expectedEpoch,
    int nodeId,
  ) async {
    await ensureInitialized();
    final (sLo, sHi) = _splitU64(sessionId);
    final (eLo, eHi) = _splitU64(expectedEpoch);
    final raw = _wasmJumpToNode(sLo, sHi, eLo, eHi, nodeId.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => BoardSnapshotDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<List<CommittedTransitionDto>> previewFromSession(
    int sessionId,
    List<PreviewMoveIntentDto> moves,
  ) async {
    await ensureInitialized();
    final (sLo, sHi) = _splitU64(sessionId);
    final payload = jsonEncode(moves.map((m) => m.toJson()).toList());
    final raw = _wasmPreviewFromSession(sLo, sHi, payload.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => (d as List<dynamic>)
          .map((e) =>
              CommittedTransitionDto.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
    );
  }

  @override
  Future<List<CommittedTransitionDto>> previewFromFen(
    String baseFen,
    List<PreviewMoveIntentDto> moves,
  ) async {
    await ensureInitialized();
    final payload = jsonEncode(<String, dynamic>{
      'base_fen': baseFen,
      'moves': moves.map((m) => m.toJson()).toList(),
    });
    final raw = _wasmPreviewFromFen(payload.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => (d as List<dynamic>)
          .map((e) =>
              CommittedTransitionDto.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
    );
  }

  @override
  Future<PgnSessionCreatedDto> parsePgn(String pgn) async {
    await ensureInitialized();
    final raw = _wasmParsePgn(pgn.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => PgnSessionCreatedDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<String?> nullMoveFen(String fen) async {
    await ensureInitialized();
    final raw = _wasmNullMoveFen(fen.toJS).toDart;
    return decodeBridgeEnvelope(raw, (d) => d as String?);
  }

  @override
  Future<BoardSnapshotDto> validatePositionFen(String fen) async {
    await ensureInitialized();
    final raw = _wasmValidatePositionFen(fen.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => BoardSnapshotDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<PositionXRayReportDto> analyzePosition(String fen) async {
    await ensureInitialized();
    final raw = _wasmAnalyzePosition(fen.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => PositionXRayReportDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<SessionTreeSnapshotDto> getVariationTree(int sessionId) async {
    await ensureInitialized();
    final (sLo, sHi) = _splitU64(sessionId);
    final raw = _wasmGetVariationTree(sLo, sHi).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => SessionTreeSnapshotDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<SessionTreeSnapshotDto> promoteVariation(
    int sessionId,
    int expectedEpoch,
    int nodeId,
  ) async {
    await ensureInitialized();
    final (sLo, sHi) = _splitU64(sessionId);
    final (eLo, eHi) = _splitU64(expectedEpoch);
    final raw = _wasmPromoteVariation(sLo, sHi, eLo, eHi, nodeId.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => SessionTreeSnapshotDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<SessionTreeSnapshotDto> deleteVariation(
    int sessionId,
    int expectedEpoch,
    int nodeId,
  ) async {
    await ensureInitialized();
    final (sLo, sHi) = _splitU64(sessionId);
    final (eLo, eHi) = _splitU64(expectedEpoch);
    final raw = _wasmDeleteVariation(sLo, sHi, eLo, eHi, nodeId.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => SessionTreeSnapshotDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<SessionTreeSnapshotDto> setNodeComment(
    int sessionId,
    int expectedEpoch,
    int nodeId,
    String? comment,
  ) async {
    await ensureInitialized();
    final (sLo, sHi) = _splitU64(sessionId);
    final (eLo, eHi) = _splitU64(expectedEpoch);
    final raw = _wasmSetNodeComment(
      sLo,
      sHi,
      eLo,
      eHi,
      nodeId.toJS,
      jsonEncode(comment).toJS,
    ).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => SessionTreeSnapshotDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<SessionTreeSnapshotDto> setNodeNags(
    int sessionId,
    int expectedEpoch,
    int nodeId,
    List<int> nags,
  ) async {
    await ensureInitialized();
    final (sLo, sHi) = _splitU64(sessionId);
    final (eLo, eHi) = _splitU64(expectedEpoch);
    final raw = _wasmSetNodeNags(
      sLo,
      sHi,
      eLo,
      eHi,
      nodeId.toJS,
      jsonEncode(nags).toJS,
    ).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => SessionTreeSnapshotDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<List<CompiledCurriculumModuleDto>> listBuiltinCurriculum() async {
    await ensureInitialized();
    final raw = _wasmListBuiltinCurriculum().toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => (d as List<dynamic>)
          .map(
            (dynamic e) => CompiledCurriculumModuleDto.fromJson(
              e as Map<String, dynamic>,
            ),
          )
          .toList(growable: false),
    );
  }

  @override
  Future<CompiledCurriculumModuleDto> compileCurriculumModule(
    String moduleJson,
  ) async {
    await ensureInitialized();
    final raw = _wasmCompileCurriculumModule(moduleJson.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => CompiledCurriculumModuleDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<ExerciseStateDto> startExercise(String moduleId, String itemId) async {
    await ensureInitialized();
    final payload = jsonEncode(<String, dynamic>{
      'module_id': moduleId,
      'item_id': itemId,
    });
    final raw = _wasmStartExercise(payload.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => ExerciseStateDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<ExerciseMoveResultDto> submitExerciseMove(
    int exerciseId,
    String from,
    String to, {
    PieceKindDto? promotion,
  }) async {
    await ensureInitialized();
    final (exLo, exHi) = _splitU64(exerciseId);
    final payload = jsonEncode(<String, dynamic>{
      'from': from,
      'to': to,
      'promotion': promotion?.name,
    });
    final raw = _wasmSubmitExerciseMove(exLo, exHi, payload.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => ExerciseMoveResultDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<ExerciseStateDto> requestExerciseHint(
    int exerciseId, {
    int? maxLimit,
  }) async {
    await ensureInitialized();
    final (exLo, exHi) = _splitU64(exerciseId);
    final raw =
        _wasmRequestExerciseHint(exLo, exHi, (maxLimit ?? -1).toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => ExerciseStateDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<bool> destroyExercise(int exerciseId) async {
    await ensureInitialized();
    final (exLo, exHi) = _splitU64(exerciseId);
    final raw = _wasmDestroyExercise(exLo, exHi).toDart;
    return decodeBridgeEnvelope(raw, (d) => d as bool);
  }

  @override
  Future<CheckpointEvaluationDto> evaluateCheckpoint(
    String moduleId,
    List<ItemAttemptSummaryDto> attempts,
  ) async {
    await ensureInitialized();
    final payload = jsonEncode(<String, dynamic>{
      'module_id': moduleId,
      'attempts': attempts.map((a) => a.toJson()).toList(),
    });
    final raw = _wasmEvaluateCheckpoint(payload.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => CheckpointEvaluationDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<StudyAtlasDto> getStudyAtlas({
    List<String> completedModuleIds = const <String>[],
  }) async {
    await ensureInitialized();
    final raw = _wasmGetStudyAtlas(jsonEncode(completedModuleIds).toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => StudyAtlasDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<CoachExplanationDto> explainPosition({
    required String fen,
    String? engineName,
    List<GroundedPvSummaryDto> pvLines = const <GroundedPvSummaryDto>[],
    String? focusQuestion,
    CoachPersonaDto persona = CoachPersonaDto.beginner,
  }) async {
    await ensureInitialized();
    final payload = jsonEncode(<String, dynamic>{
      'fen': fen,
      'engine_name': engineName,
      'pv_lines': pvLines.map((e) => e.toJson()).toList(),
      'focus_question': focusQuestion,
      'persona': persona.wireName,
    });
    final raw = _wasmExplainPosition(payload.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => CoachExplanationDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<CandidateMoveDiagnosisDto> diagnoseCandidateMove({
    required String fen,
    required String from,
    required String to,
    PieceKindDto? promotion,
    int? beforeScoreCp,
    int? beforeMateIn,
    int? afterScoreCp,
    int? afterMateIn,
    String? engineName,
    String? bestAlternativeSan,
    List<String> bestAlternativePv = const <String>[],
  }) async {
    await ensureInitialized();
    final payload = jsonEncode(<String, dynamic>{
      'fen': fen,
      'from': from,
      'to': to,
      'promotion': promotion?.name,
      'before_score_cp': beforeScoreCp,
      'before_mate_in': beforeMateIn,
      'after_score_cp': afterScoreCp,
      'after_mate_in': afterMateIn,
      'engine_name': engineName,
      'best_alternative_san': bestAlternativeSan,
      'best_alternative_pv': bestAlternativePv,
    });
    final raw = _wasmDiagnoseCandidateMove(payload.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => CandidateMoveDiagnosisDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<List<RankedCandidateMoveDto>> rankCandidateMoves({
    required String fen,
    List<String> enginePvMoves = const <String>[],
  }) async {
    await ensureInitialized();
    final payload = jsonEncode(<String, dynamic>{
      'fen': fen,
      'engine_pv_moves': enginePvMoves,
    });
    final raw = _wasmRankCandidateMoves(payload.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => (d as List<dynamic>)
          .map(
            (dynamic item) =>
                RankedCandidateMoveDto.fromJson(item as Map<String, dynamic>),
          )
          .toList(growable: false),
    );
  }

  @override
  Future<GroundedLlmPromptDto> buildLlmCoachPrompt({
    required String fen,
    String? engineName,
    List<GroundedPvSummaryDto> pvLines = const <GroundedPvSummaryDto>[],
    String? focusQuestion,
    CandidateMoveDiagnosisDto? candidateDiagnosis,
    CoachPersonaDto persona = CoachPersonaDto.beginner,
  }) async {
    await ensureInitialized();
    final payload = jsonEncode(<String, dynamic>{
      'fen': fen,
      'engine_name': engineName,
      'pv_lines': pvLines.map((e) => e.toJson()).toList(),
      'focus_question': focusQuestion,
      'candidate_diagnosis': candidateDiagnosis?.toJson(),
      'persona': persona.wireName,
    });
    final raw = _wasmBuildLlmCoachPrompt(payload.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => GroundedLlmPromptDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<GmWorkflowReportDto> evaluateGmWorkflow({
    required String fen,
    required List<GmCandidateMoveInputDto> candidates,
    String? chosenUci,
    int? beforeScoreCp,
    int? beforeMateIn,
    String? engineName,
    List<GroundedPvSummaryDto> pvLines = const <GroundedPvSummaryDto>[],
  }) async {
    await ensureInitialized();
    final payload = jsonEncode(<String, dynamic>{
      'fen': fen,
      'candidates': candidates.map((c) => c.toJson()).toList(),
      'chosen_uci': chosenUci,
      'before_score_cp': beforeScoreCp,
      'before_mate_in': beforeMateIn,
      'engine_name': engineName,
      'pv_lines': pvLines.map((e) => e.toJson()).toList(),
    });
    final raw = _wasmEvaluateGmWorkflow(payload.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => GmWorkflowReportDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<StyledEngineMoveDto?> selectStyleMove({
    required String fen,
    required EngineEvaluationDto evaluation,
    required OpponentPlayingStyleDto style,
  }) async {
    await ensureInitialized();
    final payload = jsonEncode(<String, dynamic>{
      'fen': fen,
      'evaluation': evaluation.toJson(),
      'style': style.wireName,
    });
    final raw = _wasmSelectStyleMove(payload.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => d == null
          ? null
          : StyledEngineMoveDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<BuiltinSparringMoveDto> selectSparringMove({
    required String fen,
    required OpponentDifficultyPresetDto difficulty,
    required OpponentPlayingStyleDto style,
    int seed = 0,
  }) async {
    await ensureInitialized();
    final payload = jsonEncode(<String, dynamic>{
      'fen': fen,
      'difficulty': difficulty.sparringWireName,
      'style': style.wireName,
      'seed': seed,
    });
    final raw = _wasmSelectSparringMove(payload.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => BuiltinSparringMoveDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<PostGameReviewReportDto> evaluatePostGameReview({
    String? engineName,
    required List<ReviewPlyEvalInputDto> plies,
  }) async {
    await ensureInitialized();
    final payload = jsonEncode(<String, dynamic>{
      'engine_name': engineName,
      'plies': plies.map((e) => e.toJson()).toList(),
    });
    final raw = _wasmEvaluatePostGameReview(payload.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => PostGameReviewReportDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<VisualizationLabsBundleDto> getVisualizationLabs() async {
    await ensureInitialized();
    final raw = _wasmGetVisualizationLabs().toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => VisualizationLabsBundleDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<KnightHopCheckResultDto> checkKnightHop({
    required String currentSquare,
    required String nextSquare,
    required String targetSquare,
    List<String> blockedSquares = const <String>[],
  }) async {
    await ensureInitialized();
    final payload = jsonEncode(<String, dynamic>{
      'current_square': currentSquare,
      'next_square': nextSquare,
      'target_square': targetSquare,
      'blocked_squares': blockedSquares,
    });
    final raw = _wasmCheckKnightHop(payload.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => KnightHopCheckResultDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<MemoryGradeReportDto> gradeMemoryReconstruction({
    required String targetFen,
    required List<MemoryPiecePlacementDto> submitted,
  }) async {
    await ensureInitialized();
    final payload = jsonEncode(<String, dynamic>{
      'target_fen': targetFen,
      'submitted': submitted.map((e) => e.toJson()).toList(),
    });
    final raw = _wasmGradeMemoryReconstruction(payload.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => MemoryGradeReportDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<List<OpeningRepertoireDto>> listBuiltinRepertoires() async {
    await ensureInitialized();
    final raw = _wasmListBuiltinRepertoires().toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => (d as List<dynamic>)
          .map(
            (dynamic e) =>
                OpeningRepertoireDto.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
    );
  }

  @override
  Future<OpeningRepertoireDto> buildRepertoireFromPgn({
    required String id,
    required String name,
    required RepertoireSideDto side,
    required String pgn,
  }) async {
    await ensureInitialized();
    final payload = jsonEncode(<String, dynamic>{
      'id': id,
      'name': name,
      'side': side.wireName,
      'pgn': pgn,
    });
    final raw = _wasmBuildRepertoireFromPgn(payload.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => OpeningRepertoireDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<OpeningRepertoireDto> addRepertoireMove({
    required OpeningRepertoireDto repertoire,
    required int parentNodeId,
    required String moveUci,
    String? comment,
  }) async {
    await ensureInitialized();
    final payload = jsonEncode(<String, dynamic>{
      'repertoire': repertoire.toJson(),
      'parent_node_id': parentNodeId,
      'move_uci': moveUci,
      'comment': comment,
    });
    final raw = _wasmAddRepertoireMove(payload.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => OpeningRepertoireDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<RepertoireDrillStepResultDto> evaluateRepertoireDrill({
    required OpeningRepertoireDto repertoire,
    required int currentNodeId,
    required String submittedUci,
  }) async {
    await ensureInitialized();
    final payload = jsonEncode(<String, dynamic>{
      'repertoire': repertoire.toJson(),
      'current_node_id': currentNodeId,
      'submitted_uci': submittedUci,
    });
    final raw = _wasmEvaluateRepertoireDrill(payload.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => RepertoireDrillStepResultDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<List<MasterGameEntryDto>> listMasterGames({
    String? query,
    String? theme,
    MasterGameEraDto? era,
    String? concept,
    String? player,
    String? opening,
  }) async {
    await ensureInitialized();
    final payload = jsonEncode(<String, dynamic>{
      'query': query,
      'theme': theme,
      'era': era?.wireName,
      'concept': concept,
      'player': player,
      'opening': opening,
    });
    final raw = _wasmListMasterGames(payload.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => (d as List<dynamic>)
          .map(
            (dynamic e) =>
                MasterGameEntryDto.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
    );
  }

  @override
  Future<EndgameTablebaseReportDto> inspectTablebasePosition(String fen) async {
    await ensureInitialized();
    final payload = jsonEncode(<String, dynamic>{'fen': fen});
    final raw = _wasmInspectTablebasePosition(payload.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => EndgameTablebaseReportDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<EndgameTablebaseReportDto> parseTablebaseResponse({
    required String fen,
    required String rawJson,
  }) async {
    await ensureInitialized();
    final payload = jsonEncode(<String, dynamic>{
      'fen': fen,
      'raw_json': rawJson,
    });
    final raw = _wasmParseTablebaseResponse(payload.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => EndgameTablebaseReportDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<String> getSampleOpponentPrepPgn() async {
    await ensureInitialized();
    final raw = _wasmSampleOpponentPrepPgn().toDart;
    return decodeBridgeEnvelope(raw, (d) => d as String);
  }

  @override
  Future<OpponentPgnDossierDto> analyzeOpponentPgn({
    required String targetOpponent,
    required String multiPgn,
  }) async {
    await ensureInitialized();
    final payload = jsonEncode(<String, dynamic>{
      'target_opponent': targetOpponent,
      'multi_pgn': multiPgn,
    });
    final raw = _wasmAnalyzeOpponentPgn(payload.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => OpponentPgnDossierDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<DeepCalculationReportDto> verifyDeepCalculation({
    required String rootFen,
    required List<CalculationBranchInputDto> branches,
  }) async {
    await ensureInitialized();
    final payload = jsonEncode(<String, dynamic>{
      'root_fen': rootFen,
      'branches': branches.map((b) => b.toJson()).toList(growable: false),
    });
    final raw = _wasmVerifyDeepCalculation(payload.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => DeepCalculationReportDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<StudyNotebookNoteDto> validateStudyNote({
    required String id,
    required String title,
    required String fen,
    required String tag,
    required String body,
    String? linePgn,
  }) async {
    await ensureInitialized();
    final payload = jsonEncode(<String, dynamic>{
      'id': id,
      'title': title,
      'fen': fen,
      'tag': tag,
      'body': body,
      'line_pgn': linePgn,
    });
    final raw = _wasmValidateStudyNote(payload.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => StudyNotebookNoteDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<FsrsReviewOutcomeDto> scheduleFsrsReview({
    required FsrsCardStateDto card,
    required FsrsRatingDto rating,
    required int reviewDay,
  }) async {
    await ensureInitialized();
    final payload = jsonEncode(<String, dynamic>{
      'card': card.toJson(),
      'rating': rating.wireValue,
      'review_day': reviewDay,
    });
    final raw = _wasmScheduleFsrsReview(payload.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => FsrsReviewOutcomeDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<MistakeDnaProfileDto> analyzeMistakeDna({
    required List<StudyTelemetryEventDto> events,
  }) async {
    await ensureInitialized();
    final payload = jsonEncode(<String, dynamic>{
      'events': events.map((e) => e.toJson()).toList(growable: false),
    });
    final raw = _wasmAnalyzeMistakeDna(payload.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => MistakeDnaProfileDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<List<AdaptiveQueueItemDto>> rankAdaptiveQueue({
    required List<FsrsCardStateDto> cards,
    required MistakeDnaProfileDto profile,
    required int currentDay,
    int maxItems = 20,
  }) async {
    await ensureInitialized();
    final payload = jsonEncode(<String, dynamic>{
      'cards': cards.map((c) => c.toJson()).toList(growable: false),
      'profile': profile.toJson(),
      'current_day': currentDay,
      'max_items': maxItems,
    });
    final raw = _wasmRankAdaptiveQueue(payload.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => (d as List<dynamic>)
          .map(
            (dynamic e) =>
                AdaptiveQueueItemDto.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
    );
  }

  @override
  Future<StudioSyncBundleDto> exportSyncBundle({
    required String bundleId,
    required String deviceId,
    required int exportedAtEpochMs,
    required StudioSyncPayloadDto payload,
  }) async {
    await ensureInitialized();
    final jsonPayload = jsonEncode(<String, dynamic>{
      'bundle_id': bundleId,
      'device_id': deviceId,
      'exported_at_epoch_ms': exportedAtEpochMs,
      'payload': payload.toJson(),
    });
    final raw = _wasmExportSyncBundle(jsonPayload.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => StudioSyncBundleDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<SyncMergeReportDto> verifyAndMergeSyncBundle({
    required StudioSyncPayloadDto localPayload,
    required String incomingBundleJson,
    required String mergeBundleId,
    required String mergeDeviceId,
    required int mergedAtEpochMs,
  }) async {
    await ensureInitialized();
    final jsonPayload = jsonEncode(<String, dynamic>{
      'local_payload': localPayload.toJson(),
      'incoming_bundle_json': incomingBundleJson,
      'merge_bundle_id': mergeBundleId,
      'merge_device_id': mergeDeviceId,
      'merged_at_epoch_ms': mergedAtEpochMs,
    });
    final raw = _wasmVerifyAndMergeSyncBundle(jsonPayload.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => SyncMergeReportDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<VideoRenderPlanDto> buildVideoRenderPlan(
    VideoRenderRequestDto request,
  ) async {
    await ensureInitialized();
    final jsonPayload = jsonEncode(request.toJson());
    final raw = _wasmBuildVideoRenderPlan(jsonPayload.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => VideoRenderPlanDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<CertificationOverviewReportDto> getCertificationOverview({
    List<String> completedModuleIds = const <String>[],
    List<MasteryCertificateDto> earnedCertificates =
        const <MasteryCertificateDto>[],
  }) async {
    await ensureInitialized();
    final jsonPayload = jsonEncode(<String, dynamic>{
      'completed_module_ids': completedModuleIds,
      'earned_certificates':
          earnedCertificates.map((c) => c.toJson()).toList(growable: false),
    });
    final raw = _wasmGetCertificationOverview(jsonPayload.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => CertificationOverviewReportDto.fromJson(
        d as Map<String, dynamic>,
      ),
    );
  }

  @override
  Future<CertificationExamOutcomeDto> evaluateCertificationExam({
    required MasteryTierDto tier,
    String? learnerName,
    List<String> completedModuleIds = const <String>[],
    required int issuedAtEpochMs,
    required List<CertificationItemAttemptDto> attempts,
  }) async {
    await ensureInitialized();
    final jsonPayload = jsonEncode(<String, dynamic>{
      'tier': tier.wireName,
      'learner_name': learnerName,
      'completed_module_ids': completedModuleIds,
      'issued_at_epoch_ms': issuedAtEpochMs,
      'attempts': attempts.map((a) => a.toJson()).toList(growable: false),
    });
    final raw = _wasmEvaluateCertificationExam(jsonPayload.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => CertificationExamOutcomeDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<List<TacticalLadderPuzzleDto>> getTimedTacticalLadder() async {
    await ensureInitialized();
    final raw = _wasmGetTimedTacticalLadder().toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => (d as List<dynamic>)
          .map(
            (dynamic e) =>
                TacticalLadderPuzzleDto.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
    );
  }

  @override
  Future<TimedTacticalRunSummaryDto> completeTimedTacticalRun({
    required TimedTacticsModeDto mode,
    required int currentDay,
    required int elapsedMs,
    required List<TimedTacticalAttemptDto> attempts,
    required List<FsrsCardStateDto> existingCards,
    required List<StudyTelemetryEventDto> existingEvents,
    int maxQueueItems = 24,
  }) async {
    await ensureInitialized();
    final jsonPayload = jsonEncode(<String, dynamic>{
      'mode': mode.wireName,
      'current_day': currentDay,
      'elapsed_ms': elapsedMs,
      'attempts': attempts.map((a) => a.toJson()).toList(growable: false),
      'existing_cards':
          existingCards.map((c) => c.toJson()).toList(growable: false),
      'existing_events':
          existingEvents.map((e) => e.toJson()).toList(growable: false),
      'max_queue_items': maxQueueItems,
    });
    final raw = _wasmCompleteTimedTacticalRun(jsonPayload.toJS).toDart;
    return decodeBridgeEnvelope(
      raw,
      (d) => TimedTacticalRunSummaryDto.fromJson(d as Map<String, dynamic>),
    );
  }
}

StudioBridge createPlatformBridge({String? nativeLibraryPath}) {
  return WebStudioBridge();
}
