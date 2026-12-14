import 'dart:convert';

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
import 'studio_bridge_native.dart'
    if (dart.library.js_interop) 'studio_bridge_web.dart' as platform_bridge;

/// Cross-platform Rust ↔ Flutter authoritative core bridge (`ADR-0006`).
abstract interface class StudioBridge {
  /// Ensures native library or WASM module is loaded and ready.
  Future<void> ensureInitialized();

  Future<SessionCreatedDto> createSession({String? fen});

  Future<bool> destroySession(int sessionId);

  Future<BoardSnapshotDto> snapshot(int sessionId);

  Future<List<LegalMoveDto>> legalMoves(int sessionId);

  Future<CommittedTransitionDto> applyMove(int sessionId, MoveIntentDto intent);

  Future<CommittedTransitionDto> undo(int sessionId, int expectedEpoch);

  Future<CommittedTransitionDto> redo(
    int sessionId,
    int expectedEpoch, {
    int childIndex = 0,
  });

  Future<BoardSnapshotDto> jumpToNode(
    int sessionId,
    int expectedEpoch,
    int nodeId,
  );

  Future<List<CommittedTransitionDto>> previewFromSession(
    int sessionId,
    List<PreviewMoveIntentDto> moves,
  );

  Future<List<CommittedTransitionDto>> previewFromFen(
    String baseFen,
    List<PreviewMoveIntentDto> moves,
  );

  Future<PgnSessionCreatedDto> parsePgn(String pgn);

  Future<String?> nullMoveFen(String fen);

  Future<BoardSnapshotDto> validatePositionFen(String fen);

  Future<PositionXRayReportDto> analyzePosition(String fen);

  Future<SessionTreeSnapshotDto> getVariationTree(int sessionId);

  Future<SessionTreeSnapshotDto> promoteVariation(
    int sessionId,
    int expectedEpoch,
    int nodeId,
  );

  Future<SessionTreeSnapshotDto> deleteVariation(
    int sessionId,
    int expectedEpoch,
    int nodeId,
  );

  Future<SessionTreeSnapshotDto> setNodeComment(
    int sessionId,
    int expectedEpoch,
    int nodeId,
    String? comment,
  );

  Future<SessionTreeSnapshotDto> setNodeNags(
    int sessionId,
    int expectedEpoch,
    int nodeId,
    List<int> nags,
  );

  Future<List<CompiledCurriculumModuleDto>> listBuiltinCurriculum();

  Future<CompiledCurriculumModuleDto> compileCurriculumModule(String moduleJson);

  Future<ExerciseStateDto> startExercise(String moduleId, String itemId);

  Future<ExerciseMoveResultDto> submitExerciseMove(
    int exerciseId,
    String from,
    String to, {
    PieceKindDto? promotion,
  });

  Future<ExerciseStateDto> requestExerciseHint(
    int exerciseId, {
    int? maxLimit,
  });

  Future<bool> destroyExercise(int exerciseId);

  Future<CheckpointEvaluationDto> evaluateCheckpoint(
    String moduleId,
    List<ItemAttemptSummaryDto> attempts,
  );

  Future<StudyAtlasDto> getStudyAtlas({
    List<String> completedModuleIds = const <String>[],
  });

