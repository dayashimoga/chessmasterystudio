/// Immutable Dart Data Transfer Objects mirroring `crates/engine_uci` & `crates/studio_ffi`.
///
/// Contains ZERO chess rules or evaluation fabrication (`ENGINE_INTEGRATION.md`).
library;

enum EngineStateKind {
  disconnected,
  initializing,
  ready,
  searching,
  stopping,
  failed;

  static EngineStateKind fromWire(String? value) {
    return switch (value) {
      'Disconnected' => EngineStateKind.disconnected,
      'Initializing' => EngineStateKind.initializing,
      'Ready' => EngineStateKind.ready,
      'Searching' => EngineStateKind.searching,
      'Stopping' => EngineStateKind.stopping,
      'Failed' => EngineStateKind.failed,
      _ => EngineStateKind.failed,
    };
  }
}

sealed class NormalizedScoreDto {
  const NormalizedScoreDto();

  factory NormalizedScoreDto.fromJson(Map<String, dynamic> json) {
    return switch (json['type']) {
      'Centipawns' => CentipawnScoreDto(value: json['value'] as int),
      'MateIn' => MateInScoreDto(moves: json['value'] as int),
      final other => throw FormatException('Unknown NormalizedScore type: $other'),
    };
  }

  Map<String, dynamic> toJson();
}

final class CentipawnScoreDto extends NormalizedScoreDto {
  const CentipawnScoreDto({required this.value});

  /// White-relative centipawns (`+` favors White, `-` favors Black).
  final int value;

  @override
  Map<String, dynamic> toJson() => <String, dynamic>{
        'type': 'Centipawns',
        'value': value,
      };
}

final class MateInScoreDto extends NormalizedScoreDto {
  const MateInScoreDto({required this.moves});

  /// White-relative mate distance (`+` White mates, `-` Black mates).
  final int moves;

  @override
  Map<String, dynamic> toJson() => <String, dynamic>{
        'type': 'MateIn',
        'value': moves,
      };
}

class WinDrawLossDto {
  const WinDrawLossDto({
    required this.win,
    required this.draw,
    required this.loss,
  });

  factory WinDrawLossDto.fromJson(Map<String, dynamic> json) {
    return WinDrawLossDto(
      win: json['win'] as int,
      draw: json['draw'] as int,
      loss: json['loss'] as int,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'win': win,
        'draw': draw,
        'loss': loss,
      };

  final int win;
  final int draw;
  final int loss;
}

class PvLineDto {
  const PvLineDto({
    required this.multipv,
    required this.score,
    required this.bound,
    required this.wdl,
    required this.uciMoves,
    required this.sanMoves,
  });

  factory PvLineDto.fromJson(Map<String, dynamic> json) {
    return PvLineDto(
      multipv: json['multipv'] as int,
      score: NormalizedScoreDto.fromJson(json['score'] as Map<String, dynamic>),
      bound: json['bound'] as String,
      wdl: json['wdl'] != null
          ? WinDrawLossDto.fromJson(json['wdl'] as Map<String, dynamic>)
          : null,
      uciMoves: (json['uci_moves'] as List<dynamic>).cast<String>(),
      sanMoves: (json['san_moves'] as List<dynamic>).cast<String>(),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'multipv': multipv,
        'score': score.toJson(),
        'bound': switch (bound) {
          'Exact' => 'exact',
          'LowerBound' => 'lower_bound',
          'UpperBound' => 'upper_bound',
          _ => bound,
        },
        'wdl': wdl?.toJson(),
        'uci_moves': uciMoves,
        'san_moves': sanMoves,
      };

  final int multipv;
  final NormalizedScoreDto score;
  final String bound;
  final WinDrawLossDto? wdl;
  final List<String> uciMoves;
  final List<String> sanMoves;
}

class EngineEvaluationDto {
  const EngineEvaluationDto({
    required this.sessionId,
    required this.stateEpoch,
    required this.searchId,
    required this.depth,
    required this.seldepth,
    required this.nodes,
    required this.nps,
    required this.timeMs,
    required this.lines,
    required this.bestMoveUci,
    required this.ponderMoveUci,
    required this.isComplete,
  });

