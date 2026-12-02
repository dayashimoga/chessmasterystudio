//! Serializable structural/tactical analytics DTOs for `analysis_core`.

use chess_core::{Color, PieceKind};
use serde::{Deserialize, Serialize};

/// Material value in centipawns used for deterministic exchange calculations (non-engine metric).
#[inline]
pub const fn piece_material_cp(kind: PieceKind) -> i32 {
    match kind {
        PieceKind::Pawn => 100,
        PieceKind::Knight => 300,
        PieceKind::Bishop => 300,
        PieceKind::Rook => 500,
        PieceKind::Queen => 900,
        PieceKind::King => 10_000,
    }
}

/// Piece color representation decoupled cleanly for JSON serialization.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum AnalysisColor {
    /// White pieces.
    White,
    /// Black pieces.
    Black,
}

impl From<Color> for AnalysisColor {
    fn from(value: Color) -> Self {
        match value {
            Color::White => Self::White,
            Color::Black => Self::Black,
        }
    }
}

/// Piece kind representation for structural analysis DTOs.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum AnalysisPieceKind {
    /// Pawn.
    Pawn,
    /// Knight.
    Knight,
    /// Bishop.
    Bishop,
    /// Rook.
    Rook,
    /// Queen.
    Queen,
    /// King.
    King,
}

impl From<PieceKind> for AnalysisPieceKind {
    fn from(value: PieceKind) -> Self {
        match value {
            PieceKind::Pawn => Self::Pawn,
            PieceKind::Knight => Self::Knight,
            PieceKind::Bishop => Self::Bishop,
            PieceKind::Rook => Self::Rook,
            PieceKind::Queen => Self::Queen,
            PieceKind::King => Self::King,
        }
    }
}

/// Square-level attack, defense, control, and vulnerability telemetry.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct SquareHeatmapCell {
    /// Algebraic square (`"a1"`..`"h8"`).
    pub square: String,
    /// Number of White pieces (including X-ray battery support if noted, direct here) attacking this square.
    pub white_attackers: u8,
    /// Number of Black pieces attacking this square.
    pub black_attackers: u8,
    /// Signed control balance (`white_attackers as i8 - black_attackers as i8`).
    pub net_control: i8,
    /// Vulnerability intensity (`0..=100`) when an enemy-attacked piece sits here under-defended.
    pub vulnerability_score: u8,
    /// Best SEE capture gain in centipawns if attacked on this square (`>= 0`).
    pub see_gain_cp: i32,
}

/// Reference to a single attacker or defender participating in an exchange.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct AttackerRef {
    /// Square where the attacker/defender stands.
    pub square: String,
    /// Piece color.
    pub color: AnalysisColor,
    /// Piece kind.
    pub kind: AnalysisPieceKind,
}

/// Static Exchange Evaluation (SEE) consequence breakdown on a contested occupied square.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct ExchangeBreakdown {
    /// Contested target square.
    pub target_square: String,
    /// Owner of the target piece.
    pub target_color: AnalysisColor,
    /// Target piece kind.
    pub target_kind: AnalysisPieceKind,
    /// Initial centipawn value of the target piece.
    pub target_value_cp: i32,
    /// Ordered attackers sorted by least valuable first.
    pub attackers: Vec<AttackerRef>,
    /// Ordered defenders sorted by least valuable first.
    pub defenders: Vec<AttackerRef>,
    /// Simulated net gain sequence (`> 0` wins material for the capturer, `< 0` loses).
    pub net_capture_gain_cp: i32,
}

/// Piece vulnerable to immediate profitable capture.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct HangingPieceMotif {
    /// Occupied square of the hanging or under-defended piece.
    pub square: String,
    /// Owner color.
    pub color: AnalysisColor,
    /// Piece kind.
    pub kind: AnalysisPieceKind,
    /// Number of direct enemy attackers.
    pub attackers: u8,
    /// Number of direct friendly defenders.
    pub defenders: u8,
    /// Best SEE capture gain in centipawns for the opponent.
    pub best_capture_gain_cp: i32,
}

/// Sliding pin (absolute against King, or relative against a higher-value piece).
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct PinMotif {
    /// Pinning sliding piece square.
    pub pinner_square: String,
    /// Pinning slider kind.
    pub pinner_kind: AnalysisPieceKind,
    /// Color of the pinning piece.
    pub pinner_color: AnalysisColor,
    /// Pinned piece square.
    pub pinned_square: String,
    /// Pinned piece kind.
    pub pinned_kind: AnalysisPieceKind,
    /// High-value piece behind the pinned piece.
    pub pinned_to_square: String,
    /// Kind of piece shielded behind the pinned piece.
    pub pinned_to_kind: AnalysisPieceKind,
    /// True when pinned directly to the King.
    pub is_absolute: bool,
}

/// Single piece attacking 2 or more valuable/undefended enemy pieces simultaneously.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct ForkMotif {
    /// Forking piece square.
    pub attacker_square: String,
    /// Forker color.
    pub attacker_color: AnalysisColor,
    /// Forker kind.
    pub attacker_kind: AnalysisPieceKind,
    /// Squares of the forked enemy targets.
    pub target_squares: Vec<String>,
}

