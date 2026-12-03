/// Immutable Playing Mode configuration, clock presets, styled engine move DTO,
/// and queued pre-move intent (`REQUIREMENTS.md` FR-07, `ENGINE_INTEGRATION.md` §5.2).
library;

import '../bridge/bridge_models.dart';
import '../engine/engine_models.dart';

enum OpponentDifficultyPresetDto {
  beginner('Beginner (~700)', 6, true, 1320, 2),
  clubCasual('Club Casual (~1200)', 8, true, 1350, 7),
  intermediate('Intermediate (1550)', 10, true, 1550, null),
  strongClub('Strong Club (1950)', 12, true, 1950, null),
  master('Master (2350)', 14, true, 2350, null),
  fullStrength('Full Strength', 16, false, null, 20);

  const OpponentDifficultyPresetDto(
    this.label,
    this.searchDepth,
    this.limitStrength,
    this.uciElo,
    this.skillLevel,
  );

  final String label;
  final int searchDepth;
  final bool limitStrength;
  final int? uciElo;
  final int? skillLevel;

  /// Canonical difficulty wire name accepted by `crates/analysis_core::sparring`.
  String get sparringWireName {
    switch (this) {
      case OpponentDifficultyPresetDto.beginner:
        return 'beginner';
      case OpponentDifficultyPresetDto.clubCasual:
        return 'casual';
      case OpponentDifficultyPresetDto.intermediate:
        return 'intermediate';
      case OpponentDifficultyPresetDto.strongClub:
        return 'club';
      case OpponentDifficultyPresetDto.master:
        return 'expert';
      case OpponentDifficultyPresetDto.fullStrength:
        return 'master';
    }
  }

  EngineOptionsDto toUciOptions({required int multiPv}) {
    return EngineOptionsDto(
      threads: 1,
      hashMb: searchDepth >= 12 ? 64 : 32,
      multiPv: multiPv.clamp(1, 5),
      analyseMode: false,
      showWdl: true,
      limitStrength: limitStrength,
      uciElo: uciElo,
      skillLevel: skillLevel,
    );
  }
}

enum OpponentPlayingStyleDto {
  balanced('Balanced', 'balanced', 1),
  aggressive('Aggressive', 'aggressive', 3),
  solid('Solid', 'solid', 3),
  endgameFocused('Endgame-Focused', 'endgame_focused', 3);

  const OpponentPlayingStyleDto(this.label, this.wireName, this.requiredMultiPv);

  final String label;
  final String wireName;
  final int requiredMultiPv;
}

enum TimeControlPresetDto {
  untimed('Untimed', null, 0),
  bullet1m('1+0 Bullet', 60000, 0),
  blitz3p2('3+2 Blitz', 180000, 2000),
  blitz5p0('5+0 Blitz', 300000, 0),
  rapid10p5('10+5 Rapid', 600000, 5000),
  classical30p0('30+0 Classical', 1800000, 0);

  const TimeControlPresetDto(
    this.label,
    this.initialTimeMs,
    this.incrementMs,
  );

  final String label;
  final int? initialTimeMs;
  final int incrementMs;

  bool get isTimed => initialTimeMs != null;
}

class StyledEngineMoveDto {
  const StyledEngineMoveDto({
    required this.uci,
    required this.san,
    required this.from,
    required this.to,
    required this.promotion,
    required this.selectedMultipv,
    required this.styleReason,
  });

  factory StyledEngineMoveDto.fromJson(Map<String, dynamic> json) {
    return StyledEngineMoveDto(
      uci: json['uci'] as String,
      san: json['san'] as String,
      from: json['from'] as String,
      to: json['to'] as String,
      promotion: json['promotion'] != null
          ? PieceKindDto.fromWire(json['promotion'] as String)
          : null,
      selectedMultipv: json['selected_multipv'] as int,
      styleReason: json['style_reason'] as String,
    );
  }

  final String uci;
  final String san;
  final String from;
  final String to;
  final PieceKindDto? promotion;
  final int selectedMultipv;
  final String styleReason;
}

class QueuedPreMoveDto {
  const QueuedPreMoveDto({
    required this.from,
    required this.to,
    this.promotion,
  });

  final String from;
  final String to;
  final PieceKindDto? promotion;

  Set<String> get squares => <String>{from, to};
}

enum PlayGameOutcomeKind {
  inProgress,
  checkmate,
  stalemate,
  drawClaimedOrAutomatic,
  resigned,
  flagged,
}

/// Opponent engine selection mode in Playing Mode (`Stage 12` / `12.1.1`).
enum PlayOpponentMode {
  autoPreferStockfish(
    'Auto (Stockfish UCI -> Built-In Tactician)',
    'auto',
  ),
  builtInTactician(
    'Built-In Tactician (Offline — Not Stockfish)',
    'builtin',
  ),
  stockfishOnly(
    'Stockfish UCI Only (No Fallback)',
    'stockfish_only',
  );

  const PlayOpponentMode(this.label, this.wireName);

  final String label;
  final String wireName;
}

/// Deterministic offline sparring move returned by `crates/analysis_core::sparring`.
///
/// Explicitly carries non-Stockfish provenance (`sourceTag == 'builtin_offline_sparring'`)
/// in accordance with `ADR-0002` and `ADR-0004`.
class BuiltinSparringMoveDto {
  const BuiltinSparringMoveDto({
    required this.from,
    required this.to,
    required this.promotion,
    required this.uci,
    required this.san,
    required this.evalCpWhite,
    required this.depthPlies,
    required this.nodesEvaluated,
    required this.sourceTag,
    required this.honestLabel,
    required this.reason,
  });

  factory BuiltinSparringMoveDto.fromJson(Map<String, dynamic> json) {
    final String? promoRaw = json['promotion'] as String?;
    return BuiltinSparringMoveDto(
      from: json['from'] as String? ?? '',
      to: json['to'] as String? ?? '',
      promotion: promoRaw == null || promoRaw.isEmpty
          ? null
          : PieceKindDto.fromWire(promoRaw),
      uci: json['uci'] as String? ?? '',
      san: json['san'] as String? ?? '',
      evalCpWhite: (json['eval_cp_white'] as num?)?.toInt() ?? 0,
      depthPlies: (json['depth_plies'] as num?)?.toInt() ?? 0,
      nodesEvaluated: (json['nodes_evaluated'] as num?)?.toInt() ?? 0,
      sourceTag: json['source_tag'] as String? ?? 'builtin_offline_sparring',
      honestLabel: json['honest_label'] as String? ??
          'Built-In Tactician (Offline — Not Stockfish)',
      reason: json['reason'] as String? ?? '',
    );
  }

  final String from;
  final String to;
  final PieceKindDto? promotion;
  final String uci;
  final String san;
  final int evalCpWhite;
  final int depthPlies;
  final int nodesEvaluated;
  final String sourceTag;
  final String honestLabel;
  final String reason;
}
