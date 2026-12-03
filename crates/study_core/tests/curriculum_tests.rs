//! Integration tests for versioned curriculum schema validation and compilation.

use study_core::{
    add_repertoire_move, analyze_mistake_dna_profile, analyze_opponent_pgn_dossier,
    build_builtin_study_atlas, build_builtin_visualization_labs, build_concept_dag,
    build_post_game_review, build_repertoire_from_pgn, builtin_curriculum_modules,
    builtin_master_games, builtin_opening_repertoires, check_knight_hop, check_square_color,
    compile_curriculum_module_json, evaluate_checkpoint, evaluate_repertoire_drill_move,
    export_verified_sync_bundle, fsrs_retrievability, grade_memory_reconstruction,
    inspect_endgame_tablebase_offline, parse_verified_syzygy_tablebase_response,
    rank_adaptive_review_queue, recommend_fsrs_rating_from_attempt, sample_opponent_prep_pgn,
    schedule_fsrs_review, search_master_games, search_master_games_filtered, validate_study_note,
    validate_sync_endpoint_url, verify_and_merge_sync_bundles, verify_deep_calculation_tree,
    CalculationBranchInput, CurriculumError, ExerciseOutcomeKind, ExerciseSession, FsrsCardState,
    FsrsParameters, FsrsRating, GamePhaseBucket, GmGameBookmarkSyncEntry, GmGameNoteSyncEntry,
    GmGameProgressSyncEntry, GmOfflinePackSyncEntry, ItemAttemptSummary, ItemKind, MasterGameEra,
    MemoryPiecePlacement, RepertoireSide, ReviewPlyEvalInput, ReviewedMoveClassification,
    ReviewedSpecialTag, SavedPgnEntry, StudioSettingsSnapshot, StudioSyncPayload,
    StudyNotebookNote, StudyTelemetryEvent, VideoAspectPreset, VideoRenderRequest,
    VideoResolutionPreset, SUPPORTED_SCHEMA_VERSION, SYNC_BUNDLE_SCHEMA_VERSION,
};