  Future<CoachExplanationDto> explainPosition({
    required String fen,
    String? engineName,
    List<GroundedPvSummaryDto> pvLines = const <GroundedPvSummaryDto>[],
    String? focusQuestion,
    CoachPersonaDto persona = CoachPersonaDto.beginner,
  });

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
  });

  /// Formats canonical FIDE SAN and ranks legal candidate moves via `analysis_core` (`Subphase 13.2.1`).
  Future<List<RankedCandidateMoveDto>> rankCandidateMoves({
    required String fen,
    List<String> enginePvMoves = const <String>[],
  });

  Future<GroundedLlmPromptDto> buildLlmCoachPrompt({
    required String fen,
    String? engineName,
    List<GroundedPvSummaryDto> pvLines = const <GroundedPvSummaryDto>[],
    String? focusQuestion,
    CandidateMoveDiagnosisDto? candidateDiagnosis,
    CoachPersonaDto persona = CoachPersonaDto.beginner,
  });

  Future<GmWorkflowReportDto> evaluateGmWorkflow({
    required String fen,
    required List<GmCandidateMoveInputDto> candidates,
    String? chosenUci,
    int? beforeScoreCp,
    int? beforeMateIn,
    String? engineName,
    List<GroundedPvSummaryDto> pvLines = const <GroundedPvSummaryDto>[],
  });

  Future<StyledEngineMoveDto?> selectStyleMove({
    required String fen,
    required EngineEvaluationDto evaluation,
    required OpponentPlayingStyleDto style,
  });

  /// Selects a FIDE-legal move from Rust `analysis_core::sparring` with
  /// explicit non-Stockfish `"builtin_offline_sparring"` provenance (`12.1.1`).
  Future<BuiltinSparringMoveDto> selectSparringMove({
    required String fen,
    required OpponentDifficultyPresetDto difficulty,
    required OpponentPlayingStyleDto style,
    int seed = 0,
  });

  Future<PostGameReviewReportDto> evaluatePostGameReview({
    String? engineName,
    required List<ReviewPlyEvalInputDto> plies,
  });

  Future<VisualizationLabsBundleDto> getVisualizationLabs();

  Future<KnightHopCheckResultDto> checkKnightHop({
    required String currentSquare,
    required String nextSquare,
    required String targetSquare,
    List<String> blockedSquares = const <String>[],
  });

  Future<MemoryGradeReportDto> gradeMemoryReconstruction({
    required String targetFen,
    required List<MemoryPiecePlacementDto> submitted,
  });

  Future<List<OpeningRepertoireDto>> listBuiltinRepertoires();

  Future<OpeningRepertoireDto> buildRepertoireFromPgn({
    required String id,
    required String name,
    required RepertoireSideDto side,
    required String pgn,
  });

  Future<OpeningRepertoireDto> addRepertoireMove({
    required OpeningRepertoireDto repertoire,
    required int parentNodeId,
    required String moveUci,
    String? comment,
  });

  Future<RepertoireDrillStepResultDto> evaluateRepertoireDrill({
    required OpeningRepertoireDto repertoire,
    required int currentNodeId,
    required String submittedUci,
  });

  Future<List<MasterGameEntryDto>> listMasterGames({
    String? query,
    String? theme,
    MasterGameEraDto? era,
    String? concept,
    String? player,
    String? opening,
  });

  Future<EndgameTablebaseReportDto> inspectTablebasePosition(String fen);

  Future<EndgameTablebaseReportDto> parseTablebaseResponse({
    required String fen,
    required String rawJson,
  });

  Future<String> getSampleOpponentPrepPgn();

  Future<OpponentPgnDossierDto> analyzeOpponentPgn({
    required String targetOpponent,
    required String multiPgn,
  });

  Future<DeepCalculationReportDto> verifyDeepCalculation({
    required String rootFen,
    required List<CalculationBranchInputDto> branches,
  });

  Future<StudyNotebookNoteDto> validateStudyNote({
    required String id,
    required String title,
    required String fen,
    required String tag,
    required String body,
    String? linePgn,
  });

  Future<FsrsReviewOutcomeDto> scheduleFsrsReview({
    required FsrsCardStateDto card,
    required FsrsRatingDto rating,
    required int reviewDay,
  });

  Future<MistakeDnaProfileDto> analyzeMistakeDna({
    required List<StudyTelemetryEventDto> events,
  });

  Future<List<AdaptiveQueueItemDto>> rankAdaptiveQueue({
    required List<FsrsCardStateDto> cards,
    required MistakeDnaProfileDto profile,
    required int currentDay,
    int maxItems = 20,
  });

  Future<StudioSyncBundleDto> exportSyncBundle({
    required String bundleId,
    required String deviceId,
    required int exportedAtEpochMs,
    required StudioSyncPayloadDto payload,
  });

  Future<SyncMergeReportDto> verifyAndMergeSyncBundle({
    required StudioSyncPayloadDto localPayload,
    required String incomingBundleJson,
    required String mergeBundleId,
    required String mergeDeviceId,
    required int mergedAtEpochMs,
  });

  Future<VideoRenderPlanDto> buildVideoRenderPlan(VideoRenderRequestDto request);

  /// Returns 6-tier Mastery Certification progress & compiled exam items (`Subphase 15.1.1`).
  Future<CertificationOverviewReportDto> getCertificationOverview({
    List<String> completedModuleIds = const <String>[],
    List<MasteryCertificateDto> earnedCertificates =
        const <MasteryCertificateDto>[],
  });

  /// Grades a Mastery Certification assessment via Rust `study_core` (`Subphase 15.1.1`).
  Future<CertificationExamOutcomeDto> evaluateCertificationExam({
    required MasteryTierDto tier,
    String? learnerName,
    List<String> completedModuleIds = const <String>[],
    required int issuedAtEpochMs,
    required List<CertificationItemAttemptDto> attempts,
  });

  /// Returns the difficulty-ordered Timed Tactical puzzle ladder (`Subphase 15.1.2`).
  Future<List<TacticalLadderPuzzleDto>> getTimedTacticalLadder();

  /// Ingests a finished Puzzle Rush or Survival run into FSRS cards & Mistake DNA (`Subphase 15.1.2`).
  Future<TimedTacticalRunSummaryDto> completeTimedTacticalRun({
    required TimedTacticsModeDto mode,
    required int currentDay,
    required int elapsedMs,
    required List<TimedTacticalAttemptDto> attempts,
    required List<FsrsCardStateDto> existingCards,
    required List<StudyTelemetryEventDto> existingEvents,
    int maxQueueItems = 24,
  });
}

/// Creates the platform-appropriate [`StudioBridge`] implementation.
StudioBridge createStudioBridge({String? nativeLibraryPath}) {
  return platform_bridge.createPlatformBridge(
    nativeLibraryPath: nativeLibraryPath,
  );
}

/// Decodes a Rust `BridgeEnvelope<T>` JSON string, throwing [`BridgeException`] on errors.
T decodeBridgeEnvelope<T>(
  String rawJson,
  T Function(dynamic data) decodeData,
) {
  final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
  final ok = decoded['ok'] as bool? ?? false;
  if (!ok) {
    final errMap = decoded['error'] as Map<String, dynamic>? ??
        const <String, dynamic>{};
    throw BridgeException.fromJson(errMap);
  }
  return decodeData(decoded['data']);
}
