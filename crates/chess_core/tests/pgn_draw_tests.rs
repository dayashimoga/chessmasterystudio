//! Tests for FIDE insufficient material, SAN parsing, PGN round-trip, and DoS/fuzz bounds.

use chess_core::{
    has_insufficient_material, parse_fen, parse_pgn, parse_san, to_fen, DrawReason, GameSession,
    GameStatus, MoveIntent, NodeId, PgnGame, PgnResult, PieceKind, Square, StudioError,
    MAX_BRANCH_PLIES, MAX_PGN_BYTES, MAX_RAV_DEPTH,
};

fn sq(name: &str) -> Square {
    match Square::from_algebraic(name) {
        Ok(s) => s,
        Err(e) => panic!("invalid square {name}: {e:?}"),
    }
}

#[test]
fn fide_insufficient_material_exact_combinations() {
    // Insufficient: K vs K, K+N vs K, K+B vs K, K+B vs K+B (same square color), K+B+B (same color) vs K
    let insufficient = [
        "4k3/8/8/8/8/8/8/4K3 w - - 0 1",
        "4k3/8/8/8/8/8/4N3/4K3 w - - 0 1",
        "4k3/8/8/8/8/4b3/8/4K3 w - - 0 1",
        "4k3/8/8/8/8/2b5/8/2B1K3 w - - 0 1", // c1 (dark) + c3 (dark)
        "4k3/8/8/8/8/2B5/8/2B1K3 w - - 0 1", // two light/dark same-color bishops
    ];
    for fen in insufficient {
        let sess = match GameSession::from_fen(fen) {
            Ok(s) => s,
            Err(e) => panic!("{fen}: {e:?}"),
        };
        assert!(
            has_insufficient_material(sess.board()),
            "expected insufficient: {fen}"
        );
        let snap = match sess.snapshot() {
            Ok(sn) => sn,
            Err(e) => panic!("{e:?}"),
        };
        assert_eq!(
            snap.game_status,
            GameStatus::Draw(DrawReason::InsufficientMaterial)
        );
    }

    // Sufficient (FIDE mate legally constructible): K+B vs K+B opposite colors, K+B vs K+N, K+N vs K+N, K+2N vs K, K+P vs K, K+R vs K
    let sufficient = [
        "4k3/8/8/8/8/3b4/8/2B1K3 w - - 0 1", // c1 (dark) vs d3 (light)
        "4k3/8/8/8/8/3n4/8/2B1K3 w - - 0 1",
        "4k3/8/8/8/8/3n4/8/2N1K3 w - - 0 1",
        "4k3/8/8/8/8/8/2NN4/4K3 w - - 0 1",
        "4k3/8/8/8/8/8/4P3/4K3 w - - 0 1",
        "4k3/8/8/8/8/8/3R4/4K3 w - - 0 1",
    ];
    for fen in sufficient {
        let board = match parse_fen(fen) {
            Ok(b) => b,
            Err(e) => panic!("{fen}: {e:?}"),
        };
        assert!(
            !has_insufficient_material(&board),
            "expected sufficient: {fen}"
        );
    }

    // Capture into K vs K immediately triggers InsufficientMaterial Draw
    let mut cap_into_kk = match GameSession::from_fen("4k3/8/8/8/8/8/4r3/4K3 w - - 0 1") {
        Ok(s) => s,
        Err(e) => panic!("{e:?}"),
    };
    let t = match cap_into_kk.apply_move(MoveIntent {
        expected_epoch: 0,
        from: sq("e1"),
        to: sq("e2"),
        promotion: None,
    }) {
        Ok(tr) => tr,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(
        t.snapshot.game_status,
        GameStatus::Draw(DrawReason::InsufficientMaterial)
    );
}

#[test]
fn san_parser_handles_disambiguation_castling_promotions_and_rejects_ambiguous_or_illegal() {
    // Minimal disambiguation: Rad1, R1a3, Qa1e5
    let b_file = match parse_fen("4k3/8/8/8/8/8/4K3/R6R w - - 0 1") {
        Ok(b) => b,
        Err(e) => panic!("{e:?}"),
    };
    assert!(matches!(
        parse_san(&b_file, "Rd1"),
        Err(StudioError::AmbiguousSan(_))
    ));
    let rad1 = match parse_san(&b_file, "Rad1") {
        Ok(m) => m,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(rad1.from, sq("a1"));
    assert_eq!(rad1.to, sq("d1"));

    let b_rank = match parse_fen("4k3/8/8/R7/8/8/8/R3K3 w - - 0 1") {
        Ok(b) => b,
        Err(e) => panic!("{e:?}"),
    };
    assert!(matches!(
        parse_san(&b_rank, "Ra3"),
        Err(StudioError::AmbiguousSan(_))
    ));
    let r1a3 = match parse_san(&b_rank, "R1a3") {
        Ok(m) => m,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(r1a3.from, sq("a1"));

    let b_both = match parse_fen("6k1/8/8/Q7/8/8/8/Q3Q2K w - - 0 1") {
        Ok(b) => b,
        Err(e) => panic!("{e:?}"),
    };
    assert!(matches!(
        parse_san(&b_both, "Qae5"),
        Err(StudioError::AmbiguousSan(_))
    ));
    assert!(matches!(
        parse_san(&b_both, "Q1e5"),
        Err(StudioError::AmbiguousSan(_))
    ));
    let qa1e5 = match parse_san(&b_both, "Qa1e5") {
        Ok(m) => m,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(qa1e5.from, sq("a1"));
    assert_eq!(qa1e5.to, sq("e5"));

    // Castling (O-O, 0-0-0) & promotion (=Q and compact Q)
    let b_castle = match parse_fen("4k3/8/8/8/8/8/8/R3K2R w KQ - 0 1") {
        Ok(b) => b,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(
        parse_san(&b_castle, "O-O").ok().map(|m| m.to),
        Some(sq("g1"))
    );
    assert_eq!(
        parse_san(&b_castle, "0-0-0").ok().map(|m| m.to),
        Some(sq("c1"))
    );

    let b_promo = match parse_fen("1n2k3/P7/8/8/8/8/8/4K3 w - - 0 1") {
        Ok(b) => b,
        Err(e) => panic!("{e:?}"),
    };
    let p_eq = match parse_san(&b_promo, "axb8=N+") {
        Ok(m) => m,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(p_eq.promotion, Some(PieceKind::Knight));
    let p_compact = match parse_san(&b_promo, "a8Q") {
        Ok(m) => m,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(p_compact.promotion, Some(PieceKind::Queen));

    // Strict capture marker & bogus tokens rejected
    assert!(matches!(
        parse_san(&b_promo, "ab8=Q"),
        Err(StudioError::InvalidSan(_))
    ));
    assert!(matches!(
        parse_san(&b_promo, "axa8=Q"),
        Err(StudioError::InvalidSan(_))
    ));
    assert!(matches!(
        parse_san(&b_promo, "Ke1=Q"),
        Err(StudioError::InvalidSan(_))
    ));
    assert!(matches!(
        parse_san(&b_promo, ""),
        Err(StudioError::InvalidSan(_))
    ));
}

#[test]
fn pgn_parse_and_serialize_roundtrip_with_variations_comments_nags_and_custom_fen() {
    let sample = r#"[Event "Club \"Finals\""]
[Site "Studio\\Online"]
[Date "2026.12.02"]
[Round "1"]
[White "Learner"]
[Black "Coach"]
[Result "1-0"]

{Pre-game note} 1. e4! e5 (1... c5 2. Nf3 (2. Nc3 Nc6) 2... d6) (1... e6 $6 {French}) 2. Qh5? Nc6 3. Bc4 Nf6?? 4. Qxf7# 1-0
"#;

    let parsed = match parse_pgn(sample) {
        Ok(g) => g,
        Err(e) => panic!("parse_pgn failed: {e:?}"),
    };
    assert_eq!(parsed.header("Event"), Some("Club \"Finals\""));
    assert_eq!(parsed.header("Site"), Some("Studio\\Online"));
    assert_eq!(parsed.result, PgnResult::WhiteWin);
    assert_eq!(
        parsed.session.mainline_san(),
        vec!["e4", "e5", "Qh5", "Nc6", "Bc4", "Nf6", "Qxf7#"]
    );

    // Verify root comment and variation tree structure (1... e5 + 1... c5 + 1... e6 after 1. e4)
    assert_eq!(
        parsed
            .session
            .node(NodeId(0))
            .ok()
            .and_then(|n| n.comment.as_deref()),
        Some("Pre-game note")
    );
    let e4_id = parsed
        .session
        .node(NodeId(0))
        .ok()
        .and_then(|n| n.children.first().copied());
    let e4_node = match e4_id.and_then(|id| parsed.session.node(id).ok()) {
        Some(n) => n,
        None => panic!("missing e4 node"),
    };
    assert_eq!(e4_node.nags, vec![1]); // '!' -> $1
    assert_eq!(e4_node.children.len(), 3); // e5, c5, e6

    // Roundtrip serialize -> re-parse and verify exact structural match
    let serialized = match parsed.to_pgn() {
        Ok(s) => s,
        Err(e) => panic!("to_pgn failed: {e:?}"),
    };
    let reparsed = match parse_pgn(&serialized) {
        Ok(g) => g,
        Err(e) => panic!("re-parse failed:\n{serialized}\nerror: {e:?}"),
    };
    assert_eq!(
        reparsed.session.mainline_san(),
        parsed.session.mainline_san()
    );
    assert_eq!(reparsed.result, parsed.result);
    assert_eq!(reparsed.header("Event"), parsed.header("Event"));

    // Custom FEN PGN roundtrip (SetUp + FEN auto-emitted)
    let fen_pgn = r#"[Event "Endgame"]
[SetUp "1"]
[FEN "6k1/8/6K1/8/8/8/8/R7 w - - 0 1"]
[Result "1-0"]

1. Ra8# ; line comment checkmate
1-0
"#;
    let fen_parsed = match parse_pgn(fen_pgn) {
        Ok(g) => g,
        Err(e) => panic!("fen_pgn failed: {e:?}"),
    };
    let fen_ser = match fen_parsed.to_pgn() {
        Ok(s) => s,
        Err(e) => panic!("{e:?}"),
    };
    assert!(fen_ser.contains("[SetUp \"1\"]"));
    assert!(fen_ser.contains("[FEN \"6k1/8/6K1/8/8/8/8/R7 w - - 0 1\"]"));
    let fen_reparsed = match parse_pgn(&fen_ser) {
        Ok(g) => g,
        Err(e) => panic!("{e:?}"),
    };
    let root_node = match fen_reparsed.session.node(NodeId(0)) {
        Ok(n) => n,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(to_fen(&root_node.board), "6k1/8/6K1/8/8/8/8/R7 w - - 0 1");
    assert_eq!(fen_reparsed.session.mainline_san(), vec!["Ra8#"]);
}

#[test]
fn pgn_enforces_dos_limits_and_never_panics_on_malformed_inputs() {
    // 1. > 2 MB byte limit
    let oversized = " ".repeat(MAX_PGN_BYTES + 1);
    assert!(matches!(
        parse_pgn(&oversized),
        Err(StudioError::PgnLimitExceeded(_))
    ));

    // 2. > 32 RAV nesting depth limit (build 33 valid moves each opening a nested branch)
    let mut deep_rav = String::from("1. e4");
    for i in 0..=MAX_RAV_DEPTH {
        if i % 2 == 0 {
            deep_rav.push_str(" (1. d4");
        } else {
            deep_rav.push_str(" (1. c4");
        }
    }
    for _ in 0..=MAX_RAV_DEPTH {
        deep_rav.push(')');
    }
    assert!(matches!(
        parse_pgn(&deep_rav),
        Err(StudioError::PgnLimitExceeded(_))
    ));

    // 3. > 2,000 plies branch limit: construct 2,001 genuinely legal plies avoiding 75-move/5-fold draws
    let long_fen = "r3k2r/pppppppp/8/8/8/8/PPPPPPPP/R3K2R w - - 0 1";
    let mut long_sess = match GameSession::from_fen(long_fen) {
        Ok(s) => s,
        Err(e) => panic!("{e:?}"),
    };
    let mut seen_hashes = std::collections::HashMap::<u64, usize>::new();
    let mut plies = 0usize;
    while plies <= MAX_BRANCH_PLIES {
        let legal = match long_sess.legal_moves() {
            Ok(m) => m,
            Err(e) => panic!("{e:?}"),
        };
        let mut chosen = None;
        if long_sess.board().halfmove_clock() >= 80 {
            chosen = legal.iter().copied().find(|m| {
                m.piece == PieceKind::Pawn
                    && m.capture_square.is_none()
                    && (m.from.rank() as i16 - m.to.rank() as i16).abs() == 1
            });
            if chosen.is_some() {
                seen_hashes.clear();
            }
        }
        if chosen.is_none() {
            let mut best: Option<(usize, chess_core::LegalMove, u64)> = None;
            for &m in legal
                .iter()
                .filter(|m| m.piece != PieceKind::Pawn && m.capture_square.is_none())
            {
                let mut probe = long_sess.board().clone();
                if chess_core::apply_legal_move(&mut probe, m).is_ok() {
                    let h = probe.zobrist_hash();
                    let count = seen_hashes.get(&h).copied().unwrap_or(0);
                    if best.as_ref().is_none_or(|(bc, _, _)| count < *bc) {
                        best = Some((count, m, h));
                        if count == 0 {
                            break;
                        }
                    }
                }
            }
            if let Some((_, m, h)) = best {
                *seen_hashes.entry(h).or_insert(0) += 1;
                chosen = Some(m);
            }
        }
        let mv = match chosen {
            Some(m) => m,
            None => panic!("failed to pick move at ply {plies}"),
        };
        assert!(long_sess
            .apply_move(MoveIntent {
                expected_epoch: long_sess.epoch(),
                from: mv.from,
                to: mv.to,
                promotion: mv.promotion,
            })
            .is_ok());
        plies += 1;
    }
    let long_pgn = match (PgnGame {
        headers: vec![
            ("FEN".to_owned(), long_fen.to_owned()),
            ("SetUp".to_owned(), "1".to_owned()),
        ],
        session: long_sess,
        result: PgnResult::Ongoing,
    })
    .to_pgn()
    {
        Ok(p) => p,
        Err(e) => panic!("{e:?}"),
    };
    assert!(matches!(
        parse_pgn(&long_pgn),
        Err(StudioError::PgnLimitExceeded(_))
    ));

    // 4. Malformed PGN inputs must return structured InvalidPgn, never panic
    let malformed = [
        "[Event \"Unclosed",
        "[ \"NoKey\"]",
        "[Event Unquoted]",
        "[Event \"MissingBracket\"",
        "1. e4 {unclosed comment",
        "1. e4 (1. d4",
        "1. e4 )",
        "1. e4 ( (1. d4) )",
        "1. e4 (1. d4 1-0)",
        "1. e4 $999",
        "1. e4 e5 2. Qh5 Kf7??", // Kf7 steps into check from Qh5!
        "(1. e4)",
    ];
    for bad in malformed {
        assert!(
            matches!(parse_pgn(bad), Err(StudioError::InvalidPgn { .. })),
            "expected InvalidPgn for '{bad}'"
        );
    }

    // 5. Quadratic comment-merge DoS regression: 50,000 short comments on one node stay O(N)
    let many_comments = "{a} ".repeat(50_000);
    let parsed_comments = match parse_pgn(&many_comments) {
        Ok(g) => g,
        Err(e) => panic!("many_comments failed: {e:?}"),
    };
    let merged_len = parsed_comments
        .session
        .node(NodeId(0))
        .ok()
        .and_then(|n| n.comment.as_ref())
        .map_or(0, String::len);
    assert_eq!(merged_len, 50_000 * 2 - 1);

    // 6. Oversized FEN rejected upfront (> 1,024 bytes)
    let oversized_fen = format!(
        "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1{}",
        " ".repeat(1100)
    );
    assert!(matches!(
        parse_fen(&oversized_fen),
        Err(StudioError::InvalidFen(_))
    ));
}

#[test]
fn glued_pgn_move_numbers_and_malformed_san_branches_are_handled_safely() {
    let glued = "1.e4 1...c5 2.Nf3 2...*";
    let parsed = match parse_pgn(glued) {
        Ok(g) => g,
        Err(e) => panic!("glued pgn failed: {e:?}"),
    };
    assert_eq!(parsed.session.mainline_san(), vec!["e4", "c5", "Nf3"]);
    assert_eq!(parsed.result, PgnResult::Ongoing);

    let board = match chess_core::BoardState::starting_position() {
        Ok(b) => b,
        Err(e) => panic!("starting_position failed: {e:?}"),
    };
    for bad in ["+", "Z4", "N", "Né", "xc5", "9xc5"] {
        assert!(
            matches!(parse_san(&board, bad), Err(StudioError::InvalidSan(_))),
            "expected InvalidSan for '{bad}'"
        );
    }
}

#[test]
fn untrusted_pgn_and_fen_adversarial_corpus_fuzz_never_panics() {
    // Explicit regression: unmatched '}' must reject immediately rather than spinning
    for stray_brace in ["}", "1. e4 } e5", "1. e4 {ok} }"] {
        assert!(
            matches!(parse_pgn(stray_brace), Err(StudioError::InvalidPgn { .. })),
            "expected InvalidPgn for stray brace '{stray_brace}'"
        );
    }

    let seeds = [
        "[Event \"Fuzz\"]\n1. e4 e5 (1... c5 {nested {braces}} ; semi\n2. Nf3) 2. Nf3 Nc6 1-0",
        "[FEN \"rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1\"]\n1... c5 *",
        "[Site \"a\\\"b\\\\c\"]\n{unterminated comment",
        "1. e4 $99999999999999999 (((((((1... e5))))))) \0\r\n 1/2-1/2",
        "[HeaderWithoutClose \"abc\n1. d4 d5 0-1",
    ];
    let mut rng: u64 = 0xD1B5_4A32_D192_ED03;
    let mut next_u64 = || -> u64 {
        rng ^= rng << 13;
        rng ^= rng >> 7;
        rng ^= rng << 17;
        rng
    };
    let mut ok_count = 0usize;
    let mut err_count = 0usize;

    for i in 0..2000 {
        let base = seeds[i % seeds.len()].as_bytes().to_vec();
        let mut mutated = base.clone();
        let mutations = (next_u64() % 6) + 1;
        for _ in 0..mutations {
            if mutated.is_empty() {
                break;
            }
            let pos = (next_u64() as usize) % mutated.len();
            match next_u64() % 5 {
                0 => mutated[pos] = (next_u64() & 0x7F) as u8,
                1 => {
                    let sym = b"{}()[]\"\\;$.*#+-0189\0\n"[next_u64() as usize % 21];
                    mutated[pos] = sym;
                }
                2 => {
                    let end = ((next_u64() as usize) % mutated.len()).max(pos);
                    mutated.drain(pos..end);
                }
                3 => {
                    mutated.extend_from_slice(b" ((({{ \"1.e4");
                }
                _ => {
                    let extra = (next_u64() as usize) % base.len().max(1);
                    mutated.extend_from_slice(&base[..extra]);
                }
            }
        }
        let s = String::from_utf8_lossy(&mutated);
        match parse_pgn(&s) {
            Ok(g) => {
                ok_count += 1;
                let _ = g.to_pgn();
            }
            Err(_) => err_count += 1,
        }
    }
    assert_eq!(ok_count + err_count, 2000);
    assert!(err_count > 0);

    // 500 adversarial FEN strings (long, bad chars, extra fields, illegal king counts)
    for i in 0..500 {
        let mut fen_bytes = b"rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1".to_vec();
        for _ in 0..3 {
            let p = (next_u64() as usize) % fen_bytes.len();
            fen_bytes[p] = b"rnbqkPRNBQK12890/ wKQkq-\0\nXYZ!"[i % 28];
        }
        let fen_str = String::from_utf8_lossy(&fen_bytes);
        let _ = parse_fen(&fen_str);
    }
}

#[test]
fn san_edge_malformed_inputs_compact_promo_perft0_and_type_helpers() {
    use chess_core::{perft, BoardState, CastlingRights};

    // Types helpers + Perft depth 0
    let mut start = match BoardState::starting_position() {
        Ok(b) => b,
        Err(e) => panic!("starting_position failed: {e:?}"),
    };
    assert_eq!(perft(&mut start, 0), Ok(1));
    assert_eq!(Square::from_index_opt(64), None);
    let e4_sq = sq("e4");
    assert_eq!(format!("{e4_sq:?}"), "Square(e4)");
    let rights = CastlingRights::NONE
        .with(CastlingRights::WHITE_KINGSIDE)
        .without(CastlingRights::WHITE_KINGSIDE);
    assert_eq!(rights, CastlingRights::NONE);

    // Compact pawn promotion without '=' (e.g. "e8Q")
    let promo = match parse_fen("k7/4P3/8/8/8/8/8/4K3 w - - 0 1") {
        Ok(b) => b,
        Err(e) => panic!("promo fen failed: {e:?}"),
    };
    let parsed_compact = parse_san(&promo, "e8Q");
    assert!(matches!(
        parsed_compact,
        Ok(m) if m.promotion == Some(PieceKind::Queen)
    ));

    // Malformed / boundary SAN error paths on standard start + knight disambig board
    for bad in [
        "e4é",   // UTF-8 boundary mismatch at split_idx
        "abxe4", // Invalid pawn capture disambig length
        "1xe4",  // Non-file pawn capture char
        "Nzxe4", // Bad 1-char knight file/rank disambig
        "N12e4", // Bad 2-char knight file+rank disambig
        "Nabc4", // Excessive 3-char disambig
    ] {
        assert!(
            matches!(parse_san(&start, bad), Err(StudioError::InvalidSan(_))),
            "expected InvalidSan for `{bad}`"
        );
    }
    assert!(matches!(
        parse_san(&promo, "e8=K"),
        Err(StudioError::InvalidSan(_))
    ));
}