#[test]
fn compiles_all_builtin_curriculum_modules_cleanly() {
    let modules = match builtin_curriculum_modules() {
        Ok(m) => m,
        Err(e) => panic!("builtin curriculum failed validation: {e}"),
    };
    assert_eq!(modules.len(), 27);
    assert_eq!(modules[0].module_id, "t1_movement_01");
    assert_eq!(modules[0].schema_version, SUPPORTED_SCHEMA_VERSION);
    assert_eq!(modules[0].items[0].kind, ItemKind::GuidedDemo);
    assert_eq!(
        modules[0].items[0].steps[0].auto_play_san.as_deref(),
        Some("e4")
    );
    assert_eq!(
        modules[0].items[0].steps[2].auto_play_san.as_deref(),
        Some("Nf3")
    );
    assert_eq!(
        modules[0].items[1].solution_lines_san[0],
        vec!["Nc7+", "Kd8", "Nxa8"]
    );

    let pins_mod = modules
        .iter()
        .find(|m| m.module_id == "t4_pins_01")
        .unwrap_or_else(|| panic!("missing t4_pins_01"));
    assert_eq!(
        pins_mod.items[0].steps[2].auto_play_san.as_deref(),
        Some("Bxd7+")
    );

    let endgames_mod = modules
        .iter()
        .find(|m| m.module_id == "t6_endgames_01")
        .unwrap_or_else(|| panic!("missing t6_endgames_01"));
    assert_eq!(
        endgames_mod.items[0].steps[0].auto_play_san.as_deref(),
        Some("a8=Q+")
    );

    let mates_mod = modules
        .iter()
        .find(|m| m.module_id == "t2_checkmates_01")
        .unwrap_or_else(|| panic!("missing t2_checkmates_01"));
    assert_eq!(mates_mod.items[1].solution_lines_san[0], vec!["Ra8#"]);
    assert_eq!(mates_mod.items[2].solution_lines_san[0], vec!["Qb7#"]);

    let special_mod = modules
        .iter()
        .find(|m| m.module_id == "t2_special_moves_01")
        .unwrap_or_else(|| panic!("missing t2_special_moves_01"));
    assert_eq!(
        special_mod.items[0].steps[0].auto_play_san.as_deref(),
        Some("O-O")
    );
    assert_eq!(special_mod.items[1].solution_lines_san[0], vec!["dxc6"]);

    let opening_mod = modules
        .iter()
        .find(|m| m.module_id == "t3_opening_principles_01")
        .unwrap_or_else(|| panic!("missing t3_opening_principles_01"));
    assert_eq!(opening_mod.items[1].solution_lines_san[0], vec!["O-O"]);

    let traps_mod = modules
        .iter()
        .find(|m| m.module_id == "t3_opening_traps_01")
        .unwrap_or_else(|| panic!("missing t3_opening_traps_01"));
    assert_eq!(traps_mod.items[1].solution_lines_san[0], vec!["Qxe5+"]);

    let forks_mod = modules
        .iter()
        .find(|m| m.module_id == "t4_forks_and_skewers_01")
        .unwrap_or_else(|| panic!("missing t4_forks_and_skewers_01"));
    assert_eq!(
        forks_mod.items[0].steps[0].auto_play_san.as_deref(),
        Some("Ba2+")
    );
    assert_eq!(
        forks_mod.items[1].solution_lines_san[0],
        vec!["Nf6+", "Kg7", "Nxd7"]
    );
    assert_eq!(
        forks_mod.items[2].solution_lines_san[0],
        vec!["d4", "Rc8", "dxe5"]
    );

    let disc_mod = modules
        .iter()
        .find(|m| m.module_id == "t4_discovered_and_deflection_01")
        .unwrap_or_else(|| panic!("missing t4_discovered_and_deflection_01"));
    assert_eq!(
        disc_mod.items[0].steps[0].auto_play_san.as_deref(),
        Some("Bc4+")
    );
    assert_eq!(
        disc_mod.items[1].solution_lines_san[0],
        vec!["Rxb7", "Qxb7", "Qe8#"]
    );
    assert_eq!(
        disc_mod.items[2].solution_lines_san[0],
        vec!["Bxf6", "gxf6", "Qxh7#"]
    );

    let patterns_mod = modules
        .iter()
        .find(|m| m.module_id == "t4_tactical_patterns_01")
        .unwrap_or_else(|| panic!("missing t4_tactical_patterns_01"));
    assert_eq!(
        patterns_mod.items[0].steps[0].auto_play_san.as_deref(),
        Some("Rf8+")
    );
    assert_eq!(
        patterns_mod.items[2].solution_lines_san[0],
        vec!["Qxd8", "Rxd8", "Rxd8#"]
    );

    let scan_mod = modules
        .iter()
        .find(|m| m.module_id == "t5_calculation_scan_01")
        .unwrap_or_else(|| panic!("missing t5_calculation_scan_01"));
    assert_eq!(
        scan_mod.items[0].steps[0].auto_play_san.as_deref(),
        Some("Bxe5")
    );
    assert_eq!(
        scan_mod.items[2].solution_lines_san[0],
        vec!["Re8+", "Rxe8", "Qxd6"]
    );

    let tree_mod = modules
        .iter()
        .find(|m| m.module_id == "t5_calculation_tree_01")
        .unwrap_or_else(|| panic!("missing t5_calculation_tree_01"));
    assert_eq!(
        tree_mod.items[0].steps[4].auto_play_san.as_deref(),
        Some("Rxd8#")
    );
    assert_eq!(
        tree_mod.items[2].solution_lines_san[0],
        vec!["Qg8+", "Rxg8", "Nf7#"]
    );

    let pawns_mod = modules
        .iter()
        .find(|m| m.module_id == "t6_pawn_structures_01")
        .unwrap_or_else(|| panic!("missing t6_pawn_structures_01"));
    assert_eq!(
        pawns_mod.items[0].steps[0].auto_play_san.as_deref(),
        Some("Nd5")
    );
    assert_eq!(pawns_mod.items[1].solution_lines_san[0], vec!["Nd4"]);
    assert_eq!(pawns_mod.items[2].solution_lines_san[0], vec!["c4"]);

    let coord_mod = modules
        .iter()
        .find(|m| m.module_id == "t6_piece_coordination_01")
        .unwrap_or_else(|| panic!("missing t6_piece_coordination_01"));
    assert_eq!(
        coord_mod.items[0].steps[0].auto_play_san.as_deref(),
        Some("Re7")
    );
    assert_eq!(coord_mod.items[1].solution_lines_san[0], vec!["Ba3"]);
    assert_eq!(coord_mod.items[2].solution_lines_san[0], vec!["h3"]);

    let opp_mod = modules
        .iter()
        .find(|m| m.module_id == "t6_opposition_endgames_01")
        .unwrap_or_else(|| panic!("missing t6_opposition_endgames_01"));
    assert_eq!(
        opp_mod.items[0].steps[0].auto_play_san.as_deref(),
        Some("Ke6")
    );
    assert_eq!(
        opp_mod.items[2].solution_lines_san[0],
        vec!["Kd6", "Ke8", "Ke6"]
    );

    let adv_mod = modules
        .iter()
        .find(|m| m.module_id == "t7_advanced_combinations_01")
        .unwrap_or_else(|| panic!("missing t7_advanced_combinations_01"));
    assert_eq!(
        adv_mod.items[0].steps[0].auto_play_san.as_deref(),
        Some("Ne7+")
    );
    assert_eq!(
        adv_mod.items[1].solution_lines_san[0],
        vec!["Nd7", "Bxd7", "Qd8+", "Be8", "Qxe8#"]
    );

    let break_mod = modules
        .iter()
        .find(|m| m.module_id == "t7_pawn_break_trainer_01")
        .unwrap_or_else(|| panic!("missing t7_pawn_break_trainer_01"));
    assert_eq!(
        break_mod.items[0].steps[0].auto_play_san.as_deref(),
        Some("b5")
    );
    assert_eq!(
        break_mod.items[1].solution_lines_san[0],
        vec!["d5", "Bg4", "dxc6"]
    );
    assert_eq!(
        break_mod.items[2].solution_lines_san[0],
        vec!["e5", "Be7", "exf6"]
    );

    let qf_mod = modules
        .iter()
        .find(|m| m.module_id == "t7_quiet_forced_drills_01")
        .unwrap_or_else(|| panic!("missing t7_quiet_forced_drills_01"));
    assert_eq!(
        qf_mod.items[0].steps[0].auto_play_san.as_deref(),
        Some("Qh6")
    );
    assert_eq!(
        qf_mod.items[1].solution_lines_san[0],
        vec!["Qf6", "Bg7", "Qxg7#"]
    );
    assert_eq!(qf_mod.items[2].solution_lines_san[0], vec!["c8=R"]);

    let weak_mod = modules
        .iter()
        .find(|m| m.module_id == "t8_weak_squares_outposts_01")
        .unwrap_or_else(|| panic!("missing t8_weak_squares_outposts_01"));
    assert_eq!(
        weak_mod.items[0].steps[0].auto_play_san.as_deref(),
        Some("Nd5")
    );
    assert_eq!(weak_mod.items[1].solution_lines_san[0], vec!["Nd5"]);
    assert_eq!(weak_mod.items[2].solution_lines_san[0], vec!["a5"]);

    let imb_mod = modules
        .iter()
        .find(|m| m.module_id == "t8_imbalances_01")
        .unwrap_or_else(|| panic!("missing t8_imbalances_01"));
    assert_eq!(
        imb_mod.items[0].steps[0].auto_play_san.as_deref(),
        Some("cxd5")
    );
    assert_eq!(
        imb_mod.items[1].solution_lines_san[0],
        vec!["Bf3", "Nf6", "Bxb7"]
    );
    assert_eq!(imb_mod.items[2].solution_lines_san[0], vec!["Qg3"]);

    let pro_mod = modules
        .iter()
        .find(|m| m.module_id == "t8_prophylaxis_01")
        .unwrap_or_else(|| panic!("missing t8_prophylaxis_01"));
    assert_eq!(
        pro_mod.items[0].steps[0].auto_play_san.as_deref(),
        Some("a4")
    );
    assert_eq!(pro_mod.items[1].solution_lines_san[0], vec!["a4"]);
    assert_eq!(pro_mod.items[2].solution_lines_san[0], vec!["h3"]);

    let def_mod = modules
        .iter()
        .find(|m| m.module_id == "t9_defensive_resources_01")
        .unwrap_or_else(|| panic!("missing t9_defensive_resources_01"));
    assert_eq!(
        def_mod.items[0].steps[0].auto_play_san.as_deref(),
        Some("Re3+")
    );
    assert_eq!(
        def_mod.items[1].solution_lines_san[0],
        vec!["Qh3+", "Kg8", "Qe6+"]
    );
    assert_eq!(def_mod.items[2].solution_lines_san[0], vec!["Bc5+"]);

    let rook_mod = modules
        .iter()
        .find(|m| m.module_id == "t9_rook_endgames_01")
        .unwrap_or_else(|| panic!("missing t9_rook_endgames_01"));
    assert_eq!(
        rook_mod.items[0].steps[1].auto_play_san.as_deref(),
        Some("Rd4")
    );
    assert_eq!(
        rook_mod.items[0].steps[3].auto_play_san.as_deref(),
        Some("d8=Q")
    );
    assert_eq!(rook_mod.items[1].solution_lines_san[0], vec!["Rc6"]);
    assert_eq!(rook_mod.items[2].solution_lines_san[0], vec!["Rb6"]);

    let mq_mod = modules
        .iter()
        .find(|m| m.module_id == "t9_minor_queen_endgames_01")
        .unwrap_or_else(|| panic!("missing t9_minor_queen_endgames_01"));
    assert_eq!(
        mq_mod.items[0].steps[0].auto_play_san.as_deref(),
        Some("Qc4+")
    );
    assert_eq!(mq_mod.items[1].solution_lines_san[0], vec!["Kh8"]);
    assert_eq!(
        mq_mod.items[2].solution_lines_san[0],
        vec!["Bf5", "Kd5", "Bc8"]
    );
}