/// High-value piece in front of a lower/vulnerable behind-piece on an enemy slider's ray.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct SkewerMotif {
    /// Skewering slider square.
    pub attacker_square: String,
    /// Skewering slider color.
    pub attacker_color: AnalysisColor,
    /// Skewering slider kind.
    pub attacker_kind: AnalysisPieceKind,
    /// Front high-value piece square.
    pub front_square: String,
    /// Front piece kind.
    pub front_kind: AnalysisPieceKind,
    /// Exposed piece behind `front_square`.
    pub behind_square: String,
    /// Exposed behind piece kind.
    pub behind_kind: AnalysisPieceKind,
}

/// Friendly blocker shielding a friendly slider aimed at a valuable enemy piece/King.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct DiscoveredAttackMotif {
    /// Blocker square whose departure reveals the slider attack.
    pub blocker_square: String,
    /// Blocker piece kind.
    pub blocker_kind: AnalysisPieceKind,
    /// Blocker owner color.
    pub blocker_color: AnalysisColor,
    /// Sliding battery piece square behind `blocker_square`.
    pub battery_square: String,
    /// Sliding battery piece kind.
    pub battery_kind: AnalysisPieceKind,
    /// Exposed enemy target square along the ray.
    pub target_square: String,
    /// Exposed enemy target kind.
    pub target_kind: AnalysisPieceKind,
    /// True when `target_kind == King`.
    pub is_discovered_check: bool,
}

/// Two friendly sliders aligned on an unobstructed rank, file, or diagonal.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct BatteryPair {
    /// Closer or first piece square.
    pub first_square: String,
    /// Second aligned slider square.
    pub second_square: String,
    /// Owner color.
    pub color: AnalysisColor,
    /// `"file"`, `"rank"`, or `"diagonal"`.
    pub ray_kind: String,
}

/// Positional pawn structure metrics for one side.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct PawnStructureReport {
    /// Pawns with no friendly pawns on adjacent files.
    pub isolated_pawns: Vec<String>,
    /// Pawns sharing a file with another friendly pawn.
    pub doubled_pawns: Vec<String>,
    /// Pawns restrained by enemy pawns with no adjacent/behind pawn support.
    pub backward_pawns: Vec<String>,
    /// Pawns with no opposing pawns ahead on the same or adjacent files.
    pub passed_pawns: Vec<String>,
    /// Number of disconnected friendly pawn file groups.
    pub pawn_islands: u8,
    /// Advanced squares protected by friendly pawn and unattackable by enemy pawns.
    pub outposts: Vec<String>,
    /// Holes in friendly camp that cannot be guarded by any pawn.
    pub weak_squares: Vec<String>,
}

/// King shelter and attacker-ring diagnostics for one side.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct KingSafetyReport {
    /// King algebraic square.
    pub king_square: String,
    /// Count of friendly pawns directly shielding the front ranks/files of the King.
    pub pawn_shield_count: u8,
    /// Count of fully open files among King file and adjacent files.
    pub open_files_near_king: u8,
    /// Number of enemy attackers hitting the King's 3×3 zone.
    pub attacker_zone_hits: u8,
    /// Factual shelter composite score (`0..=100`, NOT an engine evaluation).
    pub safety_score: u8,
}

/// Legal mobility count for an individual piece.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct PieceMobilityItem {
    /// Piece square.
    pub square: String,
    /// Owner color.
    pub color: AnalysisColor,
    /// Piece kind.
    pub kind: AnalysisPieceKind,
    /// Number of legal destinations available for this piece.
    pub legal_moves: u8,
}

/// Complete deterministic structural & tactical Position X-Ray report.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct PositionXRayReport {
    /// Canonical FEN analyzed.
    pub fen: String,
    /// Active side to move.
    pub side_to_move: AnalysisColor,
    /// Non-king material sum for White in centipawns.
    pub white_material_cp: i32,
    /// Non-king material sum for Black in centipawns.
    pub black_material_cp: i32,
    /// `white_material_cp - black_material_cp`.
    pub material_balance_cp: i32,
    /// All 64 squares indexed `0..64` (`a1..h8`).
    pub squares: Vec<SquareHeatmapCell>,
    /// Exchange breakdowns on enemy-attacked occupied squares.
    pub exchanges: Vec<ExchangeBreakdown>,
    /// Hanging or profitably attacked pieces.
    pub hanging_pieces: Vec<HangingPieceMotif>,
    /// Detected absolute and relative pins.
    pub pins: Vec<PinMotif>,
    /// Detected piece forks.
    pub forks: Vec<ForkMotif>,
    /// Detected skewers.
    pub skewers: Vec<SkewerMotif>,
    /// Detected discovered attacks and discovered checks.
    pub discovered_attacks: Vec<DiscoveredAttackMotif>,
    /// Aligned slider batteries.
    pub batteries: Vec<BatteryPair>,
    /// White pawn structure and outpost/hole analysis.
    pub white_pawn_structure: PawnStructureReport,
    /// Black pawn structure and outpost/hole analysis.
    pub black_pawn_structure: PawnStructureReport,
    /// White king safety diagnostics.
    pub white_king_safety: KingSafetyReport,
    /// Black king safety diagnostics.
    pub black_king_safety: KingSafetyReport,
    /// Sum of legal moves available to White pieces.
    pub white_total_mobility: u16,
    /// Sum of legal moves available to Black pieces.
    pub black_total_mobility: u16,
    /// Per-piece legal mobility counts.
    pub piece_mobility: Vec<PieceMobilityItem>,
}
