//! Thin typed C-ABI and WASM bridge surface connecting Flutter UI to Rust core crates (`ADR-0006`).

pub mod curriculum_service;
pub mod dto;
pub mod engine_service;
pub mod ffi_exports;
pub mod service;

/// Returns a human-readable workspace readiness banner from the Rust core.
pub fn studio_core_banner() -> String {
    format!(
        "Chess Mastery Studio Core ({})",
        chess_core::core_contract_version()
    )
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::dto::{
        BridgeEnvelope, CommittedTransitionDto, PgnSessionCreatedDto, PieceDeltaDto,
        SessionCreatedDto,
    };

    #[test]
    fn banner_reports_core_version() {
        assert_eq!(
            studio_core_banner(),
            format!(
                "Chess Mastery Studio Core ({})",
                chess_core::core_contract_version()
            )
        );
    }

    #[test]
    fn service_session_transactions_epoch_guard_and_preview_isolation() {
        let created_raw = service::handle_create_session(None);
        let created: BridgeEnvelope<SessionCreatedDto> = match serde_json::from_str(&created_raw) {
            Ok(v) => v,
            Err(e) => panic!("deserialize SessionCreatedDto failed: {e}"),
        };
        assert!(created.ok);
        let sess_data = match created.data {
            Some(d) => d,
            None => panic!("missing data"),
        };
        let sid = sess_data.session_id;
        assert_eq!(sess_data.snapshot.epoch, 0);
        assert_eq!(sess_data.legal_moves.len(), 20);

        // Apply 1. e4
        let move_raw = service::handle_apply_move(
            sid,
            r#"{"expected_epoch":0,"from":"e2","to":"e4","promotion":null}"#,
        );
        let moved: BridgeEnvelope<CommittedTransitionDto> = match serde_json::from_str(&move_raw) {
            Ok(v) => v,
            Err(e) => panic!("{e}"),
        };
        assert!(moved.ok);
        let tr = match moved.data {
            Some(d) => d,
            None => panic!("missing transition"),
        };
        assert_eq!(tr.epoch, 1);
        assert_eq!(tr.san, "e4");
        assert!(matches!(
            tr.deltas.first(),
            Some(PieceDeltaDto::Moved { .. })
        ));

        // Stale epoch rejected
        let stale_raw = service::handle_apply_move(
            sid,
            r#"{"expected_epoch":0,"from":"e7","to":"e5","promotion":null}"#,
        );
        let stale: BridgeEnvelope<CommittedTransitionDto> = match serde_json::from_str(&stale_raw) {
            Ok(v) => v,
            Err(e) => panic!("{e}"),
        };
        assert!(!stale.ok);
        assert_eq!(
            stale.error.as_ref().map(|e| e.code.as_str()),
            Some("StaleEpoch")
        );

        // Isolated preview leaves epoch and snapshot untouched
        let prev_raw = service::handle_preview_from_session(
            sid,
            r#"[{"from":"e7","to":"e5","promotion":null},{"from":"g1","to":"f3","promotion":null}]"#,
        );
        let prev: BridgeEnvelope<Vec<CommittedTransitionDto>> =
            match serde_json::from_str(&prev_raw) {
                Ok(v) => v,
                Err(e) => panic!("{e}"),
            };
        assert!(prev.ok);
        assert_eq!(prev.data.as_ref().map(Vec::len), Some(2));

        let snap_raw = service::handle_snapshot(sid);
        let snap: BridgeEnvelope<crate::dto::BoardSnapshotDto> =
            match serde_json::from_str(&snap_raw) {
                Ok(v) => v,
                Err(e) => panic!("{e}"),
            };
        assert_eq!(snap.data.as_ref().map(|s| s.epoch), Some(1));
        assert_eq!(
            snap.data.as_ref().map(|s| s.fen.as_str()),
            Some("rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq e3 0 1")
        );

        // Undo & Redo
        let undo_raw = service::handle_undo(sid, 1);
        let undo: BridgeEnvelope<CommittedTransitionDto> = match serde_json::from_str(&undo_raw) {
            Ok(v) => v,
            Err(e) => panic!("{e}"),
        };
        assert!(undo.ok);
        assert_eq!(undo.data.as_ref().map(|u| u.epoch), Some(2));

        let redo_raw = service::handle_redo(sid, 2, 0);
        let redo: BridgeEnvelope<CommittedTransitionDto> = match serde_json::from_str(&redo_raw) {
            Ok(v) => v,
            Err(e) => panic!("{e}"),
        };
        assert!(redo.ok);
        assert_eq!(redo.data.as_ref().map(|r| r.san.as_str()), Some("e4"));

        // PGN parse + destroy
        let pgn_raw = service::handle_parse_pgn("1. d4 d5 1/2-1/2");
        let pgn: BridgeEnvelope<PgnSessionCreatedDto> = match serde_json::from_str(&pgn_raw) {
            Ok(v) => v,
            Err(e) => panic!("{e}"),
        };
        assert!(pgn.ok);
        let pgn_sid = match pgn.data {
            Some(d) => d.session_id,
            None => panic!("missing pgn data"),
        };

        assert!(service::handle_destroy_session(sid).contains("true"));
        assert!(service::handle_destroy_session(pgn_sid).contains("true"));
    }

    #[test]
    fn engine_service_missing_binary_and_wasm_machine_roundtrip() {
        let missing = engine_service::handle_native_engine_connect(
            r#"{"binary_path":"missing_stockfish_binary_321.exe"}"#,
        );
        let parsed_err: BridgeEnvelope<engine_service::NativeEngineConnectedDto> =
            match serde_json::from_str(&missing) {
                Ok(v) => v,
                Err(e) => panic!("{e}"),
            };
        assert!(!parsed_err.ok);
        assert_eq!(
            parsed_err.error.as_ref().map(|e| e.code.as_str()),
            Some("BinaryNotFound")
        );

        let created_raw =
            engine_service::handle_uci_machine_create(r#"{"transport_label":"web-worker"}"#, 0);
        let created: BridgeEnvelope<engine_service::MachineCreatedDto> =
            match serde_json::from_str(&created_raw) {
                Ok(v) => v,
                Err(e) => panic!("{e}"),
            };
        assert!(created.ok);
        let mid = match created.data {
            Some(ref d) => d.machine_id,
            None => panic!("missing MachineCreatedDto"),
        };

        let _ = engine_service::handle_uci_machine_on_line(mid, "uciok", 5);
        let _ = engine_service::handle_uci_machine_on_line(mid, "readyok", 10);

        let search_raw = engine_service::handle_uci_machine_request_search(
            mid,
            r#"{"session_id":1,"state_epoch":0,"fen":"rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1","multipv":1,"limit":{"Depth":8},"analyse_mode":true}"#,
            15,
        );
        let search_step: BridgeEnvelope<engine_service::MachineStepDto> =
            match serde_json::from_str(&search_raw) {
                Ok(v) => v,
                Err(e) => panic!("{e}"),
            };
        assert!(search_step.ok);

        let info_raw = engine_service::handle_uci_machine_on_line(
            mid,
            "info depth 8 multipv 1 score cp 32 nodes 400 time 10 pv e2e4 e7e5",
            25,
        );
        let info_step: BridgeEnvelope<engine_service::MachineStepDto> =
            match serde_json::from_str(&info_raw) {
                Ok(v) => v,
                Err(e) => panic!("{e}"),
            };
        let eval = match info_step.data.and_then(|d| d.evaluation) {
            Some(ev) => ev,
            None => panic!("expected evaluation"),
        };
        assert_eq!(eval.lines[0].san_moves, vec!["e4", "e5"]);
        assert!(engine_service::handle_uci_machine_destroy(mid).contains("true"));

        // Null-move FEN & Position Editor legality validation
        let null_raw = engine_service::handle_null_move_fen(
            "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq e3 0 1",
        );
        assert!(null_raw.contains("w KQkq - 1 2"));

        let bad_setup =
            engine_service::handle_validate_position_fen("4k3/8/8/8/8/8/8/4K2P w - - 0 1");
        assert!(bad_setup.contains("\"ok\":false"));

        // Structural Position X-Ray & SEE Exchange Breakdown bridge check
        let xray_raw = engine_service::handle_analyze_position("4k3/3n4/8/1B6/8/8/8/4K3 w - - 0 1");
        let xray_env: BridgeEnvelope<analysis_core::PositionXRayReport> =
            match serde_json::from_str(&xray_raw) {
                Ok(v) => v,
                Err(e) => panic!("{e}"),
            };
        let xray = match xray_env.data {
            Some(x) => x,
            None => panic!("expected xray data"),
        };
        assert_eq!(xray.squares.len(), 64);
        assert!(xray
            .pins
            .iter()
            .any(|p| p.pinned_square == "d7" && p.is_absolute));

        // Variation tree inspect, annotate, promote, delete roundtrip
        let pgn_raw = service::handle_parse_pgn("1. e4 e5 (1... c5 2. Nf3) 2. Nf3 *");
        let pgn_env: BridgeEnvelope<dto::PgnSessionCreatedDto> =
            match serde_json::from_str(&pgn_raw) {
                Ok(v) => v,
                Err(e) => panic!("{e}"),
            };
        let pgn_sess = match pgn_env.data {
            Some(s) => s,
            None => panic!("expected parsed PGN session"),
        };
        let tree_raw = service::handle_get_variation_tree(pgn_sess.session_id);
        let tree_env: BridgeEnvelope<dto::SessionTreeSnapshotDto> =
            match serde_json::from_str(&tree_raw) {
                Ok(v) => v,
                Err(e) => panic!("{e}"),
            };
        let tree_snap = match tree_env.data {
            Some(t) => t,
            None => panic!("expected tree snapshot"),
        };
        let c5_node = match tree_snap
            .tree
            .nodes
            .iter()
            .find(|n| n.san.as_deref() == Some("c5"))
        {
            Some(n) => n.clone(),
            None => panic!("expected c5 sideline node"),
        };
        let ann_raw = service::handle_set_node_comment(
            pgn_sess.session_id,
            tree_snap.tree.epoch,
            c5_node.id,
            "\"Sicilian defense\"",
        );
        let ann_env: BridgeEnvelope<dto::SessionTreeSnapshotDto> =
            match serde_json::from_str(&ann_raw) {
                Ok(v) => v,
                Err(e) => panic!("{e}"),
            };
        let ann_snap = match ann_env.data {
            Some(t) => t,
            None => panic!("expected comment update snapshot"),
        };
        assert!(ann_snap
            .tree
            .nodes
            .iter()
            .any(|n| n.id == c5_node.id && n.comment.as_deref() == Some("Sicilian defense")));

        let nag_raw = service::handle_set_node_nags(
            pgn_sess.session_id,
            ann_snap.tree.epoch,
            c5_node.id,
            "[1]",
        );
        let nag_env: BridgeEnvelope<dto::SessionTreeSnapshotDto> =
            match serde_json::from_str(&nag_raw) {
                Ok(v) => v,
                Err(e) => panic!("{e}"),
            };
        let nag_snap = match nag_env.data {
            Some(t) => t,
            None => panic!("expected nag update snapshot"),
        };
        let prom_raw =
            service::handle_promote_variation(pgn_sess.session_id, nag_snap.tree.epoch, c5_node.id);
        let prom_env: BridgeEnvelope<dto::SessionTreeSnapshotDto> =
            match serde_json::from_str(&prom_raw) {
                Ok(v) => v,
                Err(e) => panic!("{e}"),
            };
        let prom_snap = match prom_env.data {
            Some(t) => t,
            None => panic!("expected promoted tree snapshot"),
        };
        let e4_node = match prom_snap
            .tree
            .nodes
            .iter()
            .find(|n| n.san.as_deref() == Some("e4"))
        {
            Some(n) => n,
            None => panic!("expected e4 node"),
        };
        assert_eq!(e4_node.children_ids.first().copied(), Some(c5_node.id));
        let del_raw =
            service::handle_delete_variation(pgn_sess.session_id, prom_snap.tree.epoch, c5_node.id);
        let del_env: BridgeEnvelope<dto::SessionTreeSnapshotDto> =
            match serde_json::from_str(&del_raw) {
                Ok(v) => v,
                Err(e) => panic!("{e}"),
            };
        let del_snap = match del_env.data {
            Some(t) => t,
            None => panic!("expected deleted tree snapshot"),
        };
        assert!(!del_snap.tree.nodes.iter().any(|n| n.id == c5_node.id));
        assert!(service::handle_destroy_session(pgn_sess.session_id).contains("true"));

        // Built-in Curriculum bundle & compile endpoint verification
        let bundle_raw = curriculum_service::handle_list_builtin_curriculum();
        let bundle_env: BridgeEnvelope<Vec<curriculum_service::CompiledCurriculumModuleDto>> =
            match serde_json::from_str(&bundle_raw) {
                Ok(v) => v,
                Err(e) => panic!("{e}"),
            };
        let modules = match bundle_env.data {
            Some(m) => m,
            None => panic!("expected compiled curriculum modules"),
        };
        assert_eq!(modules.len(), 27);
        assert_eq!(
            modules[0].items[0].steps[0].annotation_source,
            "instructional_illustration"
        );

        // Exercise runner, hint reveal, wrong-move diagnosis, auto-reply & checkpoint roundtrip
        let ex_raw = curriculum_service::handle_start_exercise(
            r#"{"module_id":"t4_pins_01","item_id":"t4_pins_01_ex_1"}"#,
        );
        let ex_env: BridgeEnvelope<curriculum_service::ExerciseStateDto> =
            match serde_json::from_str(&ex_raw) {
                Ok(v) => v,
                Err(e) => panic!("{e}"),
            };
        let ex = match ex_env.data {
            Some(s) => s,
            None => panic!("expected started exercise"),
        };
        let hint_raw = curriculum_service::handle_request_exercise_hint(ex.exercise_id, -1);
        assert!(hint_raw.contains("e7"));
        let move_raw = curriculum_service::handle_submit_exercise_move(
            ex.exercise_id,
            r#"{"from":"a1","to":"e1","promotion":null}"#,
        );
        assert!(move_raw.contains("correct_step"));
        assert!(curriculum_service::handle_destroy_exercise(ex.exercise_id).contains("true"));
        let cp_raw = curriculum_service::handle_evaluate_checkpoint(
            r#"{"module_id":"t4_pins_01","attempts":[{"item_id":"t4_pins_01_ex_1","completed":true,"accuracy_pct":100,"hints_used":0}]}"#,
        );
        assert!(cp_raw.contains("\"passed\":true"));

        // Study Atlas (Concept DAG + Visual Notation + Encyclopedia) roundtrip
        let atlas_raw = curriculum_service::handle_get_study_atlas(r#"["t1_movement_01"]"#);
        let atlas_env: BridgeEnvelope<curriculum_service::StudyAtlasDto> =
            match serde_json::from_str(&atlas_raw) {
                Ok(v) => v,
                Err(e) => panic!("{e}"),
            };
        let atlas = match atlas_env.data {
            Some(a) => a,
            None => panic!("expected study atlas"),
        };
        assert_eq!(atlas.notation_symbols.len(), 8);
        assert_eq!(atlas.encyclopedia.len(), 9);
        assert!(atlas
            .concept_dag
            .nodes
            .iter()
            .any(|n| n.module_id == "t4_pins_01" && n.unlocked));

        // Grounded Coach explain_position roundtrip (offline vs engine-grounded)
        let coach_offline_raw = engine_service::handle_explain_position(
            r#"{"fen":"r3k3/2N5/8/8/8/8/8/4K3 b - - 0 1","pv_lines":[],"focus_question":"threats"}"#,
        );
        assert!(coach_offline_raw.contains(r#""ok":true"#));
        assert!(coach_offline_raw.contains("structural_facts_only"));

        let coach_grounded_raw = engine_service::handle_explain_position(
            r#"{"fen":"r3k3/2N5/8/8/8/8/8/4K3 b - - 0 1","engine_name":"Stockfish 17","pv_lines":[{"multipv":1,"depth":16,"nodes":120000,"time_ms":80,"score_cp":590,"mate_in":null,"pv_moves":["Ke8-d7","Nc7xa8"]}],"focus_question":"plan"}"#,
        );
        assert!(coach_grounded_raw.contains(r#""ok":true"#));
        assert!(coach_grounded_raw.contains("engine_grounded"));
        assert!(coach_grounded_raw.contains("Ke8-d7"));

        let coach_bad_raw = engine_service::handle_explain_position("{not json");
        assert!(coach_bad_raw.contains(r#""ok":false"#));

        // Subphase 7.2 candidate-move diagnosis & grounded LLM prompt FFI roundtrips
        let diag_raw = engine_service::handle_diagnose_candidate_move(
            r#"{"fen":"4k3/8/3p4/8/8/5N2/8/4K3 w - - 0 1","from":"f3","to":"e5","before_score_cp":320,"after_score_cp":-180,"engine_name":"Stockfish 17","best_alternative_san":"Nd4"}"#,
        );
        assert!(diag_raw.contains(r#""ok":true"#));
        assert!(diag_raw.contains("blunder"));
        assert!(diag_raw.contains("Nd4"));

        let prompt_raw = engine_service::handle_build_llm_coach_prompt(
            r#"{"fen":"4k3/8/3p4/8/8/5N2/8/4K3 w - - 0 1","focus_question":"threats"}"#,
        );
        assert!(prompt_raw.contains(r#""ok":true"#));
        assert!(prompt_raw.contains("structural_facts_only"));

        // Subphase 7.3 Think-Like-a-GM workflow FFI roundtrip
        let gm_raw = engine_service::handle_evaluate_gm_workflow(
            r#"{"fen":"r1bqkbnr/pppp1ppp/2n5/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR b KQkq - 3 3","candidates":[{"from":"g8","to":"f6"},{"from":"g7","to":"g6"}],"chosen_uci":"g8f6"}"#,
        );
        assert!(gm_raw.contains(r#""ok":true"#));
        assert!(gm_raw.contains(r#""blunder_check_passed":false"#));
        assert!(gm_raw.contains("Qxf7#"));

        // Subphase 8.1 Playing Mode style move selection FFI roundtrip
        let style_raw = engine_service::handle_select_style_move(
            r#"{"fen":"4k3/4p3/8/3p4/4Q3/8/8/4K3 w - - 0 1","style":"aggressive","evaluation":{"session_id":1,"state_epoch":1,"search_id":1,"depth":10,"seldepth":12,"nodes":1000,"nps":50000,"time_ms":20,"lines":[{"multipv":1,"score":{"type":"Centipawns","value":110},"bound":"exact","wdl":null,"uci_moves":["e4e2"],"san_moves":["Qe2"]},{"multipv":2,"score":{"type":"Centipawns","value":95},"bound":"exact","wdl":null,"uci_moves":["e4e7"],"san_moves":["Qxe7+"]}],"best_move_uci":"e4e2","ponder_move_uci":null,"is_complete":true}}"#,
        );
        assert!(style_raw.contains(r#""ok":true"#));
        assert!(style_raw.contains("e4e7"));

        // Subphase 8.2 Post-Game Review offline & engine-grounded FFI roundtrips
        let offline_review = curriculum_service::handle_evaluate_post_game_review(
            r#"{"engine_name":null,"plies":[{"ply":1,"node_id":1,"parent_node_id":0,"move_san":"e4","move_uci":"e2e4","side_to_move":"white","fen_before":"rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1","fen_after":"rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1"}]}"#,
        );
        assert!(offline_review.contains(r#""ok":true"#));
        assert!(offline_review.contains("structural_facts_only"));
        assert!(offline_review.contains(r#""accuracy_pct":null"#));

        let grounded_review = curriculum_service::handle_evaluate_post_game_review(
            r#"{"engine_name":"Stockfish 17","plies":[{"ply":1,"node_id":1,"parent_node_id":0,"move_san":"e4","move_uci":"e2e4","side_to_move":"white","fen_before":"rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1","fen_after":"rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1","before_score_cp":20,"after_score_cp":20,"best_move_uci":"e2e4","best_move_san":"e4","search_depth":12,"search_nodes":2048,"search_time_ms":15},{"ply":2,"node_id":2,"parent_node_id":1,"move_san":"Nf6","move_uci":"g8f6","side_to_move":"black","fen_before":"r1bqkbnr/pppp1ppp/2n5/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR b KQkq - 3 3","fen_after":"r1bqkb1r/pppp1ppp/2n2n2/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR w KQkq - 4 4","before_score_cp":10,"after_mate_in":1,"best_move_uci":"g7g6","best_move_san":"g6","search_depth":12,"search_nodes":3000,"search_time_ms":20}]}"#,
        );
        assert!(grounded_review.contains(r#""ok":true"#));
        assert!(grounded_review.contains("engine_grounded"));
        assert!(grounded_review.contains("missed_defense"));
        assert!(grounded_review.contains("blunder"));

        // Subphase 8.3 Visualization, Blindfold & Memory Labs FFI roundtrips
        let labs_raw = curriculum_service::handle_get_visualization_labs();
        assert!(labs_raw.contains(r#""ok":true"#));
        assert!(labs_raw.contains("knight_corner_center"));
        assert!(labs_raw.contains("mem_endgame_bridge"));
        assert!(labs_raw.contains("bf_smothered_sequence"));

        let hop_raw = curriculum_service::handle_check_knight_hop(
            r#"{"current_square":"a1","next_square":"b3","target_square":"e4","blocked_squares":[]}"#,
        );
        assert!(hop_raw.contains(r#""legal":true"#));
        assert!(hop_raw.contains(r#""remaining_optimal_hops":2"#));

        let mem_raw = curriculum_service::handle_grade_memory_reconstruction(
            r#"{"target_fen":"3K4/3P4/8/8/8/8/2R5/1r2k3 w - - 0 1","submitted":[{"square":"d8","color":"white","kind":"king"}]}"#,
        );
        assert!(mem_raw.contains(r#""ok":true"#));
        assert!(mem_raw.contains(r#""exact_matches":1"#));

        // Subphase 9.1 Opening Repertoire & Transposition FFI roundtrips
        let reps_raw = curriculum_service::handle_list_builtin_repertoires();
        assert!(reps_raw.contains(r#""ok":true"#));
        assert!(reps_raw.contains("rep_white_e4_spanish"));
        assert!(reps_raw.contains("rep_white_d4_transposition"));

        let custom_rep = curriculum_service::handle_build_repertoire_from_pgn(
            r#"{"id":"my_rep","name":"My Sicilian","side":"black","pgn":"1. e4 c5 2. Nf3 d6 *"}"#,
        );
        assert!(custom_rep.contains(r#""ok":true"#));
        assert!(custom_rep.contains("My Sicilian"));

        // Subphase 9.2 / 7.1.1 Master Games & Tablebase FFI roundtrips
        let all_games_raw = curriculum_service::handle_list_master_games("{}");
        assert!(all_games_raw.contains(r#""ok":true"#));
        assert!(all_games_raw.contains("wei_yi_bruzon_2015"));
        let era_concept_raw = curriculum_service::handle_list_master_games(
            r#"{"era":"soviet_school","concept":"queenside_majority","player":"Fischer"}"#,
        );
        assert!(era_concept_raw.contains(r#""ok":true"#));
        assert!(era_concept_raw.contains("spassky_fischer_1972_g6"));

        let games_raw = curriculum_service::handle_list_master_games(r#"{"query":"Morphy"}"#);
        assert!(games_raw.contains(r#""ok":true"#));
        assert!(games_raw.contains("morphy_opera_1858"));

        let tb_offline = curriculum_service::handle_inspect_tablebase_position(
            r#"{"fen":"3K4/3P4/5k2/8/8/8/1R6/3r4 w - - 0 1"}"#,
        );
        assert!(tb_offline.contains(r#""ok":true"#));
        assert!(tb_offline.contains("tablebase_unavailable"));
        assert!(tb_offline.contains(r#""eligible_7man_syzygy":true"#));

        // Subphase 9.3 Opponent Prep, Deep Calculation & Study Notebook FFI roundtrips
        let sample_raw = curriculum_service::handle_sample_opponent_prep_pgn();
        let Ok(sample_val) = serde_json::from_str::<serde_json::Value>(&sample_raw) else {
            panic!("sample pgn envelope invalid JSON: {sample_raw}");
        };
        assert_eq!(sample_val["ok"], true);
        let Some(sample_pgn) = sample_val["data"].as_str() else {
            panic!("sample pgn payload missing string data");
        };
        assert!(sample_pgn.contains("Rival, Elena"));

        let dossier_raw = curriculum_service::handle_analyze_opponent_pgn(
            &serde_json::json!({
                "target_opponent": "Rival, Elena",
                "multi_pgn": sample_pgn
            })
            .to_string(),
        );
        let Ok(dossier_val) = serde_json::from_str::<serde_json::Value>(&dossier_raw) else {
            panic!("dossier envelope invalid JSON: {dossier_raw}");
        };
        assert_eq!(dossier_val["ok"], true);
        assert_eq!(dossier_val["data"]["total_games"], 3);
        assert_eq!(dossier_val["data"]["black_games"], 3);

        let calc_raw = curriculum_service::handle_verify_deep_calculation(
            &serde_json::json!({
                "root_fen": "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1",
                "branches": [
                    { "label": "Scholar", "moves": ["e4", "e5", "Bc4", "Nc6", "Qh5", "Nf6", "Qxf7#"] },
                    { "label": "Illegal", "moves": ["e4", "e4"] }
                ]
            })
            .to_string(),
        );
        let Ok(calc_val) = serde_json::from_str::<serde_json::Value>(&calc_raw) else {
            panic!("calc envelope invalid JSON: {calc_raw}");
        };
        assert_eq!(calc_val["ok"], true);
        assert_eq!(calc_val["data"]["branches"][0]["ends_in_checkmate"], true);
        assert_eq!(calc_val["data"]["branches"][1]["valid"], false);

        let note_ok = curriculum_service::handle_validate_study_note(
            &serde_json::json!({
                "id": "",
                "title": "Scholar Trap Refutation",
                "fen": "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1",
                "tag": "Tactics",
                "body": "After 3. Qh5 play 3...g6 rather than 3...Nf6.",
                "line_pgn": "1. e4 e5 2. Bc4 Nc6 3. Qh5 g6"
            })
            .to_string(),
        );
        let Ok(note_ok_val) = serde_json::from_str::<serde_json::Value>(&note_ok) else {
            panic!("study note ok envelope invalid JSON: {note_ok}");
        };
        assert_eq!(note_ok_val["ok"], true);
        assert_eq!(note_ok_val["data"]["title"], "Scholar Trap Refutation");

        let note_bad = curriculum_service::handle_validate_study_note(
            &serde_json::json!({
                "id": "bad",
                "title": "Bad Note",
                "fen": "invalid fen",
                "tag": "Opening",
                "body": "Should fail"
            })
            .to_string(),
        );
        assert!(note_bad.contains("InvalidStudyNote"));

        // Subphase 10.1 FSRS Spaced Repetition, Mistake DNA & Adaptive Queue FFI roundtrips
        let fsrs_raw = curriculum_service::handle_schedule_fsrs_review(
            &serde_json::json!({
                "card": {
                    "card_id": "tactic:pin_01",
                    "topic_tag": "pin",
                    "stability": 0.0,
                    "difficulty": 5.0,
                    "reps": 0,
                    "lapses": 0,
                    "elapsed_days": 0.0,
                    "scheduled_days": 0,
                    "due_day": 5,
                    "last_review_day": 0
                },
                "rating": "good",
                "review_day": 5
            })
            .to_string(),
        );
        let Ok(fsrs_val) = serde_json::from_str::<serde_json::Value>(&fsrs_raw) else {
            panic!("fsrs envelope invalid JSON: {fsrs_raw}");
        };
        assert_eq!(fsrs_val["ok"], true);
        assert_eq!(fsrs_val["data"]["updated_card"]["reps"], 1);
        assert!(fsrs_val["data"]["interval_days"].as_u64().unwrap_or(0) >= 1);

        let dna_raw = curriculum_service::handle_analyze_mistake_dna(
            &serde_json::json!({
                "events": [
                    {
                        "event_id": "ev_1",
                        "phase": "middlegame",
                        "motif": "pin",
                        "correct": false,
                        "severity_win_loss_pct": 18.0,
                        "solve_time_ms": 14000,
                        "hints_used": 1,
                        "recorded_day": 5
                    },
                    {
                        "event_id": "ev_2",
                        "phase": "endgame",
                        "motif": "fork",
                        "correct": true,
                        "severity_win_loss_pct": 0.0,
                        "solve_time_ms": 3000,
                        "hints_used": 0,
                        "recorded_day": 5
                    }
                ]
            })
            .to_string(),
        );
        let Ok(dna_val) = serde_json::from_str::<serde_json::Value>(&dna_raw) else {
            panic!("dna envelope invalid JSON: {dna_raw}");
        };
        assert_eq!(dna_val["ok"], true);
        assert_eq!(dna_val["data"]["dominant_weakness_motif"], "pin");

        let queue_raw = curriculum_service::handle_rank_adaptive_queue(
            &serde_json::json!({
                "cards": [
                    fsrs_val["data"]["updated_card"].clone(),
                    {
                        "card_id": "tactic:fork_02",
                        "topic_tag": "fork",
                        "stability": 10.0,
                        "difficulty": 3.0,
                        "reps": 2,
                        "lapses": 0,
                        "elapsed_days": 1.0,
                        "scheduled_days": 10,
                        "due_day": 30,
                        "last_review_day": 5
                    }
                ],
                "profile": dna_val["data"].clone(),
                "current_day": 20,
                "max_items": 5
            })
            .to_string(),
        );
        let Ok(queue_val) = serde_json::from_str::<serde_json::Value>(&queue_raw) else {
            panic!("queue envelope invalid JSON: {queue_raw}");
        };
        assert_eq!(queue_val["ok"], true);
        assert_eq!(queue_val["data"][0]["card_id"], "tactic:pin_01");

        // Subphase 11.1 Backup/Export & Verify/Merge Sync Bundle FFI roundtrips
        let export_raw = curriculum_service::handle_export_sync_bundle(
            &serde_json::json!({
                "bundle_id": "b_ffi_1",
                "device_id": "dev_ffi",
                "exported_at_epoch_ms": 5000,
                "payload": {
                    "fsrs_cards": [fsrs_val["data"]["updated_card"].clone()],
                    "telemetry_events": [],
                    "study_notes": [],
                    "custom_repertoires": [],
                    "saved_pgns": [],
                    "settings": {
                        "theme_preset": "marble",
                        "piece_style": "classicStaunton",
                        "coordinate_mode": "insideCorners",
                        "animation_speed": "normal",
                        "visual_clarity_mode": false,
                        "sound_enabled": true,
                        "blindfold_hide_pieces": false,
                        "updated_at_epoch_ms": 5000
                    }
                }
            })
            .to_string(),
        );
        let Ok(export_val) = serde_json::from_str::<serde_json::Value>(&export_raw) else {
            panic!("export sync envelope invalid JSON: {export_raw}");
        };
        assert_eq!(export_val["ok"], true);
        let exported_bundle_json = export_val["data"].to_string();

        let merge_raw = curriculum_service::handle_verify_and_merge_sync_bundle(
            &serde_json::json!({
                "local_payload": {
                    "fsrs_cards": [],
                    "telemetry_events": [],
                    "study_notes": [],
                    "custom_repertoires": [],
                    "saved_pgns": [],
                    "settings": {
                        "theme_preset": "classic",
                        "piece_style": "classicStaunton",
                        "coordinate_mode": "insideCorners",
                        "animation_speed": "normal",
                        "visual_clarity_mode": false,
                        "sound_enabled": true,
                        "blindfold_hide_pieces": false,
                        "updated_at_epoch_ms": 100
                    }
                },
                "incoming_bundle_json": exported_bundle_json,
                "merge_bundle_id": "b_merge_1",
                "merge_device_id": "dev_local",
                "merged_at_epoch_ms": 6000
            })
            .to_string(),
        );
        let Ok(merge_val) = serde_json::from_str::<serde_json::Value>(&merge_raw) else {
            panic!("merge sync envelope invalid JSON: {merge_raw}");
        };
        assert_eq!(merge_val["ok"], true);
        assert_eq!(merge_val["data"]["total_cards"], 1);
        assert_eq!(
            merge_val["data"]["merged_bundle"]["payload"]["settings"]["theme_preset"],
            "marble"
        );

        // Subphase 8.1.1 Video Render Plan FFI roundtrip (castling + checkmate)
        let video_raw = curriculum_service::handle_build_video_render_plan(
            &serde_json::json!({
                "pgn": "[White \"Morphy\"]\n[Black \"Duke\"]\n[Result \"1-0\"]\n1. e4 e5 2. Qh5 Nc6 3. Bc4 Nf6 4. Qxf7# 1-0",
                "aspect": "portrait9x16",
                "resolution": "hd720p",
                "fps": 30,
                "ms_per_ply": 500,
                "intro_ms": 400,
                "outro_ms": 1000
            })
            .to_string(),
        );
        let Ok(video_val) = serde_json::from_str::<serde_json::Value>(&video_raw) else {
            panic!("video plan envelope invalid JSON: {video_raw}");
        };
        assert_eq!(video_val["ok"], true);
        assert_eq!(video_val["data"]["width"], 720);
        assert_eq!(video_val["data"]["height"], 1280);
        assert_eq!(video_val["data"]["total_plies"], 7);
        let Some(vframes) = video_val["data"]["frames"].as_array() else {
            panic!("video plan frames missing array");
        };
        assert_eq!(vframes.len(), 8);
        assert_eq!(vframes[7]["san"], "Qxf7#");
        assert_eq!(vframes[7]["checking_king_square"], "e8");
    }

    #[test]
    fn ffi_exports_reject_null_invalid_utf8_tampered_sync_and_http_sync_urls() {
        use std::ffi::CStr;

        // 1. Null pointer with non-zero length cleanly produces InvalidUtf8 JSON without UB
        // SAFETY: Intentional null-pointer guard test; read_utf8_slice checks ptr.is_null() before dereferencing.
        let null_ptr = unsafe { ffi_exports::studio_ffi_validate_position(core::ptr::null(), 8) };
        assert!(!null_ptr.is_null());
        // SAFETY: Pointer freshly returned from studio_ffi_validate_position and immediately freed below.
        let null_json = unsafe { CStr::from_ptr(null_ptr) }
            .to_string_lossy()
            .into_owned();
        // SAFETY: Pointer returned by studio_ffi_validate_position.
        unsafe { ffi_exports::studio_ffi_free_cstring(null_ptr) };
        let Ok(null_val) = serde_json::from_str::<serde_json::Value>(&null_json) else {
            panic!("invalid envelope JSON: {null_json}");
        };
        assert_eq!(null_val["ok"], false);
        assert_eq!(null_val["error"]["code"], "InvalidUtf8");

        // 2. Non-UTF8 byte slice rejected cleanly
        let bad_utf8: [u8; 4] = [0xFF, 0xFE, 0x80, 0x81];
        let utf8_ptr = ffi_exports::studio_ffi_create_session(bad_utf8.as_ptr(), bad_utf8.len());
        assert!(!utf8_ptr.is_null());
        // SAFETY: Pointer freshly returned from studio_ffi_create_session.
        let utf8_json = unsafe { CStr::from_ptr(utf8_ptr) }
            .to_string_lossy()
            .into_owned();
        // SAFETY: Pointer returned by studio_ffi_create_session.
        unsafe { ffi_exports::studio_ffi_free_cstring(utf8_ptr) };
        let Ok(utf8_val) = serde_json::from_str::<serde_json::Value>(&utf8_json) else {
            panic!("invalid utf8 envelope JSON: {utf8_json}");
        };
        assert_eq!(utf8_val["ok"], false);
        assert_eq!(utf8_val["error"]["code"], "InvalidUtf8");

        // 3. Freeing null pointer is a safe no-op
        // SAFETY: Documented null-safe contract of studio_ffi_free_cstring.
        unsafe { ffi_exports::studio_ffi_free_cstring(core::ptr::null_mut()) };

        // 4. Remote plain HTTP (non-loopback) sync URL rejected in study_core
        assert!(study_core::validate_sync_endpoint_url(Some("http://example.com/sync")).is_err());
        assert!(
            study_core::validate_sync_endpoint_url(Some("https://sync.example.com/v1")).is_ok()
        );

        // 5. Tampered checksum in incoming sync bundle rejected across FFI boundary
        let tampered_raw = curriculum_service::handle_verify_and_merge_sync_bundle(
            &serde_json::json!({
                "local_payload": {
                    "fsrs_cards": [],
                    "telemetry_events": [],
                    "study_notes": [],
                    "custom_repertoires": [],
                    "saved_pgns": [],
                    "settings": {
                        "theme_preset": "classic",
                        "piece_style": "classicStaunton",
                        "coordinate_mode": "insideCorners",
                        "animation_speed": "normal",
                        "visual_clarity_mode": false,
                        "sound_enabled": true,
                        "blindfold_hide_pieces": false,
                        "updated_at_epoch_ms": 0
                    }
                },
                "incoming_bundle_json": r#"{"schema_version":1,"bundle_id":"tampered","device_id":"x","exported_at_epoch_ms":1,"checksum_fnv1a64":"deadbeef","payload":{"fsrs_cards":[],"telemetry_events":[],"study_notes":[],"custom_repertoires":[],"saved_pgns":[],"settings":{"theme_preset":"classic","piece_style":"classicStaunton","coordinate_mode":"insideCorners","animation_speed":"normal","visual_clarity_mode":false,"sound_enabled":true,"blindfold_hide_pieces":false,"updated_at_epoch_ms":0}}}"#,
                "merge_bundle_id": "m_bad",
                "merge_device_id": "d_local",
                "merged_at_epoch_ms": 2
            })
            .to_string(),
        );
        let Ok(tampered_val) = serde_json::from_str::<serde_json::Value>(&tampered_raw) else {
            panic!("tampered sync envelope invalid: {tampered_raw}");
        };
        assert_eq!(tampered_val["ok"], false);

        // 6. Cross-platform engine discovery diagnostics never panic on missing dirs
        let disc_raw =
            engine_service::handle_native_engine_discover(r#"{"candidates":["Z:/missing/bin"]}"#);
        let Ok(disc_val) = serde_json::from_str::<serde_json::Value>(&disc_raw) else {
            panic!("invalid engine discover envelope: {disc_raw}");
        };
        assert_eq!(disc_val["ok"], true);
        assert!(disc_val["data"]["guidance"].is_string());
    }

    #[test]
    fn ffi_exports_c_abi_session_transaction_variation_and_analysis_roundtrip() {
        use std::ffi::CStr;

        fn consume_c_ptr(ptr: *mut core::ffi::c_char) -> serde_json::Value {
            assert!(!ptr.is_null(), "FFI returned null CString pointer");
            // SAFETY: Pointer freshly returned by a studio_ffi C-ABI function and freed immediately below.
            let raw = unsafe { CStr::from_ptr(ptr) }
                .to_string_lossy()
                .into_owned();
            // SAFETY: Matches the CString::into_raw allocation from studio_ffi.
            unsafe { ffi_exports::studio_ffi_free_cstring(ptr) };
            match serde_json::from_str::<serde_json::Value>(&raw) {
                Ok(v) => v,
                Err(e) => panic!("invalid JSON envelope from FFI: {e}: {raw}"),
            }
        }

        // Create default session
        let created = consume_c_ptr(ffi_exports::studio_ffi_create_session(core::ptr::null(), 0));
        assert_eq!(created["ok"], true);
        let sid = created["data"]["session_id"].as_u64().unwrap_or(0);
        assert!(sid > 0);

        let snap = consume_c_ptr(ffi_exports::studio_ffi_snapshot(sid));
        assert_eq!(snap["ok"], true);
        let legal = consume_c_ptr(ffi_exports::studio_ffi_legal_moves(sid));
        assert_eq!(legal["ok"], true);
        assert_eq!(legal["data"].as_array().map(|a| a.len()), Some(20));

        // Apply e2e4 -> undo -> redo -> jump to root node 0
        let mv_bytes = br#"{"expected_epoch":0,"from":"e2","to":"e4","promotion":null}"#;
        let mv = consume_c_ptr(ffi_exports::studio_ffi_apply_move(
            sid,
            mv_bytes.as_ptr(),
            mv_bytes.len(),
        ));
        assert_eq!(mv["ok"], true);
        assert_eq!(mv["data"]["san"], "e4");

        let undone = consume_c_ptr(ffi_exports::studio_ffi_undo(sid, 1));
        assert_eq!(undone["ok"], true);
        let redone = consume_c_ptr(ffi_exports::studio_ffi_redo(sid, 2, 0));
        assert_eq!(redone["ok"], true);
        let jumped = consume_c_ptr(ffi_exports::studio_ffi_jump_to_node(sid, 3, 0));
        assert_eq!(jumped["ok"], true);

        // Variation tree, comment & NAG mutations
        let tree = consume_c_ptr(ffi_exports::studio_ffi_get_variation_tree(sid));
        assert_eq!(tree["ok"], true);
        let comment_bytes = br#""Central opening""#;
        // SAFETY: Valid non-null JSON payload.
        let commented = consume_c_ptr(unsafe {
            ffi_exports::studio_ffi_set_node_comment(
                sid,
                4,
                1,
                comment_bytes.as_ptr(),
                comment_bytes.len(),
            )
        });
        assert_eq!(commented["ok"], true);
        let nag_bytes = br#"[1]"#;
        // SAFETY: Valid non-null JSON payload.
        let nagged = consume_c_ptr(unsafe {
            ffi_exports::studio_ffi_set_node_nags(sid, 5, 1, nag_bytes.as_ptr(), nag_bytes.len())
        });
        assert_eq!(nagged["ok"], true);

        // Isolated preview + PGN parse + null-move + position validation + analysis
        let preview_bytes = br#"[{"from":"d2","to":"d4","promotion":null}]"#;
        let preview = consume_c_ptr(ffi_exports::studio_ffi_preview_from_session(
            sid,
            preview_bytes.as_ptr(),
            preview_bytes.len(),
        ));
        assert_eq!(preview["ok"], true);

        let fen = b"rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1";
        // SAFETY: Valid UTF-8 FEN slice.
        let validated = consume_c_ptr(unsafe {
            ffi_exports::studio_ffi_validate_position(fen.as_ptr(), fen.len())
        });
        assert_eq!(validated["ok"], true);
        // SAFETY: Valid UTF-8 FEN slice.
        let null_mv = consume_c_ptr(unsafe {
            ffi_exports::studio_ffi_null_move_fen(fen.as_ptr(), fen.len())
        });
        assert_eq!(null_mv["ok"], true);
        // SAFETY: Valid UTF-8 FEN slice.
        let analyzed = consume_c_ptr(unsafe {
            ffi_exports::studio_ffi_analyze_position(fen.as_ptr(), fen.len())
        });
        assert_eq!(analyzed["ok"], true);

        let pgn = b"1. e4 c5 2. Nf3 d6 *";
        let parsed = consume_c_ptr(ffi_exports::studio_ffi_parse_pgn(pgn.as_ptr(), pgn.len()));
        assert_eq!(parsed["ok"], true);
        let parsed_sid = parsed["data"]["session_id"].as_u64().unwrap_or(0);
        let _ = consume_c_ptr(ffi_exports::studio_ffi_destroy_session(parsed_sid));

        // Clean destroy
        let destroyed = consume_c_ptr(ffi_exports::studio_ffi_destroy_session(sid));
        assert_eq!(destroyed["ok"], true);
    }

    #[test]
    fn ffi_exports_stage6_to_10_c_abi_roundtrips_and_adversarial_fuzz() {
        use std::ffi::CStr;

        fn consume_c_ptr(ptr: *mut core::ffi::c_char) -> serde_json::Value {
            assert!(!ptr.is_null(), "FFI returned null CString pointer");
            // SAFETY: Pointer freshly returned by a studio_ffi C-ABI function and freed immediately below.
            let raw = unsafe { CStr::from_ptr(ptr) }
                .to_string_lossy()
                .into_owned();
            // SAFETY: Matches the CString::into_raw allocation from studio_ffi.
            unsafe { ffi_exports::studio_ffi_free_cstring(ptr) };
            match serde_json::from_str::<serde_json::Value>(&raw) {
                Ok(v) => v,
                Err(e) => panic!("invalid JSON envelope from FFI: {e}: {raw}"),
            }
        }

        // 1. Excessive length guard & null-pointer safety on Stage 6-10 C-ABI entrypoints
        let sample_ok = b"{}";
        // SAFETY: Intentional length overflow check; read_utf8_slice rejects len > isize::MAX before slicing.
        let len_err = consume_c_ptr(unsafe {
            ffi_exports::studio_ffi_build_video_render_plan(sample_ok.as_ptr(), usize::MAX)
        });
        assert_eq!(len_err["ok"], false);
        assert_eq!(len_err["error"]["code"], "InvalidUtf8");

        // SAFETY: Intentional null-pointer guard test with non-zero length.
        let null_sync = consume_c_ptr(unsafe {
            ffi_exports::studio_ffi_verify_and_merge_sync_bundle(core::ptr::null(), 16)
        });
        assert_eq!(null_sync["ok"], false);
        assert_eq!(null_sync["error"]["code"], "InvalidUtf8");

        // 2. Stage 7-10 C-ABI happy-path & validation roundtrips
        let mg_query = br#"{"query":"Morphy","theme":null,"era":"romantic"}"#;
        // SAFETY: Valid UTF-8 JSON bytes.
        let mg_res = consume_c_ptr(unsafe {
            ffi_exports::studio_ffi_list_master_games(mg_query.as_ptr(), mg_query.len())
        });
        assert_eq!(mg_res["ok"], true);
        assert!(!mg_res["data"].as_array().is_none_or(Vec::is_empty));

        let prep_sample = consume_c_ptr(ffi_exports::studio_ffi_sample_opponent_prep_pgn());
        assert_eq!(prep_sample["ok"], true);
        let sample_pgn = prep_sample["data"].as_str().unwrap_or("");
        assert!(!sample_pgn.is_empty());

        let prep_req = serde_json::json!({
            "multi_pgn": sample_pgn,
            "target_opponent": "Rival, Elena"
        })
        .to_string();
        // SAFETY: Valid UTF-8 JSON bytes.
        let prep_res = consume_c_ptr(unsafe {
            ffi_exports::studio_ffi_analyze_opponent_pgn(prep_req.as_ptr(), prep_req.len())
        });
        assert_eq!(prep_res["ok"], true);

        let bad_fps_video_req =
            br#"{"pgn":"1. e4 e5 2. Qh5 Nc6 3. Bc4 Nf6 4. Qxf7# 1-0","fps":120}"#;
        // SAFETY: Valid UTF-8 JSON bytes.
        let bad_fps_res = consume_c_ptr(unsafe {
            ffi_exports::studio_ffi_build_video_render_plan(
                bad_fps_video_req.as_ptr(),
                bad_fps_video_req.len(),
            )
        });
        assert_eq!(bad_fps_res["ok"], false);

        let video_req = br#"{"pgn":"1. e4 e5 2. Qh5 Nc6 3. Bc4 Nf6 4. Qxf7# 1-0","aspect":"square1x1","resolution":"hd720p","fps":30,"ms_per_ply":50,"intro_ms":0,"outro_ms":20000}"#;
        // SAFETY: Valid UTF-8 JSON bytes.
        let video_res = consume_c_ptr(unsafe {
            ffi_exports::studio_ffi_build_video_render_plan(video_req.as_ptr(), video_req.len())
        });
        assert_eq!(video_res["ok"], true);
        assert_eq!(video_res["data"]["total_plies"], 7);
        assert_eq!(video_res["data"]["fps"], 30);
        // ms_per_ply (50 -> 200) and outro_ms (20000 -> 15000) clamped safely
        assert_eq!(video_res["data"]["frames"][1]["duration_ms"], 200);
        assert_eq!(video_res["data"]["frames"][7]["duration_ms"], 15200);

        let export_req = br#"{
            "bundle_id":"audit_b1",
            "device_id":"audit_dev",
            "exported_at_epoch_ms":1000,
            "payload":{
                "fsrs_cards":[],
                "telemetry_events":[],
                "study_notes":[],
                "custom_repertoires":[],
                "saved_pgns":[],
                "settings":{
                    "theme_preset":"classic",
                    "piece_style":"classicStaunton",
                    "coordinate_mode":"insideCorners",
                    "animation_speed":"normal",
                    "visual_clarity_mode":false,
                    "sound_enabled":true,
                    "blindfold_hide_pieces":false,
                    "onboarding_completed":true,
                    "onboarding_skill_level":"INVALID_TIER",
                    "video_defaults_json":"{\"fps\":30}",
                    "updated_at_epoch_ms":1000
                }
            }
        }"#;
        // SAFETY: Valid UTF-8 JSON bytes.
        let exported = consume_c_ptr(unsafe {
            ffi_exports::studio_ffi_export_sync_bundle(export_req.as_ptr(), export_req.len())
        });
        assert_eq!(exported["ok"], true);
        assert_eq!(
            exported["data"]["payload"]["settings"]["onboarding_completed"],
            true
        );
        assert_eq!(
            exported["data"]["payload"]["settings"]["onboarding_skill_level"],
            "intermediate"
        );

        let merge_req = serde_json::json!({
            "local_payload": export_req_empty_payload(),
            "incoming_bundle_json": exported["data"].to_string(),
            "merge_bundle_id": "audit_merge",
            "merge_device_id": "audit_dev_2",
            "merged_at_epoch_ms": 2000
        })
        .to_string();
        // SAFETY: Valid UTF-8 JSON bytes.
        let merged = consume_c_ptr(unsafe {
            ffi_exports::studio_ffi_verify_and_merge_sync_bundle(
                merge_req.as_ptr(),
                merge_req.len(),
            )
        });
        assert_eq!(merged["ok"], true);
        assert_eq!(
            merged["data"]["merged_bundle"]["payload"]["settings"]["video_defaults_json"],
            "{\"fps\":30}"
        );

        // 3. Deterministic adversarial fuzzing across PGN, Video, Prep, Sync, and FEN C-ABI entrypoints
        let mut rng: u64 = 0xA5A5_1337_C0DE_9911;
        let mut next_u64 = || -> u64 {
            rng ^= rng << 13;
            rng ^= rng >> 7;
            rng ^= rng << 17;
            rng
        };
        let fuzz_seeds = [
            "1. e4 e5 } * ",
            "{\"pgn\":\"1. e4 e99\",\"fps\":0}",
            "{\"pgn_bundle\":\"[Event \\\"x\\\"]\\n1. Nf3 d5\"}",
            "{\"incoming_bundle_json\":\"{tampered}\"}",
            "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1",
        ];
        for i in 0..300usize {
            let mut bytes = fuzz_seeds[i % fuzz_seeds.len()].as_bytes().to_vec();
            let edits = (next_u64() % 4) + 1;
            for _ in 0..edits {
                if bytes.is_empty() {
                    break;
                }
                let p = (next_u64() as usize) % bytes.len();
                bytes[p] = match next_u64() % 4 {
                    0 => b"}\"{}[]\\\0\n$99"[next_u64() as usize % 11],
                    1 => (next_u64() & 0xFF) as u8,
                    _ => bytes[bytes.len() - 1 - p],
                };
            }
            // None of these untrusted buffers may ever panic or return a null CString pointer.
            let p1 = ffi_exports::studio_ffi_parse_pgn(bytes.as_ptr(), bytes.len());
            let _ = consume_c_ptr(p1);
            // SAFETY: Valid slice `[bytes.as_ptr()..bytes.len()]` inside test vector.
            let p2 = unsafe {
                ffi_exports::studio_ffi_build_video_render_plan(bytes.as_ptr(), bytes.len())
            };
            let _ = consume_c_ptr(p2);
            // SAFETY: Valid slice `[bytes.as_ptr()..bytes.len()]` inside test vector.
            let p3 = unsafe {
                ffi_exports::studio_ffi_analyze_opponent_pgn(bytes.as_ptr(), bytes.len())
            };
            let _ = consume_c_ptr(p3);
            // SAFETY: Valid slice `[bytes.as_ptr()..bytes.len()]` inside test vector.
            let p4 =
                unsafe { ffi_exports::studio_ffi_validate_position(bytes.as_ptr(), bytes.len()) };
            let _ = consume_c_ptr(p4);
            // SAFETY: Valid slice `[bytes.as_ptr()..bytes.len()]` inside test vector.
            let p5 = unsafe {
                ffi_exports::studio_ffi_select_sparring_move(bytes.as_ptr(), bytes.len())
            };
            let _ = consume_c_ptr(p5);
        }

        // 4. Built-in computer sparring C-ABI check (Stage 12.1.1)
        let spar_req = br#"{"fen":"rnbqkbnr/pppppppp/8/8/3P4/8/PPP1PPPP/RNBQKBNR b KQkq - 0 1","difficulty":"intermediate","style":"balanced","seed":7}"#;
        // SAFETY: Valid UTF-8 JSON bytes.
        let spar_res = consume_c_ptr(unsafe {
            ffi_exports::studio_ffi_select_sparring_move(spar_req.as_ptr(), spar_req.len())
        });
        assert_eq!(spar_res["ok"], true);
        assert_eq!(spar_res["data"]["source_tag"], "builtin_offline_sparring");
        assert!(spar_res["data"]["nodes_evaluated"].as_u64().unwrap_or(0) > 0);
    }

    fn export_req_empty_payload() -> serde_json::Value {
        serde_json::json!({
            "fsrs_cards": [],
            "telemetry_events": [],
            "study_notes": [],
            "custom_repertoires": [],
            "saved_pgns": [],
            "settings": {
                "theme_preset": "classic",
                "piece_style": "classicStaunton",
                "coordinate_mode": "insideCorners",
                "animation_speed": "normal",
                "visual_clarity_mode": false,
                "sound_enabled": true,
                "blindfold_hide_pieces": false,
                "updated_at_epoch_ms": 0
            }
        })
    }
}
