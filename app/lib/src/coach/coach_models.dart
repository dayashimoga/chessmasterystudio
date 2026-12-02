/// Immutable Dart DTOs for the pluggable Coach Adapter and deterministic
/// Offline Engine-Grounded Explainer (`crates/analysis_core/src/coach.rs`).
///
/// Never fabricates engine evaluations or chess rules in Dart (`AGENTS.md` §1).
library;

import '../analysis/xray_models.dart';
import '../bridge/bridge_models.dart';
import '../engine/engine_models.dart';

enum CoachProviderKindDto {
  offlineEngineGrounded,
  customExternalAdapter;

  static CoachProviderKindDto fromWire(String value) {
    return switch (value) {
      'offline_engine_grounded' => CoachProviderKindDto.offlineEngineGrounded,
      'custom_external_adapter' => CoachProviderKindDto.customExternalAdapter,
      final other => throw FormatException('Unknown CoachProviderKind: $other'),
    };
  }
}

class GroundedPvSummaryDto {
  const GroundedPvSummaryDto({
    required this.multipv,
    required this.depth,
    required this.nodes,
    required this.timeMs,
    this.scoreCp,
    this.mateIn,
    this.pvMoves = const <String>[],
  });

  factory GroundedPvSummaryDto.fromEnginePv(
    PvLineDto line, {
    required int depth,
    required int nodes,
    required int timeMs,
  }) {
    final (int? scoreCp, int? mateIn) = switch (line.score) {
      CentipawnScoreDto(:final value) => (value, null),
      MateInScoreDto(:final moves) => (null, moves),
    };
    return GroundedPvSummaryDto(
      multipv: line.multipv,
      depth: depth,
      nodes: nodes,
      timeMs: timeMs,
      scoreCp: scoreCp,
      mateIn: mateIn,
      pvMoves: line.sanMoves.isNotEmpty ? line.sanMoves : line.uciMoves,
    );
  }

  factory GroundedPvSummaryDto.fromJson(Map<String, dynamic> json) {
    return GroundedPvSummaryDto(
      multipv: json['multipv'] as int,
      depth: json['depth'] as int,
      nodes: json['nodes'] as int,
      timeMs: json['time_ms'] as int,
      scoreCp: json['score_cp'] as int?,
      mateIn: json['mate_in'] as int?,
      pvMoves: (json['pv_moves'] as List<dynamic>? ?? const <dynamic>[])
          .cast<String>(),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'multipv': multipv,
        'depth': depth,
        'nodes': nodes,
        'time_ms': timeMs,
        'score_cp': scoreCp,
        'mate_in': mateIn,
        'pv_moves': pvMoves,
      };

  final int multipv;
  final int depth;
  final int nodes;
  final int timeMs;
  final int? scoreCp;
  final int? mateIn;
  final List<String> pvMoves;
}

class GroundedCoachFactSheetDto {
  const GroundedCoachFactSheetDto({
    required this.fen,
    required this.sideToMove,
    required this.gameStatus,
    required this.engineGrounded,
    required this.engineName,
    required this.provenanceTag,
    required this.tacticalAlerts,
    required this.positionalFactors,
    required this.enginePvNotes,
    required this.highlightedSquares,
    required this.structuralReport,
  });

  factory GroundedCoachFactSheetDto.fromJson(Map<String, dynamic> json) {
    return GroundedCoachFactSheetDto(
      fen: json['fen'] as String,
      sideToMove: json['side_to_move'] as String,
      gameStatus: json['game_status'] as String,
      engineGrounded: json['engine_grounded'] as bool,
      engineName: json['engine_name'] as String?,
      provenanceTag: json['provenance_tag'] as String,
      tacticalAlerts:
          (json['tactical_alerts'] as List<dynamic>).cast<String>(),
      positionalFactors:
          (json['positional_factors'] as List<dynamic>).cast<String>(),
      enginePvNotes:
          (json['engine_pv_notes'] as List<dynamic>).cast<String>(),
      highlightedSquares:
          (json['highlighted_squares'] as List<dynamic>).cast<String>(),
      structuralReport: PositionXRayReportDto.fromJson(
        json['structural_report'] as Map<String, dynamic>,
      ),
    );
  }

  final String fen;
  final String sideToMove;
  final String gameStatus;
  final bool engineGrounded;
  final String? engineName;
  final String provenanceTag;
  final List<String> tacticalAlerts;
  final List<String> positionalFactors;
  final List<String> enginePvNotes;
  final List<String> highlightedSquares;
  final PositionXRayReportDto structuralReport;
}

class CoachExplanationDto {
  const CoachExplanationDto({
    required this.providerId,
    required this.providerKind,
    required this.provenanceTag,
    required this.summary,
    required this.keyTakeaways,
    required this.tacticalAlerts,
    required this.positionalFactors,
    required this.engineNotes,
    required this.highlightedSquares,
    required this.factSheet,
  });

