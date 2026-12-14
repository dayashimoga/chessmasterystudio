import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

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

// Native C-ABI typedefs matching `crates/studio_ffi/src/ffi_exports.rs`
typedef _FreeCStringNative = Void Function(Pointer<Char> ptr);
typedef _FreeCStringDart = void Function(Pointer<Char> ptr);

typedef _CreateSessionNative = Pointer<Char> Function(
  Pointer<Uint8> fenPtr,
  Size fenLen,
);
typedef _CreateSessionDart = Pointer<Char> Function(
  Pointer<Uint8> fenPtr,
  int fenLen,
);

typedef _SessionIdOnlyNative = Pointer<Char> Function(Uint64 sessionId);
typedef _SessionIdOnlyDart = Pointer<Char> Function(int sessionId);

typedef _SessionAndPayloadNative = Pointer<Char> Function(
  Uint64 sessionId,
  Pointer<Uint8> ptr,
  Size len,
);
typedef _SessionAndPayloadDart = Pointer<Char> Function(
  int sessionId,
  Pointer<Uint8> ptr,
  int len,
);

typedef _UndoNative = Pointer<Char> Function(
  Uint64 sessionId,
  Uint64 expectedEpoch,
);
typedef _UndoDart = Pointer<Char> Function(
  int sessionId,
  int expectedEpoch,
);

typedef _RedoNative = Pointer<Char> Function(
  Uint64 sessionId,
  Uint64 expectedEpoch,
  Size childIndex,
);
typedef _RedoDart = Pointer<Char> Function(
  int sessionId,
  int expectedEpoch,
  int childIndex,
);

typedef _PayloadOnlyNative = Pointer<Char> Function(
  Pointer<Uint8> ptr,
  Size len,
);
typedef _PayloadOnlyDart = Pointer<Char> Function(
  Pointer<Uint8> ptr,
  int len,
);

typedef _NoArgsNative = Pointer<Char> Function();
typedef _NoArgsDart = Pointer<Char> Function();

typedef _RequestHintNative = Pointer<Char> Function(
  Uint64 exerciseId,
  Int32 maxLimit,
);
typedef _RequestHintDart = Pointer<Char> Function(
  int exerciseId,
  int maxLimit,
);

typedef _TreeNodePayloadNative = Pointer<Char> Function(
  Uint64 sessionId,
  Uint64 expectedEpoch,
  Size nodeId,
  Pointer<Uint8> ptr,
  Size len,
);
typedef _TreeNodePayloadDart = Pointer<Char> Function(
  int sessionId,
  int expectedEpoch,
  int nodeId,
  Pointer<Uint8> ptr,
  int len,
);

/// Minimal allocator using `malloc`/`free` resolved from standard C runtime / system.
final class _NativeScratch {
  static DynamicLibrary? _libc;

  static DynamicLibrary get libc => _libc ??= _openLibc();

  static DynamicLibrary _openLibc() {
    if (Platform.isWindows) return DynamicLibrary.open('msvcrt.dll');
    return DynamicLibrary.process();
  }

  static final Pointer<Void> Function(int) _malloc = libc
      .lookupFunction<Pointer<Void> Function(Size), Pointer<Void> Function(int)>(
    'malloc',
  );
  static final void Function(Pointer<Void>) _free = libc
      .lookupFunction<Void Function(Pointer<Void>), void Function(Pointer<Void>)>(
    'free',
  );

  static (Pointer<Uint8>, int) allocUtf8(String text) {
    final bytes = utf8.encode(text);
    if (bytes.isEmpty) return (nullptr.cast<Uint8>(), 0);
    final raw = _malloc(bytes.length).cast<Uint8>();
    raw.asTypedList(bytes.length).setAll(0, bytes);
    return (raw, bytes.length);
  }

  static void freePtr(Pointer<Uint8> ptr) {
    if (ptr != nullptr) {
      _free(ptr.cast<Void>());
    }
  }
}