#[test]
fn rejects_illegal_fen_illegal_move_missing_honesty_tag_and_bad_schema() {
    let bad_schema = r#"{
        "schema_version": "9.9.9",
        "content_version": "2026.12.01",
        "module_id": "bad_schema",
        "tier": 1,
        "title": "Bad",
        "estimated_minutes": 5,
        "items": []
    }"#;
    assert!(matches!(
        compile_curriculum_module_json(bad_schema),
        Err(CurriculumError::UnsupportedSchemaVersion(_))
    ));

    let bad_source = r#"{
        "schema_version": "1.0.0",
        "content_version": "2026.12.01",
        "module_id": "bad_source",
        "tier": 1,
        "title": "Bad Source",
        "estimated_minutes": 5,
        "items": [{
            "id": "demo_1",
            "kind": "guided_demo",
            "fen": "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1",
            "steps": [{
                "explanation": "Pretending to be Stockfish",
                "annotation_source": "stockfish_eval",
                "highlights": ["e4"],
                "arrows": [],
                "auto_play_uci": "e2e4"
            }]
        }]
    }"#;
    assert!(matches!(
        compile_curriculum_module_json(bad_source),
        Err(CurriculumError::IllegalAnnotationSource(_))
    ));

    let illegal_move = r#"{
        "schema_version": "1.0.0",
        "content_version": "2026.12.01",
        "module_id": "illegal_move",
        "tier": 1,
        "title": "Illegal Move",
        "estimated_minutes": 5,
        "items": [{
            "id": "demo_1",
            "kind": "guided_demo",
            "fen": "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1",
            "steps": [{
                "explanation": "Illegal bishop jump over pawn",
                "annotation_source": "instructional_illustration",
                "highlights": ["e4"],
                "arrows": [],
                "auto_play_uci": "f1c4"
            }]
        }]
    }"#;
    assert!(matches!(
        compile_curriculum_module_json(illegal_move),
        Err(CurriculumError::IllegalMoveSequence { .. })
    ));

    let illegal_square = r#"{
        "schema_version": "1.0.0",
        "content_version": "2026.12.01",
        "module_id": "bad_sq",
        "tier": 1,
        "title": "Bad Square",
        "estimated_minutes": 5,
        "items": [{
            "id": "demo_1",
            "kind": "guided_demo",
            "fen": "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1",
            "steps": [{
                "explanation": "Invalid coordinate z9",
                "annotation_source": "instructional_illustration",
                "highlights": ["z9"],
                "arrows": []
            }]
        }]
    }"#;
    assert!(matches!(
        compile_curriculum_module_json(illegal_square),
        Err(CurriculumError::InvalidSquare(_))
    ));

    let bad_diagnosis_uci = r#"{
        "schema_version": "1.0.0",
        "content_version": "2026.12.01",
        "module_id": "bad_diag",
        "tier": 1,
        "title": "Bad Diag UCI",
        "estimated_minutes": 5,
        "items": [{
            "id": "ex_1",
            "kind": "tactical_exercise",
            "fen": "4k3/8/8/8/8/8/8/R3K3 w - - 0 1",
            "solution_lines": [["a1a2"]],
            "mistake_diagnoses": {
                "z9z9": "Invalid algebraic key"
            }
        }]
    }"#;
    assert!(matches!(
        compile_curriculum_module_json(bad_diagnosis_uci),
        Err(CurriculumError::InvalidSquare(_))
    ));
}

#[test]
fn interactive_exercise_evaluates_hints_wrong_move_diagnosis_auto_reply_and_checkpoints() {
    let modules = match builtin_curriculum_modules() {
        Ok(m) => m,
        Err(e) => panic!("builtin failed: {e}"),
    };
    let pins_mod = modules
        .iter()
        .find(|m| m.module_id == "t4_pins_01")
        .unwrap_or_else(|| panic!("missing t4_pins_01"));

    let mut ex = match ExerciseSession::start(pins_mod, "t4_pins_01_ex_1") {
        Ok(s) => s,
        Err(e) => panic!("exercise start failed: {e}"),
    };

    // 1. Progressive hints
    let hint1 = match ex.reveal_next_hint(None) {
        Ok(h) => h,
        Err(e) => panic!("{e}"),
    };
    assert_eq!(hint1.hints_revealed.len(), 1);
    assert_eq!(hint1.hint_highlights, vec!["e7", "e8"]);
    assert_eq!(hint1.accuracy_pct, 90);

    // 2. Illegal FIDE move is rejected without counting as legal mistake or mutating board
    let illegal = match ex.submit_move("e7", "e8", None) {
        Ok(r) => r,
        Err(e) => panic!("{e}"),
    };
    assert_eq!(illegal.outcome, ExerciseOutcomeKind::IllegalMove);
    assert_eq!(illegal.state.wrong_attempts, 0);

    // 3. Legal wrong move triggers curated mistake diagnosis & leaves board at start
    let wrong = match ex.submit_move("a1", "a7", None) {
        Ok(r) => r,
        Err(e) => panic!("{e}"),
    };
    assert!(!wrong.accepted);
    assert_eq!(wrong.outcome, ExerciseOutcomeKind::Incorrect);
    assert!(wrong
        .state
        .last_diagnosis
        .as_deref()
        .is_some_and(|d| d.contains("a7")));
    assert_eq!(wrong.state.accuracy_pct, 65);

    // 4. Correct first move triggers opponent reply auto-play
    let step1 = match ex.submit_move("a1", "e1", None) {
        Ok(r) => r,
        Err(e) => panic!("{e}"),
    };
    assert!(step1.accepted);
    assert_eq!(step1.outcome, ExerciseOutcomeKind::CorrectStep);
    assert_eq!(
        step1.learner_transition.as_ref().map(|t| t.san.as_str()),
        Some("Re1")
    );
    assert_eq!(
        step1
            .opponent_reply_transition
            .as_ref()
            .map(|t| t.san.as_str()),
        Some("Kf8")
    );

    // 5. Completing capture wins and marks solved!
    let solved = match ex.submit_move("e1", "e7", None) {
        Ok(r) => r,
        Err(e) => panic!("{e}"),
    };
    assert!(solved.accepted);
    assert_eq!(solved.outcome, ExerciseOutcomeKind::Solved);
    assert!(solved.state.completed);
    assert!(solved.state.passed);

    // 6. Checkpoint evaluation: 65% < 80% fails, clean 100% passes!
    let fail_cp = evaluate_checkpoint(
        pins_mod,
        &[ItemAttemptSummary {
            item_id: "t4_pins_01_ex_1".to_owned(),
            completed: true,
            accuracy_pct: solved.state.accuracy_pct,
            hints_used: 1,
        }],
    );
    assert!(!fail_cp.passed);

    let pass_cp = evaluate_checkpoint(
        pins_mod,
        &[ItemAttemptSummary {
            item_id: "t4_pins_01_ex_1".to_owned(),
            completed: true,
            accuracy_pct: 100,
            hints_used: 0,
        }],
    );
    assert!(pass_cp.passed);
}

#[test]
fn builds_study_atlas_with_verified_notation_encyclopedia_and_concept_dag() {
    let atlas_initial = match build_builtin_study_atlas(&[]) {
        Ok(a) => a,
        Err(e) => panic!("study atlas failed: {e}"),
    };
    assert_eq!(atlas_initial.concept_dag.nodes.len(), 27);
    assert_eq!(atlas_initial.concept_dag.edges.len(), 34);
    assert!(atlas_initial
        .concept_dag
        .nodes
        .iter()
        .any(|n| n.module_id == "t1_movement_01" && n.unlocked));
    assert!(atlas_initial
        .concept_dag
        .nodes
        .iter()
        .any(|n| n.module_id == "t4_pins_01" && !n.unlocked));
    assert!(atlas_initial
        .concept_dag
        .nodes
        .iter()
        .any(|n| n.module_id == "t6_endgames_01" && !n.unlocked));

    assert_eq!(atlas_initial.notation_symbols.len(), 8);
    assert!(atlas_initial
        .notation_symbols
        .iter()
        .any(|n| n.symbol == "#" && n.transition.san == "Ra8#"));
    assert!(atlas_initial
        .notation_symbols
        .iter()
        .any(|n| n.symbol == "O-O-O" && n.transition.san == "O-O-O"));
    assert!(atlas_initial
        .notation_symbols
        .iter()
        .any(|n| n.symbol == "Rae1" && n.transition.san == "Rae1"));

    assert_eq!(atlas_initial.encyclopedia.len(), 9);

    // Completing t1 unlocks t4 cleanly
    let atlas_after_t1 = match build_builtin_study_atlas(&["t1_movement_01".to_owned()]) {
        Ok(a) => a,
        Err(e) => panic!("{e}"),
    };
    assert!(atlas_after_t1
        .concept_dag
        .nodes
        .iter()
        .any(|n| n.module_id == "t1_movement_01" && n.completed));
    assert!(atlas_after_t1
        .concept_dag
        .nodes
        .iter()
        .any(|n| n.module_id == "t4_pins_01" && n.unlocked && !n.completed));

    // Broken prerequisite / cycle rejection in DAG validator
    let mut bad_mod = compile_curriculum_module_json(include_str!(
        "../../../assets/curriculum/t1_movement_01.json"
    ))
    .unwrap_or_else(|e| panic!("{e}"));
    bad_mod.prerequisites = vec!["missing_prereq".to_owned()];
    assert!(build_concept_dag(&[bad_mod], &[]).is_err());
}