  factory CoachExplanationDto.fromJson(Map<String, dynamic> json) {
    return CoachExplanationDto(
      providerId: json['provider_id'] as String,
      providerKind: CoachProviderKindDto.fromWire(
        json['provider_kind'] as String,
      ),
      provenanceTag: json['provenance_tag'] as String,
      summary: json['summary'] as String,
      keyTakeaways: (json['key_takeaways'] as List<dynamic>).cast<String>(),
      tacticalAlerts:
          (json['tactical_alerts'] as List<dynamic>).cast<String>(),
      positionalFactors:
          (json['positional_factors'] as List<dynamic>).cast<String>(),
      engineNotes: (json['engine_notes'] as List<dynamic>).cast<String>(),
      highlightedSquares:
          (json['highlighted_squares'] as List<dynamic>).cast<String>(),
      factSheet: GroundedCoachFactSheetDto.fromJson(
        json['fact_sheet'] as Map<String, dynamic>,
      ),
    );
  }

  final String providerId;
  final CoachProviderKindDto providerKind;
  final String provenanceTag;
  final String summary;
  final List<String> keyTakeaways;
  final List<String> tacticalAlerts;
  final List<String> positionalFactors;
  final List<String> engineNotes;
  final List<String> highlightedSquares;
  final GroundedCoachFactSheetDto factSheet;

  bool get isEngineGrounded => provenanceTag == 'engine_grounded';
}

enum MoveQualityTagDto {
  best,
  excellent,
  good,
  inaccuracy,
  mistake,
  blunder,
  structuralOnly;

  static MoveQualityTagDto fromWire(String value) {
    return switch (value) {
      'best' => MoveQualityTagDto.best,
      'excellent' => MoveQualityTagDto.excellent,
      'good' => MoveQualityTagDto.good,
      'inaccuracy' => MoveQualityTagDto.inaccuracy,
      'mistake' => MoveQualityTagDto.mistake,
      'blunder' => MoveQualityTagDto.blunder,
      'structural_only' => MoveQualityTagDto.structuralOnly,
      final other => throw FormatException('Unknown MoveQualityTag: $other'),
    };
  }

  String get displayLabel => switch (this) {
        MoveQualityTagDto.best => 'Best',
        MoveQualityTagDto.excellent => 'Excellent',
        MoveQualityTagDto.good => 'Good',
        MoveQualityTagDto.inaccuracy => 'Inaccuracy',
        MoveQualityTagDto.mistake => 'Mistake',
        MoveQualityTagDto.blunder => 'Blunder',
        MoveQualityTagDto.structuralOnly => 'Structural Check',
      };
}

class CandidateMoveDiagnosisDto {
  const CandidateMoveDiagnosisDto({
    required this.moveSan,
    required this.moveUci,
    required this.from,
    required this.to,
    required this.resultingFen,
    required this.engineGrounded,
    required this.provenanceTag,
    required this.classification,
    required this.winPctLoss,
    required this.materialDeltaCp,
    required this.exposedHangingReasons,
    required this.tacticalGains,
    required this.strategicEffects,
    required this.mistakeReasons,
    required this.summary,
    required this.highlightedSquares,
  });

  factory CandidateMoveDiagnosisDto.fromJson(Map<String, dynamic> json) {
    return CandidateMoveDiagnosisDto(
      moveSan: json['move_san'] as String,
      moveUci: json['move_uci'] as String,
      from: json['from'] as String,
      to: json['to'] as String,
      resultingFen: json['resulting_fen'] as String,
      engineGrounded: json['engine_grounded'] as bool,
      provenanceTag: json['provenance_tag'] as String,
      classification:
          MoveQualityTagDto.fromWire(json['classification'] as String),
      winPctLoss: (json['win_pct_loss'] as num?)?.toDouble(),
      materialDeltaCp: json['material_delta_cp'] as int,
      exposedHangingReasons:
          (json['exposed_hanging_reasons'] as List<dynamic>).cast<String>(),
      tacticalGains:
          (json['tactical_gains'] as List<dynamic>).cast<String>(),
      strategicEffects:
          (json['strategic_effects'] as List<dynamic>).cast<String>(),
      mistakeReasons:
          (json['mistake_reasons'] as List<dynamic>).cast<String>(),
      summary: json['summary'] as String,
      highlightedSquares:
          (json['highlighted_squares'] as List<dynamic>).cast<String>(),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'move_san': moveSan,
        'move_uci': moveUci,
        'from': from,
        'to': to,
        'resulting_fen': resultingFen,
        'engine_grounded': engineGrounded,
        'provenance_tag': provenanceTag,
        'classification': switch (classification) {
          MoveQualityTagDto.structuralOnly => 'structural_only',
          _ => classification.name,
        },
        'win_pct_loss': winPctLoss,
        'material_delta_cp': materialDeltaCp,
        'exposed_hanging_reasons': exposedHangingReasons,
        'tactical_gains': tacticalGains,
        'strategic_effects': strategicEffects,
        'mistake_reasons': mistakeReasons,
        'summary': summary,
        'highlighted_squares': highlightedSquares,
      };

  final String moveSan;
  final String moveUci;
  final String from;
  final String to;
  final String resultingFen;
  final bool engineGrounded;
  final String provenanceTag;
  final MoveQualityTagDto classification;
  final double? winPctLoss;
  final int materialDeltaCp;
  final List<String> exposedHangingReasons;
  final List<String> tacticalGains;
  final List<String> strategicEffects;
  final List<String> mistakeReasons;
  final String summary;
  final List<String> highlightedSquares;
}

class GroundedLlmPromptDto {
  const GroundedLlmPromptDto({
    required this.systemPrompt,
    required this.userPromptJson,
  });

