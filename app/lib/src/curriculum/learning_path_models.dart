/// Five structured mastery stages mapping authoritative Rust curriculum tiers
/// (`1..=9`) from complete Beginner through Grandmaster (`ROADMAP.md` Subphase 12.3.1).
enum AcademyStage {
  beginner(
    id: 'beginner',
    stageNumber: 1,
    shortLabel: 'Beginner',
    title: 'Stage 1 · Foundations',
    tierRangeLabel: 'Tiers 1–2',
    minTier: 1,
    maxTier: 2,
    summary:
        'Board coordinates, legal piece movement, checks, checkmates, castling, and en passant.',
    recommendedGmGameId: 'morphy_opera_1858',
    recommendedGmLabel: "Morphy's Opera Game (Rapid Development)",
    simulationTitle: 'Beginner Queen & Rook Mate Drill',
    simulationFen: '8/8/8/8/8/5k2/8/R3K1Q1 w - - 0 1',
    defaultFocusConcept: 'opening',
  ),
  improver(
    id: 'improver',
    stageNumber: 2,
    shortLabel: 'Improver',
    title: 'Stage 2 · Core Tactics & Openings',
    tierRangeLabel: 'Tiers 3–4',
    minTier: 3,
    maxTier: 4,
    summary:
        'Classical opening principles, avoiding early traps, forks, pins, skewers, and discovered attacks.',
    recommendedGmGameId: 'anderssen_kieseritzky_1851',
    recommendedGmLabel: 'Anderssen Immortal Game (Double Attacks & Sacrifices)',
    simulationTitle: 'Italian Game Opening Simulation',
    simulationFen:
        'r1bqkbnr/pppp1ppp/2n5/4p3/2B1P3/5N2/PPPP1PPP/RNBQK2R b KQkq - 3 3',
    defaultFocusConcept: 'pin',
  ),
  club(
    id: 'club',
    stageNumber: 3,
    shortLabel: 'Club',
    title: 'Stage 3 · Calculation & Middlegame',
    tierRangeLabel: 'Tiers 5–6',
    minTier: 5,
    maxTier: 6,
    summary:
        'Checks-Captures-Threats scan, calculation trees, pawn structures, piece coordination, and passed pawns.',
    recommendedGmGameId: 'botvinnik_capablanca_1938',
    recommendedGmLabel: 'Botvinnik vs Capablanca 1938 (Central Break & Strategy)',
    simulationTitle: 'King & Pawn Opposition Simulation',
    simulationFen: '8/8/8/4k3/8/4K3/4P3/8 w - - 0 1',
    defaultFocusConcept: 'endgame_technique',
  ),
  master(
    id: 'master',
    stageNumber: 4,
    shortLabel: 'Master',
    title: 'Stage 4 · Strategy & Combinations',
    tierRangeLabel: 'Tiers 7–8',
    minTier: 7,
    maxTier: 8,
    summary:
        'Pawn breaks, quiet & forced moves, weak-square outposts, positional imbalances, and prophylaxis.',
    recommendedGmGameId: 'reti_bogoljubow_1924',
    recommendedGmLabel: 'Reti vs Bogoljubow 1924 (Outposts & Control)',
    simulationTitle: 'Middlegame Pawn-Break Sparring',
    simulationFen:
        'r2q1rk1/pp2bppp/2n1bn2/3pp3/4P3/2NPBN2/PPP1BPPP/R2Q1RK1 w - - 0 9',
    defaultFocusConcept: 'prophylaxis',
  ),
  grandmaster(
    id: 'grandmaster',
    stageNumber: 5,
    shortLabel: 'Grandmaster',
    title: 'Stage 5 · Endgame Mastery & Defense',
    tierRangeLabel: 'Tier 9',
    minTier: 9,
    maxTier: 10,
    summary:
        'Lucena/Philidor rook endgames, zugzwang fortresses, stalemate saves, and perpetual-check defense.',
    recommendedGmGameId: 'lucena_rook_masterpiece',
    recommendedGmLabel: 'Lucena Rook Endgame Masterpiece (Rook Bridge Technique)',
    simulationTitle: 'Lucena Bridge Rook Endgame Simulation',
    simulationFen: '1K1k4/1P6/8/8/8/8/r7/2R5 w - - 0 1',
    defaultFocusConcept: 'endgame_technique',
  );