#[test]
fn post_game_review_classifies_moves_detects_missed_wins_and_honors_offline_mode() {
    let f1 = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1";
    let f2 = "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq e3 0 1";
    let f3 = "rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq e6 0 2";
    let f4 = "rnbqkbnr/pppp1ppp/8/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R b KQkq - 1 2";

    // 1. Offline mode without UCI scores -> strictly Unreviewed / structural_facts_only / None accuracy
    let offline_inputs = vec![ReviewPlyEvalInput {
        ply: 1,
        node_id: 1,
        parent_node_id: 0,
        move_san: "e4".to_owned(),
        move_uci: "e2e4".to_owned(),
        side_to_move: "white".to_owned(),
        fen_before: f1.to_owned(),
        fen_after: f2.to_owned(),
        before_score_cp: None,
        before_mate_in: None,
        after_score_cp: None,
        after_mate_in: None,
        best_move_uci: None,
        best_move_san: None,
        search_depth: None,
        search_nodes: None,
        search_time_ms: None,
    }];
    let offline = match build_post_game_review(None, &offline_inputs) {
        Ok(r) => r,
        Err(e) => panic!("offline review failed: {e}"),
    };
    assert_eq!(offline.provenance_tag, "structural_facts_only");
    assert!(offline.white.accuracy_pct.is_none());
    assert_eq!(offline.white.unreviewed_count, 1);
    assert_eq!(
        offline.plies[0].classification,
        ReviewedMoveClassification::Unreviewed
    );

    // 2. Engine-grounded mode: Best, Blunder + MissedWin (White), MissedDefense (Black)
    let engine_inputs = vec![
        ReviewPlyEvalInput {
            ply: 1,
            node_id: 1,
            parent_node_id: 0,
            move_san: "e4".to_owned(),
            move_uci: "e2e4".to_owned(),
            side_to_move: "white".to_owned(),
            fen_before: f1.to_owned(),
            fen_after: f2.to_owned(),
            before_score_cp: Some(25),
            before_mate_in: None,
            after_score_cp: Some(25),
            after_mate_in: None,
            best_move_uci: Some("e2e4".to_owned()),
            best_move_san: Some("e4".to_owned()),
            search_depth: Some(14),
            search_nodes: Some(120_000),
            search_time_ms: Some(90),
        },
        ReviewPlyEvalInput {
            ply: 2,
            node_id: 2,
            parent_node_id: 1,
            move_san: "e5".to_owned(),
            move_uci: "e7e5".to_owned(),
            side_to_move: "black".to_owned(),
            fen_before: f2.to_owned(),
            fen_after: f3.to_owned(),
            // Equal before move (0 cp => 50% Black win), +250 White after move (~28.5% Black win) => MissedDefense!
            before_score_cp: Some(0),
            before_mate_in: None,
            after_score_cp: Some(250),
            after_mate_in: None,
            best_move_uci: Some("c7c5".to_owned()),
            best_move_san: Some("c5".to_owned()),
            search_depth: Some(14),
            search_nodes: Some(130_000),
            search_time_ms: Some(95),
        },
        ReviewPlyEvalInput {
            ply: 3,
            node_id: 3,
            parent_node_id: 2,
            move_san: "Nf3".to_owned(),
            move_uci: "g1f3".to_owned(),
            side_to_move: "white".to_owned(),
            fen_before: f3.to_owned(),
            fen_after: f4.to_owned(),
            // White held +280 cp (~73.7% win), dropped to +10 cp (~50.9% win) -> Blunder + MissedWin!
            before_score_cp: Some(280),
            before_mate_in: None,
            after_score_cp: Some(10),
            after_mate_in: None,
            best_move_uci: Some("d2d4".to_owned()),
            best_move_san: Some("d4".to_owned()),
            search_depth: Some(14),
            search_nodes: Some(140_000),
            search_time_ms: Some(100),
        },
    ];
    let grounded = match build_post_game_review(Some("Stockfish 17"), &engine_inputs) {
        Ok(r) => r,
        Err(e) => panic!("grounded review failed: {e}"),
    };
    assert_eq!(grounded.provenance_tag, "engine_grounded");
    assert_eq!(
        grounded.plies[0].classification,
        ReviewedMoveClassification::Best
    );
    assert_eq!(
        grounded.plies[1].special_tag,
        ReviewedSpecialTag::MissedDefense
    );
    assert_eq!(grounded.plies[2].special_tag, ReviewedSpecialTag::MissedWin);
    assert_eq!(
        grounded.plies[2].classification,
        ReviewedMoveClassification::Blunder
    );
    assert!(grounded.white.accuracy_pct.is_some());
    assert!(grounded.black.accuracy_pct.is_some());
    assert_eq!(grounded.critical_moments.len(), 2);
    assert!(grounded
        .mistake_dna
        .iter()
        .any(|d| d.pattern_key == "missed_win" && d.occurrences == 1));
    assert!(build_post_game_review(None, &[]).is_err());

    // 3. Regression: Black delivering checkmate (UCI `mate 0` or empty terminal PV)
    // must score 100% Black win (`Best`, 100% move accuracy), never inverted to White win / Blunder.
    let before_fools_mate = "rnbqkbnr/pppp1ppp/8/4p3/6P1/5P2/PPPPP2P/RNBQKBNR b KQkq - 0 2";
    let after_fools_mate = "rnb1kbnr/pppp1ppp/8/4p3/6Pq/5P2/PPPPP2P/RNBQKBNR w KQkq - 1 3";
    for after_mate in [Some(0), None] {
        let black_mate_report = match build_post_game_review(
            Some("Stockfish 17"),
            &[ReviewPlyEvalInput {
                ply: 4,
                node_id: 4,
                parent_node_id: 3,
                move_san: "Qh4#".to_owned(),
                move_uci: "d8h4".to_owned(),
                side_to_move: "black".to_owned(),
                fen_before: before_fools_mate.to_owned(),
                fen_after: after_fools_mate.to_owned(),
                before_score_cp: None,
                before_mate_in: Some(-1),
                after_score_cp: None,
                after_mate_in: after_mate,
                best_move_uci: Some("d8h4".to_owned()),
                best_move_san: Some("Qh4#".to_owned()),
                search_depth: Some(12),
                search_nodes: Some(500),
                search_time_ms: Some(5),
            }],
        ) {
            Ok(r) => r,
            Err(e) => panic!("black checkmate review failed: {e}"),
        };
        assert_eq!(
            black_mate_report.plies[0].classification,
            ReviewedMoveClassification::Best
        );
        assert_eq!(black_mate_report.plies[0].win_pct_after, Some(100.0));
        assert_eq!(black_mate_report.black.blunder_count, 0);
        assert_eq!(black_mate_report.black.accuracy_pct, Some(100.0));
    }
}