/// Native FFI (`dart:ffi`) implementation of [`StudioBridge`].
class NativeStudioBridge implements StudioBridge {
  NativeStudioBridge({String? libraryPath}) : _libraryPath = libraryPath;

  final String? _libraryPath;
  DynamicLibrary? _lib;

  late final _FreeCStringDart _freeCString;
  late final _CreateSessionDart _createSession;
  late final _SessionIdOnlyDart _destroySession;
  late final _SessionIdOnlyDart _snapshot;
  late final _SessionIdOnlyDart _legalMoves;
  late final _SessionAndPayloadDart _applyMove;
  late final _UndoDart _undo;
  late final _RedoDart _redo;
  late final _RedoDart _jumpToNode;
  late final _SessionAndPayloadDart _previewFromSession;
  late final _PayloadOnlyDart _previewFromFen;
  late final _PayloadOnlyDart _parsePgn;
  late final _PayloadOnlyDart _nullMoveFen;
  late final _PayloadOnlyDart _validatePosition;
  late final _PayloadOnlyDart _analyzePosition;
  late final _SessionIdOnlyDart _getVariationTree;
  late final _RedoDart _promoteVariation;
  late final _RedoDart _deleteVariation;
  late final _TreeNodePayloadDart _setNodeComment;
  late final _TreeNodePayloadDart _setNodeNags;
  late final _NoArgsDart _listBuiltinCurriculum;
  late final _PayloadOnlyDart _compileCurriculumModule;
  late final _PayloadOnlyDart _startExercise;
  late final _SessionAndPayloadDart _submitExerciseMove;
  late final _RequestHintDart _requestExerciseHint;
  late final _SessionIdOnlyDart _destroyExercise;
  late final _PayloadOnlyDart _evaluateCheckpoint;
  late final _PayloadOnlyDart _getStudyAtlas;
  late final _PayloadOnlyDart _explainPosition;
  late final _PayloadOnlyDart _diagnoseCandidateMove;
  late final _PayloadOnlyDart _rankCandidateMoves;
  late final _PayloadOnlyDart _buildLlmCoachPrompt;
  late final _PayloadOnlyDart _evaluateGmWorkflow;
  late final _PayloadOnlyDart _selectStyleMove;
  late final _PayloadOnlyDart _selectSparringMove;
  late final _PayloadOnlyDart _evaluatePostGameReview;
  late final _NoArgsDart _getVisualizationLabs;
  late final _PayloadOnlyDart _checkKnightHop;
  late final _PayloadOnlyDart _gradeMemoryReconstruction;
  late final _NoArgsDart _listBuiltinRepertoires;
  late final _PayloadOnlyDart _buildRepertoireFromPgn;
  late final _PayloadOnlyDart _addRepertoireMove;
  late final _PayloadOnlyDart _evaluateRepertoireDrill;
  late final _PayloadOnlyDart _listMasterGames;
  late final _PayloadOnlyDart _inspectTablebasePosition;
  late final _PayloadOnlyDart _parseTablebaseResponse;
  late final _NoArgsDart _sampleOpponentPrepPgn;
  late final _PayloadOnlyDart _analyzeOpponentPgn;
  late final _PayloadOnlyDart _verifyDeepCalculation;
  late final _PayloadOnlyDart _validateStudyNote;
  late final _PayloadOnlyDart _scheduleFsrsReview;
  late final _PayloadOnlyDart _analyzeMistakeDna;
  late final _PayloadOnlyDart _rankAdaptiveQueue;
  late final _PayloadOnlyDart _exportSyncBundle;
  late final _PayloadOnlyDart _verifyAndMergeSyncBundle;
  late final _PayloadOnlyDart _buildVideoRenderPlan;
  late final _PayloadOnlyDart _getCertificationOverview;
  late final _PayloadOnlyDart _evaluateCertificationExam;
  late final _NoArgsDart _getTimedTacticalLadder;
  late final _PayloadOnlyDart _completeTimedTacticalRun;

