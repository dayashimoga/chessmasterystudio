/// Immutable Dart DTOs mirroring `crates/analysis_core` (`PositionXRayReport`).
///
/// Contains ZERO chess rules or attack computations in Dart (`ARCHITECTURE.md`).
library;

class SquareHeatmapCellDto {
  const SquareHeatmapCellDto({
    required this.square,
    required this.whiteAttackers,
    required this.blackAttackers,
    required this.netControl,
    required this.vulnerabilityScore,
    required this.seeGainCp,
  });

  factory SquareHeatmapCellDto.fromJson(Map<String, dynamic> json) {
    return SquareHeatmapCellDto(
      square: json['square'] as String,
      whiteAttackers: json['white_attackers'] as int,
      blackAttackers: json['black_attackers'] as int,
      netControl: json['net_control'] as int,
      vulnerabilityScore: json['vulnerability_score'] as int,
      seeGainCp: json['see_gain_cp'] as int,
    );
  }

  final String square;
  final int whiteAttackers;
  final int blackAttackers;
  final int netControl;
  final int vulnerabilityScore;
  final int seeGainCp;
}

class AttackerRefDto {
  const AttackerRefDto({
    required this.square,
    required this.color,
    required this.kind,
  });

  factory AttackerRefDto.fromJson(Map<String, dynamic> json) {
    return AttackerRefDto(
      square: json['square'] as String,
      color: json['color'] as String,
      kind: json['kind'] as String,
    );
  }

  final String square;
  final String color;
  final String kind;
}

class ExchangeBreakdownDto {
  const ExchangeBreakdownDto({
    required this.targetSquare,
    required this.targetColor,
    required this.targetKind,
    required this.targetValueCp,
    required this.attackers,
    required this.defenders,
    required this.netCaptureGainCp,
  });