#[test]
fn visualization_labs_bundle_knight_hops_and_memory_grading_work() {
    let bundle = match build_builtin_visualization_labs() {
        Ok(b) => b,
        Err(e) => panic!("builtin visualization labs failed: {e}"),
    };
    assert!(bundle.coordinate_prompts.len() >= 12);
    assert_eq!(bundle.knight_challenges.len(), 3);
    assert_eq!(bundle.memory_puzzles.len(), 3);
    assert_eq!(bundle.blindfold_challenges.len(), 3);

    // Coordinate color verification
    assert_eq!(check_square_color("a1", false), Ok(true));
    assert_eq!(check_square_color("h1", true), Ok(true));
    assert_eq!(check_square_color("e4", true), Ok(true));
    assert!(check_square_color("z9", true).is_err());

    // Knight path verification & blocked square enforcement
    let corner = &bundle.knight_challenges[0];
    assert_eq!(corner.optimal_hops, 3);
    let illegal = match check_knight_hop("a1", "a3", "e4", &[]) {
        Ok(r) => r,
        Err(e) => panic!("check_knight_hop illegal failed: {e}"),
    };
    assert!(!illegal.legal);

    let blocked = match check_knight_hop("b1", "c3", "d5", &["c3".to_owned()]) {
        Ok(r) => r,
        Err(e) => panic!("check_knight_hop blocked failed: {e}"),
    };
    assert!(!blocked.legal);

    let legal_step = match check_knight_hop("a1", "b3", "e4", &[]) {
        Ok(r) => r,
        Err(e) => panic!("check_knight_hop legal failed: {e}"),
    };
    assert!(legal_step.legal);
    assert!(!legal_step.arrived);
    assert_eq!(legal_step.remaining_optimal_hops, Some(2));

    // Memory recall perfect & partial grading
    let mem0 = &bundle.memory_puzzles[0];
    let perfect = match grade_memory_reconstruction(&mem0.fen, &mem0.target_pieces) {
        Ok(g) => g,
        Err(e) => panic!("perfect memory grade failed: {e}"),
    };
    assert!(perfect.perfect);
    assert_eq!(perfect.accuracy_pct, 100.0);

    let mut wrong_submission = mem0.target_pieces.clone();
    wrong_submission[0] = MemoryPiecePlacement {
        square: mem0.target_pieces[0].square.clone(),
        color: mem0.target_pieces[0].color.clone(),
        kind: "bishop".to_owned(),
    };
    let partial = match grade_memory_reconstruction(&mem0.fen, &wrong_submission) {
        Ok(g) => g,
        Err(e) => panic!("partial memory grade failed: {e}"),
    };
    assert!(!partial.perfect);
    assert!(partial.accuracy_pct < 100.0);
    assert_eq!(partial.wrong_piece_squares.len(), 1);
}

#[test]
fn opening_repertoire_pgn_transpositions_custom_moves_and_deviations_work() {
    let builtins = match builtin_opening_repertoires() {
        Ok(r) => r,
        Err(e) => panic!("builtin repertoires failed: {e}"),
    };
    assert_eq!(builtins.len(), 3);

    // 1. Verify Zobrist transposition detection across 1. d4 Nf6 ... and 1. d4 d5 ... move orders!
    let d4_rep = &builtins[2];
    assert_eq!(d4_rep.id, "rep_white_d4_transposition");
    assert!(
        d4_rep.transposition_count >= 2,
        "expected QGD move-order transposition links in d4_rep, got {}",
        d4_rep.transposition_count
    );

    // 2. Custom PGN repertoire build + extending theory with legal move + rejecting illegal move
    let mut rep = match build_repertoire_from_pgn(
        "test_sicilian",
        "Test Sicilian",
        RepertoireSide::Black,
        "1. e4 c5 2. Nf3 d6 *",
    ) {
        Ok(r) => r,
        Err(e) => panic!("build_repertoire_from_pgn failed: {e}"),
    };
    let tail_id = rep.nodes.len() - 1;
    let added = match add_repertoire_move(&mut rep, tail_id, "d2d4", Some("Open Sicilian")) {
        Ok(id) => id,
        Err(e) => panic!("add_repertoire_move failed: {e}"),
    };
    assert_eq!(rep.nodes[added].move_san.as_deref(), Some("d4"));
    assert!(add_repertoire_move(&mut rep, tail_id, "e1e5", None).is_err());

    // 3. Repertoire Drill: Black repertoire from after 1. e4 (node 1) expects c5 and auto-replies 2. Nf3!
    let step_ok = match evaluate_repertoire_drill_move(&rep, 1, "c7c5") {
        Ok(s) => s,
        Err(e) => panic!("drill step_ok failed: {e}"),
    };
    assert!(step_ok.in_book);
    assert!(step_ok.expected_move);
    assert!(!step_ok.deviation_detected);
    assert_eq!(step_ok.auto_reply_san.as_deref(), Some("Nf3"));

    // Deviation: playing 1... e5 in a Sicilian repertoire flags deviation cleanly
    let step_dev = match evaluate_repertoire_drill_move(&rep, 1, "e7e5") {
        Ok(s) => s,
        Err(e) => panic!("drill step_dev failed: {e}"),
    };
    assert!(!step_dev.in_book);
    assert!(!step_dev.expected_move);
    assert!(step_dev.deviation_detected);
}

