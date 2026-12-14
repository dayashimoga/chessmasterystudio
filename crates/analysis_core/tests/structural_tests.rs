//! Structural, tactical, X-Ray, SEE exchange, pawn structure, king safety, and
//! mobility tests for `analysis_core`.

use analysis_core::{
    analyze_fen, build_grounded_fact_sheet, build_llm_coach_prompt, diagnose_candidate_move,
    evaluate_gm_thinking_workflow, evaluate_square_exchange, explain_position_with_adapter,
    CandidateMoveEvalInput, CoachAdapter, CoachExplanationResponse, CoachProviderKind,
    GmCandidateMoveInput, GmWorkflowInput, GroundedCoachFactSheet, GroundedPvSummary,
    MoveQualityTag, OfflineGroundedCoach,
};
use chess_core::{parse_fen, Square};

#[test]
fn detects_hanging_piece_pins_forks_skewers_discovered_and_batteries() {
    // 1. Absolute pin (Bb5 pins Nc6 to Ke8), hanging pawn/piece, discovered check & battery
    let pin_and_hanging = "r3k2r/ppp2ppp/2n5/1B2p3/4P3/5N2/PPPP1PPP/R1BQK2R b KQkq - 0 1";
    let report = match analyze_fen(pin_and_hanging) {
        Ok(r) => r,
        Err(e) => panic!("analyze_fen failed: {e:?}"),
    };

    assert!(report.pins.iter().any(|p| {
        p.pinner_square == "b5"
            && p.pinned_square == "c6"
            && p.pinned_to_square == "e8"
            && p.is_absolute
    }));
    // Black's e5 pawn is attacked by Nf3 and undefended (c6 knight is there, wait Nf3 attacks e5 while Nc6 defends e5 -> check exchanges!)
    assert!(report.exchanges.iter().any(|ex| ex.target_square == "e5"));

    // 2. Knight fork on c7 (attacks Ke8 + Ra8)
    let fork_fen = "r3k3/2N5/8/8/8/8/8/4K3 b - - 0 1";
    let fork_report = match analyze_fen(fork_fen) {
        Ok(r) => r,
        Err(e) => panic!("fork_fen failed: {e:?}"),
    };
    assert!(fork_report.forks.iter().any(|f| {
        f.attacker_square == "c7"
            && f.target_squares.contains(&"e8".to_owned())
            && f.target_squares.contains(&"a8".to_owned())
    }));

    // 3. Skewer: White Re1 skewers Black Ke5 (to move) -> Re8 behind it
    let skewer_fen = "4r3/8/8/4k3/8/8/8/4R1K1 b - - 0 1";
    let skewer_report = match analyze_fen(skewer_fen) {
        Ok(r) => r,
        Err(e) => panic!("skewer_fen failed: {e:?}"),
    };
    assert!(skewer_report.skewers.iter().any(|s| {
        s.attacker_square == "e1" && s.front_square == "e5" && s.behind_square == "e8"
    }));

    // 4. Discovered check & battery: White Qd1 behind Re1 (battery on e-file) + White Ne4 blocking Re1->Ke8
    let disc_fen = "4k3/8/8/8/4N3/8/8/3QR1K1 w - - 0 1";
    let disc_report = match analyze_fen(disc_fen) {
        Ok(r) => r,
        Err(e) => panic!("disc_fen failed: {e:?}"),
    };
    assert!(disc_report
        .batteries
        .iter()
        .any(|b| { b.first_square == "d1" && b.second_square == "e1" && b.ray_kind == "rank" }));
    assert!(disc_report.discovered_attacks.iter().any(|d| {
        d.blocker_square == "e4"
            && d.battery_square == "e1"
            && d.target_square == "e8"
            && d.is_discovered_check
    }));
}

#[test]
fn computes_exact_see_exchange_with_xray_revelation() {
    // White Queen d1 + White Rook d2 (Wait: Qd1/Rd2 battery on d-file attacking Black Qd5 defended ONLY by Nf6? No, Knight g4? Wait: d5 pawn defended by e6 pawn & c6 knight vs Rd2 + Qd1):
    // Clean SEE test: Black Knight d5 (300) defended by Black Rook d8 (500), attacked by White Rook d2 (500) + White Queen d1 (900) on d-file!
    // Sequence: Rd2xd5 (+300), Rd8xd5 (-500), Qd1xd5 (+500) => net gain +300 cp for White!
    let fen = "3rk3/8/8/3n4/8/8/3R4/3QK3 w - - 0 1";
    let board = match parse_fen(fen) {
        Ok(b) => b,
        Err(e) => panic!("parse_fen failed: {e:?}"),
    };
    let d5 = match Square::from_algebraic("d5") {
        Ok(s) => s,
        Err(e) => panic!("square failed: {e:?}"),
    };
    let ex = match evaluate_square_exchange(&board, d5) {
        Some(e) => e,
        None => panic!("expected exchange breakdown on d5"),
    };
    assert_eq!(ex.target_value_cp, 300);
    assert_eq!(ex.net_capture_gain_cp, 300);
}