  factory GroundedLlmPromptDto.fromJson(Map<String, dynamic> json) {
    return GroundedLlmPromptDto(
      systemPrompt: json['system_prompt'] as String,
      userPromptJson: json['user_prompt_json'] as String,
    );
  }

  final String systemPrompt;
  final String userPromptJson;
}

class GmCandidateMoveInputDto {
  const GmCandidateMoveInputDto({
    required this.from,
    required this.to,
    this.promotion,
    this.afterScoreCp,
    this.afterMateIn,
  });

  final String from;
  final String to;
  final PieceKindDto? promotion;
  final int? afterScoreCp;
  final int? afterMateIn;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'from': from,
        'to': to,
        'promotion': promotion?.name,
        'after_score_cp': afterScoreCp,
        'after_mate_in': afterMateIn,
      };
}

class OpponentReplyResourceDto {
  const OpponentReplyResourceDto({
    required this.replySan,
    required this.replyUci,
    required this.from,
    required this.to,
    required this.isCheck,
    required this.isCheckmate,
    required this.isCapture,
    required this.resourceNote,
  });

  factory OpponentReplyResourceDto.fromJson(Map<String, dynamic> json) {
    return OpponentReplyResourceDto(
      replySan: json['reply_san'] as String,
      replyUci: json['reply_uci'] as String,
      from: json['from'] as String,
      to: json['to'] as String,
      isCheck: json['is_check'] as bool,
      isCheckmate: json['is_checkmate'] as bool,
      isCapture: json['is_capture'] as bool,
      resourceNote: json['resource_note'] as String,
    );
  }

  final String replySan;
  final String replyUci;
  final String from;
  final String to;
  final bool isCheck;
  final bool isCheckmate;
  final bool isCapture;
  final String resourceNote;
}

class GmCandidateOutcomeDto {
  const GmCandidateOutcomeDto({
    required this.diagnosis,
    required this.opponentResources,
    required this.blunderCheckPassed,
    required this.blunderWarnings,
  });

  factory GmCandidateOutcomeDto.fromJson(Map<String, dynamic> json) {
    return GmCandidateOutcomeDto(
      diagnosis: CandidateMoveDiagnosisDto.fromJson(
        json['diagnosis'] as Map<String, dynamic>,
      ),
      opponentResources: (json['opponent_resources'] as List<dynamic>)
          .map(
            (dynamic e) =>
                OpponentReplyResourceDto.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
      blunderCheckPassed: json['blunder_check_passed'] as bool,
      blunderWarnings:
          (json['blunder_warnings'] as List<dynamic>).cast<String>(),
    );
  }

  final CandidateMoveDiagnosisDto diagnosis;
  final List<OpponentReplyResourceDto> opponentResources;
  final bool blunderCheckPassed;
  final List<String> blunderWarnings;
}

class GmWorkflowReportDto {
  const GmWorkflowReportDto({
    required this.provenanceTag,
    required this.scanFactSheet,
    required this.candidateOutcomes,
    required this.chosenMoveUci,
    required this.blunderCheckPassed,
    required this.blunderWarnings,
    required this.recommendation,
    required this.highlightedSquares,
  });

  factory GmWorkflowReportDto.fromJson(Map<String, dynamic> json) {
    return GmWorkflowReportDto(
      provenanceTag: json['provenance_tag'] as String,
      scanFactSheet: GroundedCoachFactSheetDto.fromJson(
        json['scan_fact_sheet'] as Map<String, dynamic>,
      ),
      candidateOutcomes: (json['candidate_outcomes'] as List<dynamic>)
          .map(
            (dynamic e) =>
                GmCandidateOutcomeDto.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
      chosenMoveUci: json['chosen_move_uci'] as String,
      blunderCheckPassed: json['blunder_check_passed'] as bool,
      blunderWarnings:
          (json['blunder_warnings'] as List<dynamic>).cast<String>(),
      recommendation: json['recommendation'] as String,
      highlightedSquares:
          (json['highlighted_squares'] as List<dynamic>).cast<String>(),
    );
  }

  final String provenanceTag;
  final GroundedCoachFactSheetDto scanFactSheet;
  final List<GmCandidateOutcomeDto> candidateOutcomes;
  final String chosenMoveUci;
  final bool blunderCheckPassed;
  final List<String> blunderWarnings;
  final String recommendation;
  final List<String> highlightedSquares;

  bool get isEngineGrounded => provenanceTag == 'engine_grounded';
}