#[test]
fn master_games_archive_and_tablebase_honesty_work() {
    let all = match builtin_master_games() {
        Ok(g) => g,
        Err(e) => panic!("builtin_master_games failed: {e}"),
    };
    assert_eq!(all.len(), 18);
    assert_eq!(all[0].id, "morphy_opera_1858");
    assert_eq!(all[0].era, MasterGameEra::Romantic);
    assert_eq!(
        all[0].moves.last().map(|m| m.move_san.as_str()),
        Some("Rd8#")
    );
    assert!(all.iter().any(|g| g.id == "lasker_bauer_1889"));
    assert!(all.iter().any(|g| g.id == "lucena_rook_masterpiece"));

    // Verify all 5 eras are represented and every game carries verified metadata,
    // prediction checkpoints, and explicit public-domain + instructional attribution.
    for era in [
        MasterGameEra::Romantic,
        MasterGameEra::Classical,
        MasterGameEra::Hypermodern,
        MasterGameEra::SovietSchool,
        MasterGameEra::ModernComputational,
    ] {
        let count = all.iter().filter(|g| g.era == era).count();
        assert!(count >= 3, "era {era:?} has only {count} games");
    }

    let mut total_side_lines = 0usize;
    for game in &all {
        assert!(!game.eco.is_empty(), "{} missing ECO", game.id);
        assert!(
            !game.difficulty_tier.is_empty(),
            "{} missing difficulty_tier",
            game.id
        );
        assert!(!game.concepts.is_empty(), "{} missing concepts", game.id);
        assert!(
            game.source_attribution
                .contains("instructional_illustration"),
            "{} missing instructional_illustration provenance",
            game.id
        );
        assert!(
            !game.copyright_notice.is_empty(),
            "{} missing copyright_notice",
            game.id
        );
        assert!(
            !game.prediction_points.is_empty(),
            "{} missing prediction points",
            game.id
        );
        for pred in &game.prediction_points {
            assert_eq!(pred.hints.len(), 3, "{} pred hints len", game.id);
            assert_eq!(pred.annotation_source, "instructional_illustration");
            assert!(
                chess_core::parse_fen(&pred.fen_before).is_ok(),
                "{} pred fen invalid: {}",
                game.id,
                pred.fen_before
            );
            assert!(pred.ply >= 1 && pred.ply <= game.moves.len());
            assert_eq!(pred.target_san, game.moves[pred.ply - 1].move_san);
        }
        for line in &game.side_lines {
            assert_eq!(line.annotation_source, "instructional_illustration");
            assert!(!line.steps.is_empty(), "{} empty side line", game.id);
            assert!(chess_core::parse_fen(&line.anchor_fen).is_ok());
            total_side_lines += 1;
        }
    }
    assert!(
        total_side_lines >= 4,
        "expected >=4 RAV side lines across curated classics, got {total_side_lines}"
    );

    let filtered = match search_master_games(Some("Morphy"), Some("back_rank")) {
        Ok(f) => f,
        Err(e) => panic!("search_master_games failed: {e}"),
    };
    assert_eq!(filtered.len(), 1);
    assert_eq!(filtered[0].id, "morphy_opera_1858");

    // Structured era / concept / player / opening filters
    let hypermodern = match search_master_games_filtered(
        None,
        None,
        Some(MasterGameEra::Hypermodern),
        Some("zugzwang"),
        Some("Nimzowitsch"),
        Some("E18"),
    ) {
        Ok(f) => f,
        Err(e) => panic!("search_master_games_filtered failed: {e}"),
    };
    assert_eq!(hypermodern.len(), 1);
    assert_eq!(hypermodern[0].id, "saemisch_nimzowitsch_1923");

    // 1. Offline FIDE-proven insufficient material: K+N vs K
    let insuff = match inspect_endgame_tablebase_offline("4k3/8/8/8/8/8/4N3/4K3 w - - 0 1") {
        Ok(r) => r,
        Err(e) => panic!("insuff check failed: {e}"),
    };
    assert_eq!(insuff.provenance_tag, "fide_rules_proven");
    assert!(insuff.fide_proven_terminal);
    assert_eq!(insuff.category.as_deref(), Some("draw"));

    // 2. Ongoing 5-man Lucena position offline -> strictly tablebase_unavailable (no fabrication!)
    let lucena_fen = "3K4/3P4/5k2/8/8/8/1R6/3r4 w - - 0 1";
    let offline = match inspect_endgame_tablebase_offline(lucena_fen) {
        Ok(r) => r,
        Err(e) => panic!("lucena offline failed: {e}"),
    };
    assert_eq!(offline.total_pieces, 5);
    assert!(offline.eligible_7man_syzygy);
    assert_eq!(offline.provenance_tag, "tablebase_unavailable");
    assert_eq!(offline.category, None);

    // 3. Parsing authentic Syzygy JSON filters moves strictly by FIDE legality
    let sample_syzygy = r#"{"category":"win","dtz":21,"dtm":25,"moves":[{"uci":"b2f2","san":"Rf2+","category":"loss","dtz":-20,"dtm":-24},{"uci":"e1e8","san":"IllegalFake","category":"win","dtz":1,"dtm":1}]}"#;
    let verified = match parse_verified_syzygy_tablebase_response(lucena_fen, sample_syzygy) {
        Ok(v) => v,
        Err(e) => panic!("parse_verified_syzygy failed: {e}"),
    };
    assert_eq!(verified.provenance_tag, "syzygy_tablebase_verified");
    assert_eq!(verified.category.as_deref(), Some("win"));
    assert_eq!(verified.dtz, Some(21));
    assert_eq!(verified.top_moves.len(), 1);
    assert_eq!(verified.top_moves[0].san, "Rf2+");
}

#[test]
fn opponent_pgn_dossier_deep_calculation_and_study_notebook_work() {
    let dossier = match analyze_opponent_pgn_dossier("Rival, Elena", sample_opponent_prep_pgn()) {
        Ok(d) => d,
        Err(e) => panic!("analyze_opponent_pgn_dossier failed: {e}"),
    };
    assert_eq!(dossier.total_games, 3);
    assert_eq!(dossier.black_games, 3);
    assert_eq!(dossier.top_openings.len(), 2);
    assert!(dossier.top_openings[0].line_san.contains("1. e4 c5"));
    assert_eq!(dossier.top_openings[0].games_count, 2);

    // Deep calculation tree verifier (valid checkmate line vs illegal jump)
    let mates_fen = "r6k/6pp/7N/8/2Q5/8/8/6K1 w - - 0 1";
    let calc = match verify_deep_calculation_tree(
        mates_fen,
        &[
            CalculationBranchInput {
                label: "Smothered Mate".to_owned(),
                moves: vec!["Qg8+".to_owned(), "Rxg8".to_owned(), "Nf7#".to_owned()],
            },
            CalculationBranchInput {
                label: "Illegal Hop".to_owned(),
                moves: vec!["Kg8".to_owned()],
            },
        ],
    ) {
        Ok(c) => c,
        Err(e) => panic!("verify_deep_calculation_tree failed: {e}"),
    };
    assert_eq!(calc.branches.len(), 2);
    assert!(calc.branches[0].valid);
    assert!(calc.branches[0].ends_in_checkmate);
    assert_eq!(calc.branches[0].depth_plies, 3);
    assert!(!calc.branches[1].valid);
    assert!(calc.branches[1].error_message.is_some());

    // Personal Study Notebook validation
    let note = match validate_study_note(
        "note_1",
        "Smothered Finish",
        mates_fen,
        "calculation",
        "Check Ng5-f7 smothered motifs when g8 is pinned or overloaded.",
        Some("1. e4 e5 *"),
    ) {
        Ok(n) => n,
        Err(e) => panic!("validate_study_note failed: {e}"),
    };
    assert_eq!(note.tag, "calculation");
    assert!(validate_study_note("bad", "", mates_fen, "general", "body", None).is_err());
    assert!(validate_study_note("bad2", "title", "not_a_fen", "general", "body", None).is_err());
}

