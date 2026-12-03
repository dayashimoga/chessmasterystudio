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

/// Structured cross-platform engine availability and candidate path diagnostics.
class EngineDiscoveryReportDto {
  const EngineDiscoveryReportDto({
    required this.platform,
    required this.arch,
    required this.subprocessSupported,
    required this.discoveredPath,
    required this.isExecutable,
    required this.sha256Hex,
    required this.probedCandidates,
    required this.guidance,
  });

  factory EngineDiscoveryReportDto.fromJson(Map<String, dynamic> json) {
    return EngineDiscoveryReportDto(
      platform: json['platform'] as String? ?? 'unknown',
      arch: json['arch'] as String? ?? 'unknown',
      subprocessSupported: json['subprocess_supported'] as bool? ?? false,
      discoveredPath: json['discovered_path'] as String?,
      isExecutable: json['is_executable'] as bool? ?? false,
      sha256Hex: json['sha256_hex'] as String?,
      probedCandidates: (json['probed_candidates'] as List<dynamic>? ??
              const <dynamic>[])
          .cast<String>(),
      guidance: json['guidance'] as String? ?? '',
    );
  }

  final String platform;
  final String arch;
  final bool subprocessSupported;
  final String? discoveredPath;
  final bool isExecutable;
  final String? sha256Hex;
  final List<String> probedCandidates;
  final String guidance;
}

/// Persistent user configuration for native/Web Stockfish discovery & UCI options.
class EngineConfigDto {
  const EngineConfigDto({
    this.customBinaryPath,
    this.webWorkerScriptUrl,
    this.threads = 1,
    this.hashMb = 32,
    this.multiPv = 3,
    this.limitStrength = false,
    this.uciElo = 1500,
    this.skillLevel = 20,
    this.showWdl = true,
    this.updatedAtEpochMs = 0,
  });

  factory EngineConfigDto.fromJson(Map<String, dynamic> json) {
    return EngineConfigDto(
      customBinaryPath: json['custom_binary_path'] as String?,
      webWorkerScriptUrl: json['web_worker_script_url'] as String?,
      threads: (json['threads'] as int? ?? 1).clamp(1, 16),
      hashMb: (json['hash_mb'] as int? ?? 32).clamp(16, 1024),
      multiPv: (json['multi_pv'] as int? ?? 3).clamp(1, 5),
      limitStrength: json['limit_strength'] as bool? ?? false,
      uciElo: (json['uci_elo'] as int? ?? 1500).clamp(1320, 3190),
      skillLevel: (json['skill_level'] as int? ?? 20).clamp(0, 20),
      showWdl: json['show_wdl'] as bool? ?? true,
      updatedAtEpochMs: json['updated_at_epoch_ms'] as int? ?? 0,
    );
  }

  final String? customBinaryPath;
  final String? webWorkerScriptUrl;
  final int threads;
  final int hashMb;
  final int multiPv;
  final bool limitStrength;
  final int uciElo;
  final int skillLevel;
  final bool showWdl;
  final int updatedAtEpochMs;

  EngineConfigDto copyWith({
    String? customBinaryPath,
    bool clearCustomBinaryPath = false,
    String? webWorkerScriptUrl,
    bool clearWebWorkerScriptUrl = false,
    int? threads,
    int? hashMb,
    int? multiPv,
    bool? limitStrength,
    int? uciElo,
    int? skillLevel,
    bool? showWdl,
    int? updatedAtEpochMs,
  }) {
    return EngineConfigDto(
      customBinaryPath: clearCustomBinaryPath
          ? null
          : (customBinaryPath ?? this.customBinaryPath),
      webWorkerScriptUrl: clearWebWorkerScriptUrl
          ? null
          : (webWorkerScriptUrl ?? this.webWorkerScriptUrl),
      threads: (threads ?? this.threads).clamp(1, 16),
      hashMb: (hashMb ?? this.hashMb).clamp(16, 1024),
      multiPv: (multiPv ?? this.multiPv).clamp(1, 5),
      limitStrength: limitStrength ?? this.limitStrength,
      uciElo: (uciElo ?? this.uciElo).clamp(1320, 3190),
      skillLevel: (skillLevel ?? this.skillLevel).clamp(0, 20),
      showWdl: showWdl ?? this.showWdl,
      updatedAtEpochMs: updatedAtEpochMs ?? this.updatedAtEpochMs,
    );
  }

  EngineOptionsDto toUciOptions({int? multiPvOverride, bool analyseMode = true}) {
    return EngineOptionsDto(
      threads: threads,
      hashMb: hashMb,
      multiPv: (multiPvOverride ?? multiPv).clamp(1, 5),
      analyseMode: analyseMode,
      showWdl: showWdl,
      limitStrength: limitStrength,
      uciElo: limitStrength ? uciElo : null,
      skillLevel: limitStrength ? skillLevel : null,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'custom_binary_path': customBinaryPath,
        'web_worker_script_url': webWorkerScriptUrl,
        'threads': threads,
        'hash_mb': hashMb,
        'multi_pv': multiPv,
        'limit_strength': limitStrength,
        'uci_elo': uciElo,
        'skill_level': skillLevel,
        'show_wdl': showWdl,
        'updated_at_epoch_ms': updatedAtEpochMs,
      };
}

/// Genuine timed handshake + depth-limited UCI verification probe result.
class EngineProbeResultDto {
  const EngineProbeResultDto({
    required this.success,
    required this.elapsedMs,
    this.engineName,
    this.engineAuthor,
    this.transportLabel,
    this.supportsWdl = false,
    this.sampleDepth,
    this.sampleNodes,
    this.sampleBestMoveUci,
    this.errorMessage,
  });

  final bool success;
  final int elapsedMs;
  final String? engineName;
  final String? engineAuthor;
  final String? transportLabel;
  final bool supportsWdl;
  final int? sampleDepth;
  final int? sampleNodes;
  final String? sampleBestMoveUci;
  final String? errorMessage;
}
