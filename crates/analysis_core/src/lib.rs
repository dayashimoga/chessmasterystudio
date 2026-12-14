//! Deterministic board-derived positional and tactical structural analysis.
//!
//! Consumes authoritative state from `chess_core` (`ARCHITECTURE.md`).

#![forbid(unsafe_code)]

pub mod coach;
pub mod heatmaps;
pub mod motifs;
pub mod sparring;
pub mod structure;
pub mod types;

pub use coach::{
    build_grounded_fact_sheet, build_llm_coach_prompt, build_llm_coach_prompt_for_persona,
    diagnose_candidate_move, evaluate_gm_thinking_workflow, expected_win_pct_from_score,
    explain_position_with_adapter, explain_position_with_persona, rank_candidate_moves,
    CandidateMoveDiagnosis, CandidateMoveEvalInput, CoachAdapter, CoachExplanationResponse,
    CoachPersona, CoachProviderKind, CoachVisualArrow, GmCandidateMoveInput, GmCandidateOutcome,
    GmWorkflowInput, GmWorkflowReport, GroundedCoachFactSheet, GroundedLlmPromptPayload,
    GroundedPvSummary, MoveQualityTag, OfflineGroundedCoach, OpponentReplyResource,
    RankedCandidateMove,
};

pub use heatmaps::{attackers_to_square, compute_heatmaps_and_exchanges, evaluate_square_exchange};
pub use motifs::{detect_forks, detect_hanging_pieces, detect_ray_motifs};
pub use sparring::{select_builtin_sparring_move, BuiltinSparringMove, BuiltinSparringRequest};
pub use structure::{analyze_board, analyze_fen, compute_king_safety, compute_pawn_structure};
pub use types::{
    piece_material_cp, AnalysisColor, AnalysisPieceKind, AttackerRef, BatteryPair,
    DiscoveredAttackMotif, ExchangeBreakdown, ForkMotif, HangingPieceMotif, KingSafetyReport,
    PawnStructureReport, PieceMobilityItem, PinMotif, PositionXRayReport, SkewerMotif,
    SquareHeatmapCell,
};

/// Returns the underlying chess core contract version used by `analysis_core`.
pub fn analysis_core_version() -> &'static str {
    chess_core::core_contract_version()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn links_chess_core_cleanly() {
        assert_eq!(analysis_core_version(), chess_core::core_contract_version());
    }
}