#[test]
fn fsrs_scheduler_mistake_dna_profiler_and_adaptive_queue_work() {
    let params = FsrsParameters::default();
    let card0 = FsrsCardState::new("tactic:pin_01", "pin", 10);

    // First review with Good grows stability and schedules >= 1 day ahead
    let r1 = match schedule_fsrs_review(&card0, FsrsRating::Good, 10, &params) {
        Ok(r) => r,
        Err(e) => panic!("first FSRS review failed: {e}"),
    };
    assert_eq!(r1.updated_card.reps, 1);
    assert_eq!(r1.updated_card.lapses, 0);
    assert!(r1.interval_days >= 1);
    assert_eq!(r1.next_due_day, 10 + r1.interval_days);

    // Subsequent Easy review on due day grows stability further & lowers difficulty
    let r2 =
        match schedule_fsrs_review(&r1.updated_card, FsrsRating::Easy, r1.next_due_day, &params) {
            Ok(r) => r,
            Err(e) => panic!("second FSRS review failed: {e}"),
        };
    assert!(r2.updated_card.stability > r1.updated_card.stability);
    assert!(r2.updated_card.difficulty < r1.updated_card.difficulty);
    assert!(r2.interval_days > r1.interval_days);

    // Forgetting curve decays monotonically with elapsed days
    assert!(
        fsrs_retrievability(2.0, r2.updated_card.stability)
            > fsrs_retrievability(14.0, r2.updated_card.stability)
    );

    // Lapse (Again) increments lapses, reduces stability, and schedules short relearn interval = 1
    let lapse_day = r2.next_due_day + 5;
    let r3 = match schedule_fsrs_review(&r2.updated_card, FsrsRating::Again, lapse_day, &params) {
        Ok(r) => r,
        Err(e) => panic!("lapse FSRS review failed: {e}"),
    };
    assert_eq!(r3.updated_card.lapses, 1);
    assert!(r3.updated_card.stability < r2.updated_card.stability);
    assert_eq!(r3.interval_days, 1);

    // Attempt telemetry -> objective FSRS rating mapping
    assert_eq!(
        recommend_fsrs_rating_from_attempt(false, 4000, 0, 1),
        FsrsRating::Again
    );
    assert_eq!(
        recommend_fsrs_rating_from_attempt(true, 4000, 1, 0),
        FsrsRating::Hard
    );
    assert_eq!(
        recommend_fsrs_rating_from_attempt(true, 3200, 0, 0),
        FsrsRating::Easy
    );
    assert_eq!(
        recommend_fsrs_rating_from_attempt(true, 9500, 0, 0),
        FsrsRating::Good
    );

    // Mistake DNA profiler ranks recurring high-loss 'pin' errors above clean 'fork' solves
    let events = vec![
        StudyTelemetryEvent {
            event_id: "e1".to_owned(),
            phase: GamePhaseBucket::Middlegame,
            motif: "pin".to_owned(),
            correct: false,
            severity_win_loss_pct: 22.0,
            solve_time_ms: 19_000,
            hints_used: 1,
            recorded_day: 12,
        },
        StudyTelemetryEvent {
            event_id: "e2".to_owned(),
            phase: GamePhaseBucket::Middlegame,
            motif: "pin".to_owned(),
            correct: false,
            severity_win_loss_pct: 16.0,
            solve_time_ms: 15_000,
            hints_used: 0,
            recorded_day: 13,
        },
        StudyTelemetryEvent {
            event_id: "e3".to_owned(),
            phase: GamePhaseBucket::Endgame,
            motif: "fork".to_owned(),
            correct: true,
            severity_win_loss_pct: 0.0,
            solve_time_ms: 3_500,
            hints_used: 0,
            recorded_day: 13,
        },
    ];
    let dna = analyze_mistake_dna_profile(&events);
    assert_eq!(dna.total_events, 3);
    assert_eq!(dna.dominant_weakness_motif.as_deref(), Some("pin"));
    assert_eq!(
        dna.dominant_weakness_phase,
        Some(GamePhaseBucket::Middlegame)
    );
    assert!(dna.top_weaknesses[0].weakness_score > dna.top_weaknesses[1].weakness_score);

    // Adaptive queue places due/weak 'pin' card above upcoming clean 'fork' card
    let c_fork = FsrsCardState {
        card_id: "tactic:fork_01".to_owned(),
        topic_tag: "fork".to_owned(),
        stability: 12.0,
        difficulty: 3.5,
        reps: 2,
        lapses: 0,
        elapsed_days: 3.0,
        scheduled_days: 12,
        due_day: 25,
        last_review_day: 13,
        last_rating: Some(FsrsRating::Easy),
    };
    let queue = rank_adaptive_review_queue(&[c_fork, r3.updated_card.clone()], &dna, 20, 10);
    assert_eq!(queue.len(), 2);
    assert_eq!(queue[0].card_id, "tactic:pin_01");
    assert!(queue[0].priority_score > queue[1].priority_score);
}

#[test]
fn storage_sync_bundle_integrity_validation_and_conflict_merge_work() {
    let start_fen = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1";
    let card_local = FsrsCardState::new("tactic:pin_01", "pin", 12);
    let mut card_remote = FsrsCardState::new("tactic:pin_01", "pin", 15);
    card_remote.reps = 3;
    card_remote.last_review_day = 12;

    let local_payload = StudioSyncPayload {
        fsrs_cards: vec![card_local],
        telemetry_events: vec![StudyTelemetryEvent {
            event_id: "ev_local".to_owned(),
            phase: GamePhaseBucket::Middlegame,
            motif: "pin".to_owned(),
            correct: false,
            severity_win_loss_pct: 18.0,
            solve_time_ms: 9000,
            hints_used: 1,
            recorded_day: 11,
        }],
        study_notes: vec![StudyNotebookNote {
            id: "note_1".to_owned(),
            title: "Pin Idea".to_owned(),
            fen: start_fen.to_owned(),
            tag: "opening".to_owned(),
            body: "Short note".to_owned(),
            line_pgn: None,
        }],
        custom_repertoires: Vec::new(),
        saved_pgns: vec![SavedPgnEntry {
            id: "pgn_1".to_owned(),
            title: "Sample".to_owned(),
            white: "White".to_owned(),
            black: "Black".to_owned(),
            result: "*".to_owned(),
            pgn: "1. e4 e5 2. Nf3 Nc6 *".to_owned(),
            updated_at_epoch_ms: 1000,
        }],
        settings: StudioSettingsSnapshot {
            updated_at_epoch_ms: 1000,
            ..StudioSettingsSnapshot::default()
        },
        gm_game_progress: vec![GmGameProgressSyncEntry {
            game_id: "morphy_opera_1858".to_owned(),
            study_mode: "replay".to_owned(),
            last_ply: 10,
            completed: false,
            prediction_attempts: 0,
            prediction_correct: 0,
            accuracy_pct: 0.0,
            updated_at_epoch_ms: 1000,
        }],
        gm_game_bookmarks: vec![GmGameBookmarkSyncEntry {
            bookmark_id: "bm_local".to_owned(),
            game_id: "morphy_opera_1858".to_owned(),
            ply: 19,
            fen: start_fen.to_owned(),
            label: "Nxb5".to_owned(),
            created_at_epoch_ms: 1000,
        }],
        gm_game_notes: Vec::new(),
        gm_offline_packs: Vec::new(),
    };

    let remote_payload = StudioSyncPayload {
        fsrs_cards: vec![card_remote],
        telemetry_events: vec![StudyTelemetryEvent {
            event_id: "ev_remote".to_owned(),
            phase: GamePhaseBucket::Endgame,
            motif: "endgame_technique".to_owned(),
            correct: true,
            severity_win_loss_pct: 0.0,
            solve_time_ms: 4200,
            hints_used: 0,
            recorded_day: 12,
        }],
        study_notes: vec![StudyNotebookNote {
            id: "note_2".to_owned(),
            title: "Remote Endgame Idea".to_owned(),
            fen: "4k3/8/8/8/8/8/4P3/4K3 w - - 0 1".to_owned(),
            tag: "endgame".to_owned(),
            body: "Check key squares before advancing.".to_owned(),
            line_pgn: None,
        }],
        custom_repertoires: Vec::new(),
        saved_pgns: Vec::new(),
        settings: StudioSettingsSnapshot {
            app_theme_mode: " DARK ".to_owned(),
            theme_preset: "wooden".to_owned(),
            custom_theme_json: Some("{\"dark_square\":4280039005}".to_owned()),
            sync_endpoint_url: Some("https://sync.example.org/v1".to_owned()),
            onboarding_completed: true,
            onboarding_skill_level: " ADVANCED ".to_owned(),
            video_defaults_json: Some("{\"aspect\":\"portrait9x16\",\"fps\":30}".to_owned()),
            updated_at_epoch_ms: 2500,
            ..StudioSettingsSnapshot::default()
        },
        gm_game_progress: vec![GmGameProgressSyncEntry {
            game_id: "morphy_opera_1858".to_owned(),
            study_mode: "guess_move".to_owned(),
            last_ply: 33,
            completed: true,
            prediction_attempts: 2,
            prediction_correct: 2,
            accuracy_pct: 100.0,
            updated_at_epoch_ms: 2500,
        }],
        gm_game_bookmarks: Vec::new(),
        gm_game_notes: vec![GmGameNoteSyncEntry {
            note_id: "note_gm_remote".to_owned(),
            game_id: "morphy_opera_1858".to_owned(),
            ply: 31,
            fen: start_fen.to_owned(),
            body: "16. Qb8+ decoys the d7 knight".to_owned(),
            updated_at_epoch_ms: 2500,
        }],
        gm_offline_packs: vec![GmOfflinePackSyncEntry {
            pack_id: "pack_romantic".to_owned(),
            era: "romantic".to_owned(),
            title: "Romantic Classics Pack".to_owned(),
            game_count: 3,
            downloaded: true,
            bytes_size: 10240,
            updated_at_epoch_ms: 2500,
        }],
    };

    let exported = match export_verified_sync_bundle("b_remote", "dev_b", 2500, remote_payload) {
        Ok(b) => b,
        Err(e) => panic!("export_verified_sync_bundle failed: {e}"),
    };
    assert_eq!(exported.schema_version, SYNC_BUNDLE_SCHEMA_VERSION);
    assert_eq!(exported.checksum_fnv1a64.len(), 16);

    let exported_json = match serde_json::to_string(&exported) {
        Ok(s) => s,
        Err(e) => panic!("serialize bundle failed: {e}"),
    };

    // Tampered checksum rejected cleanly
    let tampered_json = exported_json.replace(&exported.checksum_fnv1a64, "0000000000000000");
    assert!(
        verify_and_merge_sync_bundles(&local_payload, &tampered_json, "m1", "dev_a", 3000).is_err()
    );

    // Non-HTTPS non-localhost endpoint rejected cleanly
    assert!(validate_sync_endpoint_url(Some("http://evil.example.com/sync")).is_err());
    assert!(validate_sync_endpoint_url(Some("http://127.0.0.1:8080/sync")).is_ok());

    // Valid merge resolves conflict cleanly and preserves union + newer progress
    let merged = match verify_and_merge_sync_bundles(
        &local_payload,
        &exported_json,
        "merge_1",
        "dev_a",
        3000,
    ) {
        Ok(m) => m,
        Err(e) => panic!("verify_and_merge_sync_bundles failed: {e}"),
    };
    assert_eq!(merged.total_cards, 1);
    assert_eq!(merged.merged_bundle.payload.fsrs_cards[0].reps, 3);
    assert_eq!(merged.total_events, 2);
    assert_eq!(merged.total_notes, 2);
    assert_eq!(merged.total_pgns, 1);
    assert_eq!(merged.merged_bundle.payload.settings.theme_preset, "wooden");
    assert_eq!(merged.merged_bundle.payload.gm_game_progress.len(), 1);
    assert!(merged.merged_bundle.payload.gm_game_progress[0].completed);
    assert_eq!(merged.merged_bundle.payload.gm_game_bookmarks.len(), 1);
    assert_eq!(merged.merged_bundle.payload.gm_game_notes.len(), 1);
    assert_eq!(merged.merged_bundle.payload.gm_offline_packs.len(), 1);
    assert_eq!(merged.merged_bundle.payload.settings.app_theme_mode, "dark");
    assert!(merged.merged_bundle.payload.settings.onboarding_completed);
    assert_eq!(
        merged.merged_bundle.payload.settings.onboarding_skill_level,
        "advanced"
    );
    assert_eq!(
        merged
            .merged_bundle
            .payload
            .settings
            .video_defaults_json
            .as_deref(),
        Some("{\"aspect\":\"portrait9x16\",\"fps\":30}")
    );
    assert_eq!(
        merged
            .merged_bundle
            .payload
            .settings
            .custom_theme_json
            .as_deref(),
        Some("{\"dark_square\":4280039005}")
    );
    assert!(merged.conflicts_resolved >= 2);
}