  const AcademyStage({
    required this.id,
    required this.stageNumber,
    required this.shortLabel,
    required this.title,
    required this.tierRangeLabel,
    required this.minTier,
    required this.maxTier,
    required this.summary,
    required this.recommendedGmGameId,
    required this.recommendedGmLabel,
    required this.simulationTitle,
    required this.simulationFen,
    required this.defaultFocusConcept,
  });

  final String id;
  final int stageNumber;
  final String shortLabel;
  final String title;
  final String tierRangeLabel;
  final int minTier;
  final int maxTier;
  final String summary;
  final String recommendedGmGameId;
  final String recommendedGmLabel;
  final String simulationTitle;
  final String simulationFen;
  final String defaultFocusConcept;

  bool containsTier(int tier) => tier >= minTier && tier <= maxTier;

  static AcademyStage forTier(int tier) {
    for (final AcademyStage stage in AcademyStage.values) {
      if (stage.containsTier(tier)) return stage;
    }
    return AcademyStage.grandmaster;
  }

  static AcademyStage forTopicTag(String? motif) {
    final String lower = (motif ?? '').toLowerCase();
    if (lower.contains('endgame') ||
        lower.contains('rook') ||
        lower.contains('fortress') ||
        lower.contains('zugzwang')) {
      return AcademyStage.grandmaster;
    }
    if (lower.contains('prophylaxis') ||
        lower.contains('outpost') ||
        lower.contains('pawn_break') ||
        lower.contains('imbalance')) {
      return AcademyStage.master;
    }
    if (lower.contains('calc') ||
        lower.contains('structure') ||
        lower.contains('coord')) {
      return AcademyStage.club;
    }
    if (lower.contains('pin') ||
        lower.contains('fork') ||
        lower.contains('skewer') ||
        lower.contains('trap') ||
        lower.contains('repertoire') ||
        lower.contains('opening')) {
      return AcademyStage.improver;
    }
    return AcademyStage.beginner;
  }
}

/// Curated FIDE-valid simulation scenario playable against Computer/Stockfish.
class GuidedSimulationPreset {
  const GuidedSimulationPreset({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.fen,
    required this.stage,
  });

  final String id;
  final String label;
  final String subtitle;
  final String fen;
  final AcademyStage stage;

  static const List<GuidedSimulationPreset> presets = <GuidedSimulationPreset>[
    GuidedSimulationPreset(
      id: 'sim_italian',
      label: 'Italian Opening',
      subtitle: 'Central development & king safety sparring',
      fen: 'r1bqkbnr/pppp1ppp/2n5/4p3/2B1P3/5N2/PPPP1PPP/RNBQK2R b KQkq - 3 3',
      stage: AcademyStage.improver,
    ),
    GuidedSimulationPreset(
      id: 'sim_opposition',
      label: 'Pawn Opposition',
      subtitle: 'Convert an extra central pawn using king opposition',
      fen: '8/8/8/4k3/8/4K3/4P3/8 w - - 0 1',
      stage: AcademyStage.club,
    ),
    GuidedSimulationPreset(
      id: 'sim_lucena',
      label: 'Lucena Rook Endgame',
      subtitle: 'Build the 4th-rank rook bridge to promote cleanly',
      fen: '1K1k4/1P6/8/8/8/8/r7/2R5 w - - 0 1',
      stage: AcademyStage.grandmaster,
    ),
    GuidedSimulationPreset(
      id: 'sim_mate_kq',
      label: 'Checkmate Conversion',
      subtitle: 'Practice clean King + Queen & Rook coordination',
      fen: '8/8/8/8/8/5k2/8/R3K1Q1 w - - 0 1',
      stage: AcademyStage.beginner,
    ),
  ];
}