  factory ExchangeBreakdownDto.fromJson(Map<String, dynamic> json) {
    return ExchangeBreakdownDto(
      targetSquare: json['target_square'] as String,
      targetColor: json['target_color'] as String,
      targetKind: json['target_kind'] as String,
      targetValueCp: json['target_value_cp'] as int,
      attackers: (json['attackers'] as List<dynamic>)
          .map((dynamic e) => AttackerRefDto.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      defenders: (json['defenders'] as List<dynamic>)
          .map((dynamic e) => AttackerRefDto.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      netCaptureGainCp: json['net_capture_gain_cp'] as int,
    );
  }

  final String targetSquare;
  final String targetColor;
  final String targetKind;
  final int targetValueCp;
  final List<AttackerRefDto> attackers;
  final List<AttackerRefDto> defenders;
  final int netCaptureGainCp;
}

class HangingPieceMotifDto {
  const HangingPieceMotifDto({
    required this.square,
    required this.color,
    required this.kind,
    required this.attackers,
    required this.defenders,
    required this.bestCaptureGainCp,
  });

  factory HangingPieceMotifDto.fromJson(Map<String, dynamic> json) {
    return HangingPieceMotifDto(
      square: json['square'] as String,
      color: json['color'] as String,
      kind: json['kind'] as String,
      attackers: json['attackers'] as int,
      defenders: json['defenders'] as int,
      bestCaptureGainCp: json['best_capture_gain_cp'] as int,
    );
  }

  final String square;
  final String color;
  final String kind;
  final int attackers;
  final int defenders;
  final int bestCaptureGainCp;
}

class PinMotifDto {
  const PinMotifDto({
    required this.pinnerSquare,
    required this.pinnerKind,
    required this.pinnerColor,
    required this.pinnedSquare,
    required this.pinnedKind,
    required this.pinnedToSquare,
    required this.pinnedToKind,
    required this.isAbsolute,
  });

  factory PinMotifDto.fromJson(Map<String, dynamic> json) {
    return PinMotifDto(
      pinnerSquare: json['pinner_square'] as String,
      pinnerKind: json['pinner_kind'] as String,
      pinnerColor: json['pinner_color'] as String,
      pinnedSquare: json['pinned_square'] as String,
      pinnedKind: json['pinned_kind'] as String,
      pinnedToSquare: json['pinned_to_square'] as String,
      pinnedToKind: json['pinned_to_kind'] as String,
      isAbsolute: json['is_absolute'] as bool,
    );
  }

  final String pinnerSquare;
  final String pinnerKind;
  final String pinnerColor;
  final String pinnedSquare;
  final String pinnedKind;
  final String pinnedToSquare;
  final String pinnedToKind;
  final bool isAbsolute;
}

class ForkMotifDto {
  const ForkMotifDto({
    required this.attackerSquare,
    required this.attackerColor,
    required this.attackerKind,
    required this.targetSquares,
  });

  factory ForkMotifDto.fromJson(Map<String, dynamic> json) {
    return ForkMotifDto(
      attackerSquare: json['attacker_square'] as String,
      attackerColor: json['attacker_color'] as String,
      attackerKind: json['attacker_kind'] as String,
      targetSquares: (json['target_squares'] as List<dynamic>).cast<String>(),
    );
  }

  final String attackerSquare;
  final String attackerColor;
  final String attackerKind;
  final List<String> targetSquares;
}

class SkewerMotifDto {
  const SkewerMotifDto({
    required this.attackerSquare,
    required this.attackerColor,
    required this.attackerKind,
    required this.frontSquare,
    required this.frontKind,
    required this.behindSquare,
    required this.behindKind,
  });

  factory SkewerMotifDto.fromJson(Map<String, dynamic> json) {
    return SkewerMotifDto(
      attackerSquare: json['attacker_square'] as String,
      attackerColor: json['attacker_color'] as String,
      attackerKind: json['attacker_kind'] as String,
      frontSquare: json['front_square'] as String,
      frontKind: json['front_kind'] as String,
      behindSquare: json['behind_square'] as String,
      behindKind: json['behind_kind'] as String,
    );
  }

  final String attackerSquare;
  final String attackerColor;
  final String attackerKind;
  final String frontSquare;
  final String frontKind;
  final String behindSquare;
  final String behindKind;
}

class DiscoveredAttackMotifDto {
  const DiscoveredAttackMotifDto({
    required this.blockerSquare,
    required this.blockerKind,
    required this.blockerColor,
    required this.batterySquare,
    required this.batteryKind,
    required this.targetSquare,
    required this.targetKind,
    required this.isDiscoveredCheck,
  });

  factory DiscoveredAttackMotifDto.fromJson(Map<String, dynamic> json) {
    return DiscoveredAttackMotifDto(
      blockerSquare: json['blocker_square'] as String,
      blockerKind: json['blocker_kind'] as String,
      blockerColor: json['blocker_color'] as String,
      batterySquare: json['battery_square'] as String,
      batteryKind: json['battery_kind'] as String,
      targetSquare: json['target_square'] as String,
      targetKind: json['target_kind'] as String,
      isDiscoveredCheck: json['is_discovered_check'] as bool,
    );
  }

  final String blockerSquare;
  final String blockerKind;
  final String blockerColor;
  final String batterySquare;
  final String batteryKind;
  final String targetSquare;
  final String targetKind;
  final bool isDiscoveredCheck;
}

class BatteryPairDto {
  const BatteryPairDto({
    required this.firstSquare,
    required this.secondSquare,
    required this.color,
    required this.rayKind,
  });

  factory BatteryPairDto.fromJson(Map<String, dynamic> json) {
    return BatteryPairDto(
      firstSquare: json['first_square'] as String,
      secondSquare: json['second_square'] as String,
      color: json['color'] as String,
      rayKind: json['ray_kind'] as String,
    );
  }

  final String firstSquare;
  final String secondSquare;
  final String color;
  final String rayKind;
}

class PawnStructureReportDto {
  const PawnStructureReportDto({
    required this.isolatedPawns,
    required this.doubledPawns,
    required this.backwardPawns,
    required this.passedPawns,
    required this.pawnIslands,
    required this.outposts,
    required this.weakSquares,
  });

  factory PawnStructureReportDto.fromJson(Map<String, dynamic> json) {
    return PawnStructureReportDto(
      isolatedPawns: (json['isolated_pawns'] as List<dynamic>).cast<String>(),
      doubledPawns: (json['doubled_pawns'] as List<dynamic>).cast<String>(),
      backwardPawns: (json['backward_pawns'] as List<dynamic>).cast<String>(),
      passedPawns: (json['passed_pawns'] as List<dynamic>).cast<String>(),
      pawnIslands: json['pawn_islands'] as int,
      outposts: (json['outposts'] as List<dynamic>).cast<String>(),
      weakSquares: (json['weak_squares'] as List<dynamic>).cast<String>(),
    );
  }

  final List<String> isolatedPawns;
  final List<String> doubledPawns;
  final List<String> backwardPawns;
  final List<String> passedPawns;
  final int pawnIslands;
  final List<String> outposts;
  final List<String> weakSquares;
}

class KingSafetyReportDto {
  const KingSafetyReportDto({
    required this.kingSquare,
    required this.pawnShieldCount,
    required this.openFilesNearKing,
    required this.attackerZoneHits,
    required this.safetyScore,
  });

  factory KingSafetyReportDto.fromJson(Map<String, dynamic> json) {
    return KingSafetyReportDto(
      kingSquare: json['king_square'] as String,
      pawnShieldCount: json['pawn_shield_count'] as int,
      openFilesNearKing: json['open_files_near_king'] as int,
      attackerZoneHits: json['attacker_zone_hits'] as int,
      safetyScore: json['safety_score'] as int,
    );
  }

  final String kingSquare;
  final int pawnShieldCount;
  final int openFilesNearKing;
  final int attackerZoneHits;
  final int safetyScore;
}

class PieceMobilityItemDto {
  const PieceMobilityItemDto({
    required this.square,
    required this.color,
    required this.kind,
    required this.legalMoves,
  });

  factory PieceMobilityItemDto.fromJson(Map<String, dynamic> json) {
    return PieceMobilityItemDto(
      square: json['square'] as String,
      color: json['color'] as String,
      kind: json['kind'] as String,
      legalMoves: json['legal_moves'] as int,
    );
  }

  final String square;
  final String color;
  final String kind;
  final int legalMoves;
}

class PositionXRayReportDto {
  const PositionXRayReportDto({
    required this.fen,
    required this.sideToMove,
    required this.whiteMaterialCp,
    required this.blackMaterialCp,
    required this.materialBalanceCp,
    required this.squares,
    required this.exchanges,
    required this.hangingPieces,
    required this.pins,
    required this.forks,
    required this.skewers,
    required this.discoveredAttacks,
    required this.batteries,
    required this.whitePawnStructure,
    required this.blackPawnStructure,
    required this.whiteKingSafety,
    required this.blackKingSafety,
    required this.whiteTotalMobility,
    required this.blackTotalMobility,
    required this.pieceMobility,
  });

  factory PositionXRayReportDto.fromJson(Map<String, dynamic> json) {
    return PositionXRayReportDto(
      fen: json['fen'] as String,
      sideToMove: json['side_to_move'] as String,
      whiteMaterialCp: json['white_material_cp'] as int,
      blackMaterialCp: json['black_material_cp'] as int,
      materialBalanceCp: json['material_balance_cp'] as int,
      squares: (json['squares'] as List<dynamic>)
          .map(
            (dynamic e) =>
                SquareHeatmapCellDto.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
      exchanges: (json['exchanges'] as List<dynamic>)
          .map(
            (dynamic e) =>
                ExchangeBreakdownDto.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
      hangingPieces: (json['hanging_pieces'] as List<dynamic>)
          .map(
            (dynamic e) =>
                HangingPieceMotifDto.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
      pins: (json['pins'] as List<dynamic>)
          .map((dynamic e) => PinMotifDto.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      forks: (json['forks'] as List<dynamic>)
          .map((dynamic e) => ForkMotifDto.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      skewers: (json['skewers'] as List<dynamic>)
          .map(
            (dynamic e) => SkewerMotifDto.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
      discoveredAttacks: (json['discovered_attacks'] as List<dynamic>)
          .map(
            (dynamic e) =>
                DiscoveredAttackMotifDto.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
      batteries: (json['batteries'] as List<dynamic>)
          .map(
            (dynamic e) => BatteryPairDto.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
      whitePawnStructure: PawnStructureReportDto.fromJson(
        json['white_pawn_structure'] as Map<String, dynamic>,
      ),
      blackPawnStructure: PawnStructureReportDto.fromJson(
        json['black_pawn_structure'] as Map<String, dynamic>,
      ),
      whiteKingSafety: KingSafetyReportDto.fromJson(
        json['white_king_safety'] as Map<String, dynamic>,
      ),
      blackKingSafety: KingSafetyReportDto.fromJson(
        json['black_king_safety'] as Map<String, dynamic>,
      ),
      whiteTotalMobility: json['white_total_mobility'] as int,
      blackTotalMobility: json['black_total_mobility'] as int,
      pieceMobility: (json['piece_mobility'] as List<dynamic>)
          .map(
            (dynamic e) =>
                PieceMobilityItemDto.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
    );
  }

  final String fen;
  final String sideToMove;
  final int whiteMaterialCp;
  final int blackMaterialCp;
  final int materialBalanceCp;
  final List<SquareHeatmapCellDto> squares;
  final List<ExchangeBreakdownDto> exchanges;
  final List<HangingPieceMotifDto> hangingPieces;
  final List<PinMotifDto> pins;
  final List<ForkMotifDto> forks;
  final List<SkewerMotifDto> skewers;
  final List<DiscoveredAttackMotifDto> discoveredAttacks;
  final List<BatteryPairDto> batteries;
  final PawnStructureReportDto whitePawnStructure;
  final PawnStructureReportDto blackPawnStructure;
  final KingSafetyReportDto whiteKingSafety;
  final KingSafetyReportDto blackKingSafety;
  final int whiteTotalMobility;
  final int blackTotalMobility;
  final List<PieceMobilityItemDto> pieceMobility;
}