  factory EngineEvaluationDto.fromJson(Map<String, dynamic> json) {
    return EngineEvaluationDto(
      sessionId: json['session_id'] as int,
      stateEpoch: json['state_epoch'] as int,
      searchId: json['search_id'] as int,
      depth: json['depth'] as int,
      seldepth: json['seldepth'] as int,
      nodes: json['nodes'] as int,
      nps: json['nps'] as int,
      timeMs: json['time_ms'] as int,
      lines: (json['lines'] as List<dynamic>)
          .map((dynamic e) => PvLineDto.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      bestMoveUci: json['best_move_uci'] as String?,
      ponderMoveUci: json['ponder_move_uci'] as String?,
      isComplete: json['is_complete'] as bool,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'session_id': sessionId,
        'state_epoch': stateEpoch,
        'search_id': searchId,
        'depth': depth,
        'seldepth': seldepth,
        'nodes': nodes,
        'nps': nps,
        'time_ms': timeMs,
        'lines': lines.map((PvLineDto l) => l.toJson()).toList(),
        'best_move_uci': bestMoveUci,
        'ponder_move_uci': ponderMoveUci,
        'is_complete': isComplete,
      };

  final int sessionId;
  final int stateEpoch;
  final int searchId;
  final int depth;
  final int seldepth;
  final int nodes;
  final int nps;
  final int timeMs;
  final List<PvLineDto> lines;
  final String? bestMoveUci;
  final String? ponderMoveUci;
  final bool isComplete;
}

class EngineStatusReportDto {
  const EngineStatusReportDto({
    required this.kind,
    this.engineName,
    this.engineAuthor,
    this.supportsWdl = false,
    this.transportLabel,
    this.failureMessage,
  });

  factory EngineStatusReportDto.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> stateJson =
        json['state'] as Map<String, dynamic>? ?? const <String, dynamic>{};
    final EngineStateKind kind = EngineStateKind.fromWire(
      stateJson['state'] as String?,
    );
    String? failureMessage;
    if (kind == EngineStateKind.failed && stateJson['detail'] is Map) {
      final Map<String, dynamic> detail =
          stateJson['detail'] as Map<String, dynamic>;
      failureMessage = detail['message'] as String?;
    }
    return EngineStatusReportDto(
      kind: kind,
      engineName: json['engine_name'] as String?,
      engineAuthor: json['engine_author'] as String?,
      supportsWdl: json['supports_wdl'] as bool? ?? false,
      transportLabel: json['transport_label'] as String?,
      failureMessage: failureMessage,
    );
  }

  final EngineStateKind kind;
  final String? engineName;
  final String? engineAuthor;
  final bool supportsWdl;
  final String? transportLabel;
  final String? failureMessage;

  bool get isReadyOrSearching =>
      kind == EngineStateKind.ready || kind == EngineStateKind.searching;
}

sealed class SearchLimitDto {
  const SearchLimitDto();
  Map<String, dynamic> toJson();
}

final class DepthLimitDto extends SearchLimitDto {
  const DepthLimitDto(this.depth);
  final int depth;

  @override
  Map<String, dynamic> toJson() => <String, dynamic>{'Depth': depth};
}

final class MoveTimeLimitDto extends SearchLimitDto {
  const MoveTimeLimitDto(this.milliseconds);
  final int milliseconds;

  @override
  Map<String, dynamic> toJson() => <String, dynamic>{'MoveTimeMs': milliseconds};
}

final class InfiniteLimitDto extends SearchLimitDto {
  const InfiniteLimitDto();

  @override
  Map<String, dynamic> toJson() => <String, dynamic>{'Infinite': null};
}

class EngineOptionsDto {
  const EngineOptionsDto({
    this.threads = 1,
    this.hashMb = 32,
    this.multiPv = 1,
    this.analyseMode = true,
    this.showWdl = true,
    this.limitStrength = false,
    this.uciElo,
    this.skillLevel,
  });

  final int threads;
  final int hashMb;
  final int multiPv;
  final bool analyseMode;
  final bool showWdl;
  final bool limitStrength;
  final int? uciElo;
  final int? skillLevel;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'threads': threads,
        'hash_mb': hashMb,
        'multi_pv': multiPv,
        'analyse_mode': analyseMode,
        'show_wdl': showWdl,
        'limit_strength': limitStrength,
        'uci_elo': uciElo,
        'skill_level': skillLevel,
      };
}