#[test]
fn detects_pawn_structure_outposts_weak_squares_king_safety_and_mobility() {
    // White: isolated a2 pawn, doubled c2+c3 pawns, passed h5 pawn, 3 islands ({a}, {c}, {f,h}),
    // weak d3 square (after c2/e-pawn gone, e2/c2... wait a2/c2/c3 -> b3 is weak!).
    let fen = "6k1/5ppp/8/7P/8/2P5/P1P2PP1/6K1 w - - 0 1";
    let report = match analyze_fen(fen) {
        Ok(r) => r,
        Err(e) => panic!("analyze_fen failed: {e:?}"),
    };

    assert_eq!(
        report.white_pawn_structure.isolated_pawns,
        vec!["a2", "c2", "c3"]
    );
    assert_eq!(report.white_pawn_structure.doubled_pawns, vec!["c2", "c3"]);
    // a2, c2, c3 have zero enemy pawns ahead on a..d files; h5 is blocked by g7/h7.
    assert_eq!(
        report.white_pawn_structure.passed_pawns,
        vec!["a2", "c2", "c3"]
    );
    assert!(!report
        .white_pawn_structure
        .passed_pawns
        .contains(&"h5".to_owned()));
    assert_eq!(report.white_pawn_structure.pawn_islands, 3);
    assert_eq!(report.white_king_safety.pawn_shield_count, 2); // f2, g2
    assert!(report.white_total_mobility > 0);
    assert!(report.black_total_mobility > 0);
    assert_eq!(report.material_balance_cp, 300); // White 6 pawns vs Black 3 pawns = +300 cp
    assert_eq!(report.squares.len(), 64);
}

#[test]
fn detects_outposts_backward_pawns_and_rejects_invalid_fen() {
    // Black has no d/f pawns ahead of e5 (only a7, g7, h7) -> e5 defended by d4 is an outpost!
    // White backward c2 pawn has no adjacent behind pawn (d4 is ahead) and stop c3 is hit by b4.
    let fen = "6k1/p5pp/8/3p4/1p1P4/4P3/2P2PPP/6K1 w - - 0 1";
    let report = match analyze_fen(fen) {
        Ok(r) => r,
        Err(e) => panic!("analyze_fen failed: {e:?}"),
    };
    assert!(report
        .white_pawn_structure
        .backward_pawns
        .contains(&"c2".to_owned()));
    // e5 square is defended by d4 pawn and Black has no d/f pawns ahead of e5 -> outpost!
    assert!(report
        .white_pawn_structure
        .outposts
        .contains(&"e5".to_owned()));

    assert!(analyze_fen("invalid fen").is_err());
}

#[test]
fn offline_coach_explains_structural_facts_honestly_and_grounds_engine_pvs() {
    let coach = OfflineGroundedCoach;
    let fork_fen = "r3k3/2N5/8/8/8/8/8/4K3 b - - 0 1";

    // Without UCI PV lines, provenance must remain strictly structural_facts_only.
    let offline = match explain_position_with_adapter(&coach, fork_fen, None, &[], Some("threats"))
    {
        Ok(res) => res,
        Err(e) => panic!("offline explain failed: {e}"),
    };
    assert_eq!(offline.provider_id, "offline_engine_grounded");
    assert_eq!(
        offline.provider_kind,
        CoachProviderKind::OfflineEngineGrounded
    );
    assert_eq!(offline.provenance_tag, "structural_facts_only");
    assert!(!offline.fact_sheet.engine_grounded);
    assert!(offline
        .tactical_alerts
        .iter()
        .any(|a| a.to_lowercase().contains("fork") && a.contains("c7")));
    assert!(offline.highlighted_squares.contains(&"c7".to_owned()));
    assert!(offline
        .engine_notes
        .iter()
        .any(|n| n.to_lowercase().contains("unavailable")));

    // With genuine UCI PV lines, provenance becomes engine_grounded and preserves depth/nodes/moves.
    let pv = [GroundedPvSummary {
        multipv: 1,
        depth: 18,
        nodes: 420_000,
        time_ms: 150,
        score_cp: Some(610),
        mate_in: None,
        pv_moves: vec!["Ke8-d7".to_owned(), "Nc7xa8".to_owned()],
    }];
    let grounded = match explain_position_with_adapter(
        &coach,
        fork_fen,
        Some("Stockfish 17"),
        &pv,
        Some("plan"),
    ) {
        Ok(res) => res,
        Err(e) => panic!("grounded explain failed: {e}"),
    };
    assert_eq!(grounded.provenance_tag, "engine_grounded");
    assert!(grounded.fact_sheet.engine_grounded);
    assert!(grounded.engine_notes.iter().any(|n| n.contains("depth 18")
        && n.contains("420000 nodes")
        && n.contains("Ke8-d7 Nc7xa8")));

    assert!(explain_position_with_adapter(&coach, "not-a-fen", None, &[], None).is_err());
}

