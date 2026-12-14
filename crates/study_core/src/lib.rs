//! Spaced repetition scheduling, Mistake DNA analytics, and curriculum validation.

#![forbid(unsafe_code)]

pub mod adaptive;
pub mod certification;
pub mod curriculum;
pub mod exercise;
pub mod knowledge;
pub mod labs;
pub mod master_games;
mod master_games_catalog;
pub mod prep;
pub mod repertoire;
pub mod review;
pub mod storage;
pub mod tactics_rush;
pub mod video;

pub use adaptive::{
    analyze_mistake_dna_profile, fsrs_retrievability, rank_adaptive_review_queue,
    recommend_fsrs_rating_from_attempt, schedule_fsrs_review, AdaptiveQueueItem, FsrsCardState,
    FsrsParameters, FsrsRating, FsrsReviewOutcome, GamePhaseBucket, MistakeDnaAxisStats,
    MistakeDnaProfile, StudyTelemetryEvent,
};
pub use certification::{
    evaluate_certification_exam, get_certification_overview, CertificationExamItemRef,
    CertificationExamOutcome, CertificationExamRequest, CertificationItemAttempt,
    CertificationOverviewReport, CertificationTierSummary, MasteryCertificate, MasteryTier,
};
pub use curriculum::{
    builtin_curriculum_modules, compile_curriculum_module_json, CheckpointSpec,
    CompiledCurriculumItem, CompiledCurriculumModule, CompiledDemoStep, CurriculumError,
    CurriculumItemSpec, CurriculumModuleSpec, DemoStepSpec, GuidedArrowSpec, HintSpec, ItemKind,
    MAX_CURRICULUM_JSON_BYTES, SUPPORTED_SCHEMA_VERSION,
};
pub use exercise::{
    evaluate_checkpoint, CheckpointEvaluation, ExerciseMoveResult, ExerciseOutcomeKind,
    ExerciseSession, ExerciseStateReport, ItemAttemptSummary,
};
pub use knowledge::{
    build_builtin_study_atlas, build_concept_dag, builtin_encyclopedia_entries,
    builtin_notation_symbols, ConceptDagEdge, ConceptDagNode, ConceptDagReport,
    EncyclopediaCategory, EncyclopediaEntry, NotationSymbolEntry, StudyAtlas,
};
pub use labs::{
    build_builtin_visualization_labs, check_knight_hop, check_square_color,
    compute_knight_shortest_hops, grade_memory_reconstruction, BlindfoldLineChallenge,
    CoordinateDrillPrompt, KnightHopCheckResult, KnightPathChallenge, MemoryGradeReport,
    MemoryPiecePlacement, MemoryPuzzleSpec, VisualizationLabsBundle,
};
pub use master_games::{
    builtin_master_games, inspect_endgame_tablebase_offline,
    parse_verified_syzygy_tablebase_response, search_master_games, search_master_games_filtered,
    EndgameTablebaseReport, MasterGameEntry, MasterGameEra, MasterGameMoveStep,
    MasterGamePredictionPoint, MasterGameVariationLine, TablebaseMoveCandidate,
};
pub use prep::{
    analyze_opponent_pgn_dossier, sample_opponent_prep_pgn, split_multi_game_pgn,
    validate_study_note, verify_deep_calculation_tree, CalculationBranchInput,
    CalculationBranchReport, DeepCalculationReport, OpponentOpeningStat, OpponentPgnDossier,
    StudyNotebookNote, MAX_DOSSIER_PGN_BYTES,
};
pub use repertoire::{
    add_repertoire_move, build_repertoire_from_pgn, builtin_opening_repertoires,
    evaluate_repertoire_drill_move, is_valid_repertoire_fen, OpeningRepertoire,
    RepertoireDrillStepResult, RepertoireMoveNode, RepertoireSide,
};
pub use review::{
    build_post_game_review, move_accuracy_from_win_loss, win_pct_from_uci_score,
    MistakeDnaPatternSummary, PostGameReviewReport, ReviewPlyEvalInput, ReviewedMoveClassification,
    ReviewedPlySummary, ReviewedSpecialTag, SideReviewStats, WIN_PROBABILITY_K,
};
pub use storage::{
    compute_sync_payload_checksum, export_verified_sync_bundle, validate_sync_endpoint_url,
    verify_and_merge_sync_bundles, GmGameBookmarkSyncEntry, GmGameNoteSyncEntry,
    GmGameProgressSyncEntry, GmOfflinePackSyncEntry, SavedPgnEntry, StudioSettingsSnapshot,
    StudioSyncBundle, StudioSyncPayload, SyncMergeReport, MAX_SYNC_BUNDLE_BYTES,
    SYNC_BUNDLE_SCHEMA_VERSION,
};
pub use tactics_rush::{
    build_timed_tactical_ladder, evaluate_timed_tactical_run, TacticalLadderPuzzle,
    TimedTacticalAttempt, TimedTacticalRunRequest, TimedTacticalRunSummary, TimedTacticsMode,
};
pub use video::{
    build_video_render_plan, VideoAspectPreset, VideoPlyFrameSpec, VideoRenderPlan,
    VideoRenderRequest, VideoResolutionPreset,
};

/// Returns the linked chess core contract version for `study_core`.
pub fn study_core_version() -> &'static str {
    chess_core::core_contract_version()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn links_chess_core_cleanly() {
        assert_eq!(study_core_version(), chess_core::core_contract_version());
    }
}