#[test]
fn video_render_plan_covers_initial_and_every_white_black_ply_with_castling_ep_and_promotion() {
    // Exercises castling (O-O), annotations, checks, and captures across White & Black plies
    let pgn = r#"[Event "Parity Verification"]
[White "Alpha"]
[Black "Beta"]
[Result "1-0"]

1. e4 e5 {Opening symmetry} 2. Nf3 Nc6 3. Bc4 Bc5 4. O-O Nf6 5. c3 {Prepares central push} O-O 6. d4 exd4 7. cxd4 Bb6 8. Bxf7+ Kxf7 9. d5 Ne7 1-0"#;

    let plan = match study_core::build_video_render_plan(&VideoRenderRequest {
        pgn: pgn.to_owned(),
        title: None,
        aspect: VideoAspectPreset::Landscape16x9,
        resolution: VideoResolutionPreset::FullHd1080p,
        fps: 30,
        ms_per_ply: 800,
        intro_ms: 500,
        outro_ms: 1200,
        include_arrows: true,
        include_annotations: true,
        source_attribution: Some("Test Attribution".to_owned()),
    }) {
        Ok(p) => p,
        Err(e) => panic!("build_video_render_plan failed: {e}"),
    };

    assert_eq!(plan.width, 1920);
    assert_eq!(plan.height, 1080);
    assert_eq!(plan.total_plies, 18);
    assert_eq!(plan.frames.len(), 19);
    assert_eq!(plan.frames[0].san, "Start");
    assert_eq!(plan.frames[7].san, "O-O");
    assert_eq!(
        plan.frames[9].comment.as_deref(),
        Some("Prepares central push")
    );
    assert_eq!(plan.frames[2].comment.as_deref(), Some("Opening symmetry"));
    assert_eq!(plan.frames[1].arrow_from.as_deref(), Some("e2"));
    assert_eq!(plan.frames[1].arrow_to.as_deref(), Some("e4"));
    assert_eq!(plan.frames[15].san, "Bxf7+");
    assert_eq!(plan.frames[15].checking_king_square.as_deref(), Some("g8"));
    let frame_sum: u32 = plan.frames.iter().map(|f| f.frame_count).sum();
    assert_eq!(plan.total_frames, frame_sum);
    for (idx, frame) in plan.frames.iter().enumerate() {
        assert_eq!(frame.ply, idx);
        assert!(frame.core_snapshot.is_some());
        assert!(chess_core::parse_fen(&frame.fen).is_ok());
        if idx > 0 {
            assert!(!frame.core_deltas.is_empty());
        }
    }

    // Separate focused PGN exercising En Passant + Promotion explicitly
    let ep_promo_pgn = r#"[Event "EP & Promo Parity"]
[White "W"]
[Black "B"]
[Result "1-0"]

1. e4 a6 2. e5 d5 3. exd6 {En passant capture} Nf6 4. dxc7 Qd7 5. cxb8=Q 1-0"#;
    let ep_plan = match study_core::build_video_render_plan(&VideoRenderRequest {
        pgn: ep_promo_pgn.to_owned(),
        title: Some("EP + Promo".to_owned()),
        aspect: VideoAspectPreset::Square1x1,
        resolution: VideoResolutionPreset::Hd720p,
        fps: 24,
        ms_per_ply: 500,
        intro_ms: 400,
        outro_ms: 800,
        include_arrows: true,
        include_annotations: true,
        source_attribution: None,
    }) {
        Ok(p) => p,
        Err(e) => panic!("ep/promo video plan failed: {e}"),
    };
    assert_eq!(ep_plan.width, 720);
    assert_eq!(ep_plan.height, 720);
    assert_eq!(ep_plan.frames.len(), 10);
    assert_eq!(ep_plan.frames[5].san, "exd6");
    assert_eq!(ep_plan.frames[9].san, "cxb8=Q");
    assert!(study_core::build_video_render_plan(&VideoRenderRequest {
        pgn: "   ".to_owned(),
        title: None,
        aspect: VideoAspectPreset::Landscape16x9,
        resolution: VideoResolutionPreset::Hd720p,
        fps: 30,
        ms_per_ply: 1000,
        intro_ms: 500,
        outro_ms: 1000,
        include_arrows: true,
        include_annotations: true,
        source_attribution: None,
    })
    .is_err());
}