#[test]
fn custom_coach_adapter_is_pluggable_over_grounded_fact_sheet() {
    struct TestEchoAdapter;

    impl CoachAdapter for TestEchoAdapter {
        fn provider_id(&self) -> &'static str {
            "custom_test_coach"
        }

        fn provider_kind(&self) -> CoachProviderKind {
            CoachProviderKind::CustomExternalAdapter
        }

        fn explain(
            &self,
            fact_sheet: &GroundedCoachFactSheet,
            focus_question: Option<&str>,
        ) -> Result<CoachExplanationResponse, String> {
            Ok(CoachExplanationResponse {
                provider_id: self.provider_id().to_owned(),
                provider_kind: self.provider_kind(),
                provenance_tag: fact_sheet.provenance_tag.clone(),
                summary: format!(
                    "Custom focus={}; alerts={}",
                    focus_question.unwrap_or("none"),
                    fact_sheet.tactical_alerts.len()
                ),
                key_takeaways: vec!["Delegated cleanly via CoachAdapter".to_owned()],
                tactical_alerts: fact_sheet.tactical_alerts.clone(),
                positional_factors: fact_sheet.positional_factors.clone(),
                engine_notes: fact_sheet.engine_pv_notes.clone(),
                highlighted_squares: fact_sheet.highlighted_squares.clone(),
                persona: analysis_core::CoachPersona::Beginner,
                visual_arrows: Vec::new(),
                fact_sheet: fact_sheet.clone(),
            })
        }
    }

    let outpost_fen = "6k1/p5pp/8/3p4/1p1P4/4P3/2P2PPP/6K1 w - - 0 1";
    let res = match explain_position_with_adapter(
        &TestEchoAdapter,
        outpost_fen,
        None,
        &[],
        Some("outposts"),
    ) {
        Ok(r) => r,
        Err(e) => panic!("custom adapter failed: {e}"),
    };
    assert_eq!(res.provider_id, "custom_test_coach");
    assert_eq!(res.provider_kind, CoachProviderKind::CustomExternalAdapter);
    assert_eq!(res.provenance_tag, "structural_facts_only");
    assert!(res.summary.contains("Custom focus=outposts"));
    assert!(res.positional_factors.iter().any(|p| p.contains("e5")));
}