  @override
  Future<void> ensureInitialized() async {
    if (_lib != null) return;
    final lib = _openLibrary(_libraryPath);
    _lib = lib;
    _freeCString = lib.lookupFunction<_FreeCStringNative, _FreeCStringDart>(
      'studio_ffi_free_cstring',
    );
    _createSession =
        lib.lookupFunction<_CreateSessionNative, _CreateSessionDart>(
      'studio_ffi_create_session',
    );
    _destroySession =
        lib.lookupFunction<_SessionIdOnlyNative, _SessionIdOnlyDart>(
      'studio_ffi_destroy_session',
    );
    _snapshot = lib.lookupFunction<_SessionIdOnlyNative, _SessionIdOnlyDart>(
      'studio_ffi_snapshot',
    );
    _legalMoves = lib.lookupFunction<_SessionIdOnlyNative, _SessionIdOnlyDart>(
      'studio_ffi_legal_moves',
    );
    _applyMove =
        lib.lookupFunction<_SessionAndPayloadNative, _SessionAndPayloadDart>(
      'studio_ffi_apply_move',
    );
    _undo = lib.lookupFunction<_UndoNative, _UndoDart>('studio_ffi_undo');
    _redo = lib.lookupFunction<_RedoNative, _RedoDart>('studio_ffi_redo');
    _jumpToNode = lib.lookupFunction<_RedoNative, _RedoDart>(
      'studio_ffi_jump_to_node',
    );
    _previewFromSession =
        lib.lookupFunction<_SessionAndPayloadNative, _SessionAndPayloadDart>(
      'studio_ffi_preview_from_session',
    );
    _previewFromFen =
        lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_preview_from_fen',
    );
    _parsePgn = lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_parse_pgn',
    );
    _nullMoveFen = lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_null_move_fen',
    );
    _validatePosition = lib
        .lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
          'studio_ffi_validate_position',
        );
    _analyzePosition = lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_analyze_position',
    );
    _getVariationTree =
        lib.lookupFunction<_SessionIdOnlyNative, _SessionIdOnlyDart>(
      'studio_ffi_get_variation_tree',
    );
    _promoteVariation = lib.lookupFunction<_RedoNative, _RedoDart>(
      'studio_ffi_promote_variation',
    );
    _deleteVariation = lib.lookupFunction<_RedoNative, _RedoDart>(
      'studio_ffi_delete_variation',
    );
    _setNodeComment =
        lib.lookupFunction<_TreeNodePayloadNative, _TreeNodePayloadDart>(
      'studio_ffi_set_node_comment',
    );
    _setNodeNags =
        lib.lookupFunction<_TreeNodePayloadNative, _TreeNodePayloadDart>(
      'studio_ffi_set_node_nags',
    );
    _listBuiltinCurriculum = lib.lookupFunction<_NoArgsNative, _NoArgsDart>(
      'studio_ffi_list_builtin_curriculum',
    );
    _compileCurriculumModule =
        lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_compile_curriculum_module',
    );
    _startExercise = lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_start_exercise',
    );
    _submitExerciseMove =
        lib.lookupFunction<_SessionAndPayloadNative, _SessionAndPayloadDart>(
      'studio_ffi_submit_exercise_move',
    );
    _requestExerciseHint =
        lib.lookupFunction<_RequestHintNative, _RequestHintDart>(
      'studio_ffi_request_exercise_hint',
    );
    _destroyExercise =
        lib.lookupFunction<_SessionIdOnlyNative, _SessionIdOnlyDart>(
      'studio_ffi_destroy_exercise',
    );
    _evaluateCheckpoint =
        lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_evaluate_checkpoint',
    );
    _getStudyAtlas = lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_get_study_atlas',
    );
    _explainPosition = lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_explain_position',
    );
    _diagnoseCandidateMove =
        lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_diagnose_candidate_move',
    );
    _rankCandidateMoves =
        lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_rank_candidate_moves',
    );
    _buildLlmCoachPrompt =
        lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_build_llm_coach_prompt',
    );
    _evaluateGmWorkflow =
        lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_evaluate_gm_workflow',
    );
    _selectStyleMove = lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_select_style_move',
    );
    _selectSparringMove =
        lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_select_sparring_move',
    );
    _evaluatePostGameReview =
        lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_evaluate_post_game_review',
    );
    _getVisualizationLabs = lib.lookupFunction<_NoArgsNative, _NoArgsDart>(
      'studio_ffi_get_visualization_labs',
    );
    _checkKnightHop = lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_check_knight_hop',
    );
    _gradeMemoryReconstruction =
        lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_grade_memory_reconstruction',
    );
    _listBuiltinRepertoires = lib.lookupFunction<_NoArgsNative, _NoArgsDart>(
      'studio_ffi_list_builtin_repertoires',
    );
    _buildRepertoireFromPgn =
        lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_build_repertoire_from_pgn',
    );
    _addRepertoireMove =
        lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_add_repertoire_move',
    );
    _evaluateRepertoireDrill =
        lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_evaluate_repertoire_drill',
    );
    _listMasterGames = lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_list_master_games',
    );
    _inspectTablebasePosition =
        lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_inspect_tablebase_position',
    );
    _parseTablebaseResponse =
        lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_parse_tablebase_response',
    );
    _sampleOpponentPrepPgn = lib.lookupFunction<_NoArgsNative, _NoArgsDart>(
      'studio_ffi_sample_opponent_prep_pgn',
    );
    _analyzeOpponentPgn =
        lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_analyze_opponent_pgn',
    );
    _verifyDeepCalculation =
        lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_verify_deep_calculation',
    );
    _validateStudyNote =
        lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_validate_study_note',
    );
    _scheduleFsrsReview =
        lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_schedule_fsrs_review',
    );
    _analyzeMistakeDna =
        lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_analyze_mistake_dna',
    );
    _rankAdaptiveQueue =
        lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_rank_adaptive_queue',
    );
    _exportSyncBundle =
        lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_export_sync_bundle',
    );
    _verifyAndMergeSyncBundle =
        lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_verify_and_merge_sync_bundle',
    );
    _buildVideoRenderPlan =
        lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_build_video_render_plan',
    );
    _getCertificationOverview =
        lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_get_certification_overview',
    );
    _evaluateCertificationExam =
        lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_evaluate_certification_exam',
    );
    _getTimedTacticalLadder = lib.lookupFunction<_NoArgsNative, _NoArgsDart>(
      'studio_ffi_get_timed_tactical_ladder',
    );
    _completeTimedTacticalRun =
        lib.lookupFunction<_PayloadOnlyNative, _PayloadOnlyDart>(
      'studio_ffi_complete_timed_tactical_run',
    );
  }

  static DynamicLibrary _openLibrary(String? explicitPath) {
    if (explicitPath != null && explicitPath.isNotEmpty) {
      return DynamicLibrary.open(explicitPath);
    }
    final String exeDir = File(Platform.resolvedExecutable).parent.path;
    if (Platform.isWindows) {
      final candidates = [
        '$exeDir${Platform.pathSeparator}studio_ffi.dll',
        'studio_ffi.dll',
        '../target/release/studio_ffi.dll',
        '../target/debug/studio_ffi.dll',
        'target/release/studio_ffi.dll',
        'target/debug/studio_ffi.dll',
      ];
      for (final path in candidates) {
        if (File(path).existsSync()) {
          return DynamicLibrary.open(path);
        }
      }
      return DynamicLibrary.open('studio_ffi.dll');
    }
    if (Platform.isMacOS || Platform.isIOS) {
      if (Platform.isIOS) {
        return DynamicLibrary.process();
      }
      final String fwPath =
          '$exeDir/../Frameworks/libstudio_ffi.dylib';
      if (File(fwPath).existsSync()) {
        return DynamicLibrary.open(fwPath);
      }
      return DynamicLibrary.open('libstudio_ffi.dylib');
    }
    final linuxCandidates = [
      '$exeDir${Platform.pathSeparator}lib${Platform.pathSeparator}libstudio_ffi.so',
      'libstudio_ffi.so',
      '../target/release/libstudio_ffi.so',
      '../target/debug/libstudio_ffi.so',
    ];
    for (final path in linuxCandidates) {
      if (File(path).existsSync()) {
        return DynamicLibrary.open(path);
      }
    }
    return DynamicLibrary.open('libstudio_ffi.so');
  }

  String _consumeCString(Pointer<Char> ptr) {
    if (ptr == nullptr) {
      throw const BridgeException(
        code: 'NullPointer',
        message: 'Native bridge returned null CString pointer',
      );
    }
    try {
      final uint8Ptr = ptr.cast<Uint8>();
      var len = 0;
      while (uint8Ptr[len] != 0) {
        len++;
      }
      final view = Uint8List.sublistView(uint8Ptr.asTypedList(len));
      return utf8.decode(view);
    } finally {
      _freeCString(ptr);
    }
  }

  @override
  Future<SessionCreatedDto> createSession({String? fen}) async {
    await ensureInitialized();
    final (ptr, len) =
        fen != null ? _NativeScratch.allocUtf8(fen) : (nullptr.cast<Uint8>(), 0);
    try {
      final raw = _consumeCString(_createSession(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => SessionCreatedDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
  }

  @override
  Future<bool> destroySession(int sessionId) async {
    await ensureInitialized();
    final raw = _consumeCString(_destroySession(sessionId));
    return decodeBridgeEnvelope(raw, (d) => d as bool);
  }

  @override
  Future<BoardSnapshotDto> snapshot(int sessionId) async {
    await ensureInitialized();
    final raw = _consumeCString(_snapshot(sessionId));
    return decodeBridgeEnvelope(
      raw,
      (d) => BoardSnapshotDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<List<LegalMoveDto>> legalMoves(int sessionId) async {
    await ensureInitialized();
    final raw = _consumeCString(_legalMoves(sessionId));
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
    final payload = jsonEncode(intent.toJson());
    final (ptr, len) = _NativeScratch.allocUtf8(payload);
    try {
      final raw = _consumeCString(_applyMove(sessionId, ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => CommittedTransitionDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
  }

  @override
  Future<CommittedTransitionDto> undo(int sessionId, int expectedEpoch) async {
    await ensureInitialized();
    final raw = _consumeCString(_undo(sessionId, expectedEpoch));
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
    final raw = _consumeCString(_redo(sessionId, expectedEpoch, childIndex));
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
    final raw = _consumeCString(_jumpToNode(sessionId, expectedEpoch, nodeId));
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
    final payload = jsonEncode(moves.map((m) => m.toJson()).toList());
    final (ptr, len) = _NativeScratch.allocUtf8(payload);
    try {
      final raw = _consumeCString(_previewFromSession(sessionId, ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => (d as List<dynamic>)
            .map((e) =>
                CommittedTransitionDto.fromJson(e as Map<String, dynamic>))
            .toList(growable: false),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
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
    final (ptr, len) = _NativeScratch.allocUtf8(payload);
    try {
      final raw = _consumeCString(_previewFromFen(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => (d as List<dynamic>)
            .map((e) =>
                CommittedTransitionDto.fromJson(e as Map<String, dynamic>))
            .toList(growable: false),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
  }

  @override
  Future<PgnSessionCreatedDto> parsePgn(String pgn) async {
    await ensureInitialized();
    final (ptr, len) = _NativeScratch.allocUtf8(pgn);
    try {
      final raw = _consumeCString(_parsePgn(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => PgnSessionCreatedDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
  }

  @override
  Future<String?> nullMoveFen(String fen) async {
    await ensureInitialized();
    final (ptr, len) = _NativeScratch.allocUtf8(fen);
    try {
      final raw = _consumeCString(_nullMoveFen(ptr, len));
      return decodeBridgeEnvelope(raw, (d) => d as String?);
    } finally {
      _NativeScratch.freePtr(ptr);
    }
  }

  @override
  Future<BoardSnapshotDto> validatePositionFen(String fen) async {
    await ensureInitialized();
    final (ptr, len) = _NativeScratch.allocUtf8(fen);
    try {
      final raw = _consumeCString(_validatePosition(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => BoardSnapshotDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
  }

  @override
  Future<PositionXRayReportDto> analyzePosition(String fen) async {
    await ensureInitialized();
    final (ptr, len) = _NativeScratch.allocUtf8(fen);
    try {
      final raw = _consumeCString(_analyzePosition(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => PositionXRayReportDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
  }

  @override
  Future<SessionTreeSnapshotDto> getVariationTree(int sessionId) async {
    await ensureInitialized();
    final raw = _consumeCString(_getVariationTree(sessionId));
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
    final raw =
        _consumeCString(_promoteVariation(sessionId, expectedEpoch, nodeId));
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
    final raw =
        _consumeCString(_deleteVariation(sessionId, expectedEpoch, nodeId));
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
    final (ptr, len) = _NativeScratch.allocUtf8(jsonEncode(comment));
    try {
      final raw = _consumeCString(
        _setNodeComment(sessionId, expectedEpoch, nodeId, ptr, len),
      );
      return decodeBridgeEnvelope(
        raw,
        (d) => SessionTreeSnapshotDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
  }

  @override
  Future<SessionTreeSnapshotDto> setNodeNags(
    int sessionId,
    int expectedEpoch,
    int nodeId,
    List<int> nags,
  ) async {
    await ensureInitialized();
    final (ptr, len) = _NativeScratch.allocUtf8(jsonEncode(nags));
    try {
      final raw = _consumeCString(
        _setNodeNags(sessionId, expectedEpoch, nodeId, ptr, len),
      );
      return decodeBridgeEnvelope(
        raw,
        (d) => SessionTreeSnapshotDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
  }

  @override
  Future<List<CompiledCurriculumModuleDto>> listBuiltinCurriculum() async {
    await ensureInitialized();
    final raw = _consumeCString(_listBuiltinCurriculum());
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
    final (ptr, len) = _NativeScratch.allocUtf8(moduleJson);
    try {
      final raw = _consumeCString(_compileCurriculumModule(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => CompiledCurriculumModuleDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
  }

  @override
  Future<ExerciseStateDto> startExercise(String moduleId, String itemId) async {
    await ensureInitialized();
    final payload = jsonEncode(<String, dynamic>{
      'module_id': moduleId,
      'item_id': itemId,
    });
    final (ptr, len) = _NativeScratch.allocUtf8(payload);
    try {
      final raw = _consumeCString(_startExercise(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => ExerciseStateDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
  }

  @override
  Future<ExerciseMoveResultDto> submitExerciseMove(
    int exerciseId,
    String from,
    String to, {
    PieceKindDto? promotion,
  }) async {
    await ensureInitialized();
    final payload = jsonEncode(<String, dynamic>{
      'from': from,
      'to': to,
      'promotion': promotion?.name,
    });
    final (ptr, len) = _NativeScratch.allocUtf8(payload);
    try {
      final raw = _consumeCString(_submitExerciseMove(exerciseId, ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => ExerciseMoveResultDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
  }

  @override
  Future<ExerciseStateDto> requestExerciseHint(
    int exerciseId, {
    int? maxLimit,
  }) async {
    await ensureInitialized();
    final raw = _consumeCString(
      _requestExerciseHint(exerciseId, maxLimit ?? -1),
    );
    return decodeBridgeEnvelope(
      raw,
      (d) => ExerciseStateDto.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<bool> destroyExercise(int exerciseId) async {
    await ensureInitialized();
    final raw = _consumeCString(_destroyExercise(exerciseId));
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
    final (ptr, len) = _NativeScratch.allocUtf8(payload);
    try {
      final raw = _consumeCString(_evaluateCheckpoint(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => CheckpointEvaluationDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
  }

  @override
  Future<StudyAtlasDto> getStudyAtlas({
    List<String> completedModuleIds = const <String>[],
  }) async {
    await ensureInitialized();
    final (ptr, len) =
        _NativeScratch.allocUtf8(jsonEncode(completedModuleIds));
    try {
      final raw = _consumeCString(_getStudyAtlas(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => StudyAtlasDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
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
    final (ptr, len) = _NativeScratch.allocUtf8(payload);
    try {
      final raw = _consumeCString(_explainPosition(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => CoachExplanationDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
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
    final (ptr, len) = _NativeScratch.allocUtf8(payload);
    try {
      final raw = _consumeCString(_diagnoseCandidateMove(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => CandidateMoveDiagnosisDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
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
    final (ptr, len) = _NativeScratch.allocUtf8(payload);
    try {
      final raw = _consumeCString(_rankCandidateMoves(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => (d as List<dynamic>)
            .map(
              (dynamic item) =>
                  RankedCandidateMoveDto.fromJson(item as Map<String, dynamic>),
            )
            .toList(growable: false),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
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
    final (ptr, len) = _NativeScratch.allocUtf8(payload);
    try {
      final raw = _consumeCString(_buildLlmCoachPrompt(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => GroundedLlmPromptDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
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
    final (ptr, len) = _NativeScratch.allocUtf8(payload);
    try {
      final raw = _consumeCString(_evaluateGmWorkflow(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => GmWorkflowReportDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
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
    final (ptr, len) = _NativeScratch.allocUtf8(payload);
    try {
      final raw = _consumeCString(_selectStyleMove(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => d == null
            ? null
            : StyledEngineMoveDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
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
    final (ptr, len) = _NativeScratch.allocUtf8(payload);
    try {
      final raw = _consumeCString(_selectSparringMove(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => BuiltinSparringMoveDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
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
    final (ptr, len) = _NativeScratch.allocUtf8(payload);
    try {
      final raw = _consumeCString(_evaluatePostGameReview(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => PostGameReviewReportDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
  }

  @override
  Future<VisualizationLabsBundleDto> getVisualizationLabs() async {
    await ensureInitialized();
    final raw = _consumeCString(_getVisualizationLabs());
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
    final (ptr, len) = _NativeScratch.allocUtf8(payload);
    try {
      final raw = _consumeCString(_checkKnightHop(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => KnightHopCheckResultDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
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
    final (ptr, len) = _NativeScratch.allocUtf8(payload);
    try {
      final raw = _consumeCString(_gradeMemoryReconstruction(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => MemoryGradeReportDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
  }

  @override
  Future<List<OpeningRepertoireDto>> listBuiltinRepertoires() async {
    await ensureInitialized();
    final raw = _consumeCString(_listBuiltinRepertoires());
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
    final (ptr, len) = _NativeScratch.allocUtf8(payload);
    try {
      final raw = _consumeCString(_buildRepertoireFromPgn(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => OpeningRepertoireDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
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
    final (ptr, len) = _NativeScratch.allocUtf8(payload);
    try {
      final raw = _consumeCString(_addRepertoireMove(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => OpeningRepertoireDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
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
    final (ptr, len) = _NativeScratch.allocUtf8(payload);
    try {
      final raw = _consumeCString(_evaluateRepertoireDrill(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) =>
            RepertoireDrillStepResultDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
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
    final (ptr, len) = _NativeScratch.allocUtf8(payload);
    try {
      final raw = _consumeCString(_listMasterGames(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => (d as List<dynamic>)
            .map(
              (dynamic e) =>
                  MasterGameEntryDto.fromJson(e as Map<String, dynamic>),
            )
            .toList(growable: false),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
  }

  @override
  Future<EndgameTablebaseReportDto> inspectTablebasePosition(String fen) async {
    await ensureInitialized();
    final payload = jsonEncode(<String, dynamic>{'fen': fen});
    final (ptr, len) = _NativeScratch.allocUtf8(payload);
    try {
      final raw = _consumeCString(_inspectTablebasePosition(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => EndgameTablebaseReportDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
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
    final (ptr, len) = _NativeScratch.allocUtf8(payload);
    try {
      final raw = _consumeCString(_parseTablebaseResponse(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => EndgameTablebaseReportDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
  }

  @override
  Future<String> getSampleOpponentPrepPgn() async {
    await ensureInitialized();
    final raw = _consumeCString(_sampleOpponentPrepPgn());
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
    final (ptr, len) = _NativeScratch.allocUtf8(payload);
    try {
      final raw = _consumeCString(_analyzeOpponentPgn(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => OpponentPgnDossierDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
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
    final (ptr, len) = _NativeScratch.allocUtf8(payload);
    try {
      final raw = _consumeCString(_verifyDeepCalculation(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => DeepCalculationReportDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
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
    final (ptr, len) = _NativeScratch.allocUtf8(payload);
    try {
      final raw = _consumeCString(_validateStudyNote(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => StudyNotebookNoteDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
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
    final (ptr, len) = _NativeScratch.allocUtf8(payload);
    try {
      final raw = _consumeCString(_scheduleFsrsReview(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => FsrsReviewOutcomeDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
  }

  @override
  Future<MistakeDnaProfileDto> analyzeMistakeDna({
    required List<StudyTelemetryEventDto> events,
  }) async {
    await ensureInitialized();
    final payload = jsonEncode(<String, dynamic>{
      'events': events.map((e) => e.toJson()).toList(growable: false),
    });
    final (ptr, len) = _NativeScratch.allocUtf8(payload);
    try {
      final raw = _consumeCString(_analyzeMistakeDna(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => MistakeDnaProfileDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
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
    final (ptr, len) = _NativeScratch.allocUtf8(payload);
    try {
      final raw = _consumeCString(_rankAdaptiveQueue(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => (d as List<dynamic>)
            .map(
              (dynamic e) =>
                  AdaptiveQueueItemDto.fromJson(e as Map<String, dynamic>),
            )
            .toList(growable: false),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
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
    final (ptr, len) = _NativeScratch.allocUtf8(jsonPayload);
    try {
      final raw = _consumeCString(_exportSyncBundle(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => StudioSyncBundleDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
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
    final (ptr, len) = _NativeScratch.allocUtf8(jsonPayload);
    try {
      final raw = _consumeCString(_verifyAndMergeSyncBundle(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => SyncMergeReportDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
  }

  @override
  Future<VideoRenderPlanDto> buildVideoRenderPlan(
    VideoRenderRequestDto request,
  ) async {
    await ensureInitialized();
    final jsonPayload = jsonEncode(request.toJson());
    final (ptr, len) = _NativeScratch.allocUtf8(jsonPayload);
    try {
      final raw = _consumeCString(_buildVideoRenderPlan(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => VideoRenderPlanDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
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
    final (ptr, len) = _NativeScratch.allocUtf8(jsonPayload);
    try {
      final raw = _consumeCString(_getCertificationOverview(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) => CertificationOverviewReportDto.fromJson(
          d as Map<String, dynamic>,
        ),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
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
    final (ptr, len) = _NativeScratch.allocUtf8(jsonPayload);
    try {
      final raw = _consumeCString(_evaluateCertificationExam(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) =>
            CertificationExamOutcomeDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
  }

  @override
  Future<List<TacticalLadderPuzzleDto>> getTimedTacticalLadder() async {
    await ensureInitialized();
    final raw = _consumeCString(_getTimedTacticalLadder());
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
    final (ptr, len) = _NativeScratch.allocUtf8(jsonPayload);
    try {
      final raw = _consumeCString(_completeTimedTacticalRun(ptr, len));
      return decodeBridgeEnvelope(
        raw,
        (d) =>
            TimedTacticalRunSummaryDto.fromJson(d as Map<String, dynamic>),
      );
    } finally {
      _NativeScratch.freePtr(ptr);
    }
  }
}

StudioBridge createPlatformBridge({String? nativeLibraryPath}) {
  return NativeStudioBridge(libraryPath: nativeLibraryPath);
}