#[test]
fn candidate_move_diagnosis_and_llm_prompt_preserve_grounding_and_honesty() {
    // 1. Offline mode: Ne5 allows Black to capture on e5 with pawn d6xe5 -> hanging knight alert, structural_only
    let trap_fen = "4k3/8/3p4/8/8/5N2/8/4K3 w - - 0 1";
    let offline_diag = match diagnose_candidate_move(
        trap_fen,
        &CandidateMoveEvalInput {
            from: "f3".to_owned(),
            to: "e5".to_owned(),
            ..CandidateMoveEvalInput::default()
        },
    ) {
        Ok(d) => d,
        Err(e) => panic!("offline diagnose_candidate_move failed: {e}"),
    };
    assert_eq!(offline_diag.move_san, "Ne5");
    assert_eq!(offline_diag.provenance_tag, "structural_facts_only");
    assert_eq!(offline_diag.classification, MoveQualityTag::StructuralOnly);
    assert!(offline_diag.win_pct_loss.is_none());
    assert!(offline_diag
        .exposed_hanging_reasons
        .iter()
        .any(|r| r.contains("e5")));

    // 2. Engine-grounded mode: genuine UCI win% drop (>20%) classifies as Blunder with best alternative
    let blunder_diag = match diagnose_candidate_move(
        trap_fen,
        &CandidateMoveEvalInput {
            from: "f3".to_owned(),
            to: "e5".to_owned(),
            before_score_cp: Some(320),
            after_score_cp: Some(-180),
            engine_name: Some("Stockfish 17".to_owned()),
            best_alternative_san: Some("Nd4".to_owned()),
            best_alternative_pv: vec!["Nd4".to_owned(), "Kd7".to_owned()],
            ..CandidateMoveEvalInput::default()
        },
    ) {
        Ok(d) => d,
        Err(e) => panic!("grounded diagnose_candidate_move failed: {e}"),
    };
    assert_eq!(blunder_diag.provenance_tag, "engine_grounded");
    assert_eq!(blunder_diag.classification, MoveQualityTag::Blunder);
    assert!(blunder_diag.win_pct_loss.unwrap_or(0.0) > 20.0);
    assert!(blunder_diag
        .mistake_reasons
        .iter()
        .any(|m| m.contains("Best engine alternative was Nd4")));

    // Illegal candidate move must fail cleanly via chess_core
    assert!(diagnose_candidate_move(
        trap_fen,
        &CandidateMoveEvalInput {
            from: "f3".to_owned(),
            to: "f7".to_owned(),
            ..CandidateMoveEvalInput::default()
        },
    )
    .is_err());

    // 3. LLM prompt builder packages verified facts without mutating provenance
    let sheet = match build_grounded_fact_sheet(trap_fen, None, &[]) {
        Ok(s) => s,
        Err(e) => panic!("build_grounded_fact_sheet failed: {e:?}"),
    };
    let prompt = build_llm_coach_prompt(&sheet, Some("mistake"), Some(&blunder_diag));
    assert!(prompt.system_prompt.contains("NEVER invent legal moves"));
    assert!(prompt.user_prompt_json.contains("structural_facts_only"));
    assert!(prompt.user_prompt_json.contains("\"move_san\":\"Ne5\""));
}

#[test]
fn think_like_gm_workflow_compares_candidates_scans_opponent_resources_and_gates_blunders() {
    let scholars_fen = "r1bqkbnr/pppp1ppp/2n5/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR b KQkq - 3 3";

    // Compare bad candidate Nf6 (allows Qxf7#) vs sound defense g6
    let flagged_report = match evaluate_gm_thinking_workflow(&GmWorkflowInput {
        fen: scholars_fen.to_owned(),
        candidates: vec![
            GmCandidateMoveInput {
                from: "g8".to_owned(),
                to: "f6".to_owned(),
                promotion: None,
                after_score_cp: None,
                after_mate_in: None,
            },
            GmCandidateMoveInput {
                from: "g7".to_owned(),
                to: "g6".to_owned(),
                promotion: None,
                after_score_cp: None,
                after_mate_in: None,
            },
        ],
        chosen_uci: Some("g8f6".to_owned()),
        ..GmWorkflowInput::default()
    }) {
        Ok(r) => r,
        Err(e) => panic!("GM workflow flagged report failed: {e}"),
    };
    assert_eq!(flagged_report.provenance_tag, "structural_facts_only");
    assert_eq!(flagged_report.chosen_move_uci, "g8f6");
    assert!(!flagged_report.blunder_check_passed);
    assert!(flagged_report
        .blunder_warnings
        .iter()
        .any(|w| w.contains("Qxf7#") && w.contains("checkmate")));
    assert!(flagged_report.candidate_outcomes[0]
        .opponent_resources
        .iter()
        .any(|r| r.is_checkmate && r.reply_san == "Qxf7#"));

    // Selecting g7g6 must pass blunder check cleanly
    let safe_report = match evaluate_gm_thinking_workflow(&GmWorkflowInput {
        fen: scholars_fen.to_owned(),
        candidates: vec![
            GmCandidateMoveInput {
                from: "g8".to_owned(),
                to: "f6".to_owned(),
                promotion: None,
                after_score_cp: None,
                after_mate_in: None,
            },
            GmCandidateMoveInput {
                from: "g7".to_owned(),
                to: "g6".to_owned(),
                promotion: None,
                after_score_cp: None,
                after_mate_in: None,
            },
        ],
        chosen_uci: Some("g7g6".to_owned()),
        ..GmWorkflowInput::default()
    }) {
        Ok(r) => r,
        Err(e) => panic!("GM workflow safe report failed: {e}"),
    };
    assert!(safe_report.blunder_check_passed);
    assert!(!safe_report
        .blunder_warnings
        .iter()
        .any(|w| w.contains("checkmate")));

    // Reject empty candidate list & unknown chosen_uci cleanly
    assert!(evaluate_gm_thinking_workflow(&GmWorkflowInput {
        fen: scholars_fen.to_owned(),
        candidates: vec![],
        ..GmWorkflowInput::default()
    })
    .is_err());
}
