//! Transaction pipeline, SAN disambiguation, undo/redo, variation tree,
//! preview isolation, and deterministic property-based fuzz tests.

use chess_core::{
    fide_repetition_hash, parse_fen, preview_moves_from_fen, preview_moves_from_session, to_fen,
    Color, DrawReason, GameSession, GameStatus, MoveIntent, NodeId, PieceDelta, PieceKind,
    PreviewMoveIntent, Square, StudioError,
};

fn sq(name: &str) -> Square {
    match Square::from_algebraic(name) {
        Ok(s) => s,
        Err(e) => panic!("invalid square {name}: {e:?}"),
    }
}

fn intent(epoch: u64, from: &str, to: &str, promotion: Option<PieceKind>) -> MoveIntent {
    MoveIntent {
        expected_epoch: epoch,
        from: sq(from),
        to: sq(to),
        promotion,
    }
}

#[test]
fn transaction_deltas_stale_epoch_and_scholars_mate_checkmate() {
    let mut s = match GameSession::new() {
        Ok(sess) => sess,
        Err(e) => panic!("{e:?}"),
    };

    // Fool's mate: 1. f3 e5 2. g4 Qh4#
    let t1 = match s.apply_move(intent(0, "f2", "f3", None)) {
        Ok(t) => t,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(t1.epoch, 1);
    assert_eq!(t1.san, "f3");
    assert_eq!(t1.uci, "f2f3");

    // Stale epoch rejected without mutating state
    assert!(matches!(
        s.apply_move(intent(0, "e7", "e5", None)),
        Err(StudioError::StaleEpoch {
            expected: 0,
            actual: 1
        })
    ));
    assert_eq!(s.epoch(), 1);

    assert!(s.apply_move(intent(1, "e7", "e5", None)).is_ok());
    assert!(s.apply_move(intent(2, "g2", "g4", None)).is_ok());
    let mate = match s.apply_move(intent(3, "d8", "h4", None)) {
        Ok(t) => t,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(mate.san, "Qh4#");
    assert_eq!(
        mate.snapshot.game_status,
        GameStatus::Checkmate {
            winner: Color::Black
        }
    );
    assert!(mate.snapshot.in_check);
    assert_eq!(mate.snapshot.checking_squares, vec![sq("h4")]);

    // Cannot move after game is over
    assert!(matches!(
        s.apply_move(intent(4, "e2", "e4", None)),
        Err(StudioError::GameAlreadyOver(GameStatus::Checkmate {
            winner: Color::Black
        }))
    ));
}

#[test]
fn san_minimal_disambiguation_castling_en_passant_and_promotion_deltas() {
    // 1. File, rank, and full square disambiguation
    // Two rooks on a1 and h1 moving to d1 (Ke2 clear of rank 1) -> Rad1
    let mut r_file = match GameSession::from_fen("4k3/8/8/8/8/8/4K3/R6R w - - 0 1") {
        Ok(s) => s,
        Err(e) => panic!("{e:?}"),
    };
    let tr = match r_file.apply_move(intent(0, "a1", "d1", None)) {
        Ok(t) => t,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(tr.san, "Rad1");

    // Two rooks on a1 and a5 moving to a3 -> R1a3
    let mut r_rank = match GameSession::from_fen("4k3/8/8/R7/8/8/8/R3K3 w - - 0 1") {
        Ok(s) => s,
        Err(e) => panic!("{e:?}"),
    };
    let tr2 = match r_rank.apply_move(intent(0, "a1", "a3", None)) {
        Ok(t) => t,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(tr2.san, "R1a3");

    // Three queens on a1, a5, e1 all able to reach e5 -> Qa1e5 needs both file & rank!
    let mut q_both = match GameSession::from_fen("6k1/8/8/Q7/8/8/8/Q3Q2K w - - 0 1") {
        Ok(s) => s,
        Err(e) => panic!("{e:?}"),
    };
    let tq = match q_both.apply_move(intent(0, "a1", "e5", None)) {
        Ok(t) => t,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(tq.san, "Qa1e5");

    // 2. Castling emits Moved + CastlingRookMoved deltas
    let mut castle_sess = match GameSession::from_fen("4k3/8/8/8/8/8/8/R3K2R w KQ - 0 1") {
        Ok(s) => s,
        Err(e) => panic!("{e:?}"),
    };
    let tc = match castle_sess.apply_move(intent(0, "e1", "g1", None)) {
        Ok(t) => t,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(tc.san, "O-O");
    assert!(tc.deltas.iter().any(
        |d| matches!(d, PieceDelta::Moved { from, to, .. } if *from == sq("e1") && *to == sq("g1"))
    ));
    assert!(tc.deltas.iter().any(
        |d| matches!(d, PieceDelta::CastlingRookMoved { from, to, .. } if *from == sq("h1") && *to == sq("f1"))
    ));

    // 3. En passant emits EnPassantCaptured + Moved, and undo restores exact PieceDelta::Restored
    let mut ep_sess = match GameSession::from_fen("4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1") {
        Ok(s) => s,
        Err(e) => panic!("{e:?}"),
    };
    let tep = match ep_sess.apply_move(intent(0, "e5", "d6", None)) {
        Ok(t) => t,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(tep.san, "exd6");
    assert!(tep.deltas.iter().any(
        |d| matches!(d, PieceDelta::EnPassantCaptured { pawn_square, .. } if *pawn_square == sq("d5"))
    ));
    let u_ep = match ep_sess.undo(1) {
        Ok(u) => u,
        Err(e) => panic!("{e:?}"),
    };
    assert!(u_ep
        .deltas
        .iter()
        .any(|d| matches!(d, PieceDelta::Restored { square, .. } if *square == sq("d5"))));

    // 4. Promotion capture emits Captured + Moved + Promoted
    let mut promo_sess = match GameSession::from_fen("1n2k3/P7/8/8/8/8/8/4K3 w - - 0 1") {
        Ok(s) => s,
        Err(e) => panic!("{e:?}"),
    };
    let tp = match promo_sess.apply_move(intent(0, "a7", "b8", Some(PieceKind::Queen))) {
        Ok(t) => t,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(tp.san, "axb8=Q+");
    assert!(tp
        .deltas
        .iter()
        .any(|d| matches!(d, PieceDelta::Captured { square, .. } if *square == sq("b8"))));
    assert!(tp.deltas.iter().any(|d| matches!(
        d,
        PieceDelta::Promoted {
            square,
            from_kind: PieceKind::Pawn,
            to_kind: PieceKind::Queen,
            ..
        } if *square == sq("b8")
    )));
}

#[test]
fn variation_tree_branching_dedup_promote_delete_and_time_machine() {
    let mut s = match GameSession::new() {
        Ok(sess) => sess,
        Err(e) => panic!("{e:?}"),
    };

    // Mainline: 1. e4 e5
    assert!(s.apply_move(intent(0, "e2", "e4", None)).is_ok());
    let n_e4 = s.current_node_id();
    assert!(s.apply_move(intent(1, "e7", "e5", None)).is_ok());
    let n_e5 = s.current_node_id();

    // Undo back to 1. e4, then play variation 1... c5
    assert!(s.undo(2).is_ok());
    assert_eq!(s.current_node_id(), n_e4);
    assert!(s.apply_move(intent(3, "c7", "c5", None)).is_ok());
    let n_c5 = s.current_node_id();
    assert_eq!(s.mainline_san(), vec!["e4", "e5"]);

    // Undo and replay 1... c5 -> navigates to existing n_c5 rather than duplicating!
    assert!(s.undo(4).is_ok());
    assert!(s.apply_move(intent(5, "c7", "c5", None)).is_ok());
    assert_eq!(s.current_node_id(), n_c5);
    assert_eq!(s.node(n_e4).map(|n| n.children.len()).ok(), Some(2));

    // Promote 1... c5 to mainline
    assert!(s.promote_variation(6, n_c5).is_ok());
    assert_eq!(s.mainline_san(), vec!["e4", "c5"]);

    // Jump directly to n_e5 (Time Machine)
    let snap = match s.jump_to_node(7, n_e5) {
        Ok(sn) => sn,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(snap.epoch, 8);
    assert_eq!(s.current_node_id(), n_e5);

    // Delete branch n_e5 while current == n_e5 -> safely moves current to n_e4!
    assert!(s.delete_variation(8, n_e5).is_ok());
    assert_eq!(s.current_node_id(), n_e4);
    assert!(matches!(s.node(n_e5), Err(StudioError::InvalidNodeId(_))));

    // Root cannot be deleted; cannot undo at root
    assert!(matches!(
        s.delete_variation(9, NodeId(0)),
        Err(StudioError::InvalidNodeId(0))
    ));
    assert!(s.undo(9).is_ok());
    assert!(matches!(s.undo(10), Err(StudioError::CannotUndoAtRoot)));
    // Redo mainline (1. e4) works cleanly
    assert!(s.redo(10, 0).is_ok());
    assert_eq!(s.current_node_id(), n_e4);
    assert!(matches!(
        s.redo(11, 99),
        Err(StudioError::InvalidVariationBranch(99))
    ));
}

#[test]
fn preview_moves_are_strictly_isolated_from_game_session() {
    let mut s = match GameSession::new() {
        Ok(sess) => sess,
        Err(e) => panic!("{e:?}"),
    };
    assert!(s.apply_move(intent(0, "e2", "e4", None)).is_ok());
    let before_snap = match s.snapshot() {
        Ok(sn) => sn,
        Err(e) => panic!("{e:?}"),
    };

    let preview = match preview_moves_from_session(
        &s,
        &[
            PreviewMoveIntent {
                from: sq("e7"),
                to: sq("e5"),
                promotion: None,
            },
            PreviewMoveIntent {
                from: sq("g1"),
                to: sq("f3"),
                promotion: None,
            },
            PreviewMoveIntent {
                from: sq("b8"),
                to: sq("c6"),
                promotion: None,
            },
        ],
    ) {
        Ok(p) => p,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(preview.len(), 3);
    assert_eq!(preview[0].san, "e5");
    assert_eq!(preview[1].san, "Nf3");
    assert_eq!(preview[2].san, "Nc6");

    // Authoritative GameSession MUST remain untouched
    let after_snap = match s.snapshot() {
        Ok(sn) => sn,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(before_snap, after_snap);
    assert_eq!(s.epoch(), 1);
    assert_eq!(s.mainline_san(), vec!["e4"]);

    // preview_moves_from_fen also rejects illegal hypothetical moves cleanly
    assert!(matches!(
        preview_moves_from_fen(
            &after_snap.fen,
            &[PreviewMoveIntent {
                from: sq("e7"),
                to: sq("e4"),
                promotion: None,
            }]
        ),
        Err(StudioError::IllegalMove { .. })
    ));
}

#[test]
fn fide_repetition_hash_ignores_ineffective_en_passant() {
    // After 1. e4, Black has no pawn on d4/f4 so EP on e3 is NOT legally playable.
    // After 1. e3 Nc6 2. e4 Nb8 (actually same pawn on e4, EP=e3 vs no EP):
    // Directly compare FEN with `e3` vs FEN without `-` (if no pawn can capture EP):
    let with_ineffective_ep =
        match parse_fen("rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq e3 0 1") {
            Ok(b) => b,
            Err(e) => panic!("{e:?}"),
        };
    let without_ep = match parse_fen("rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1") {
        Ok(b) => b,
        Err(e) => panic!("{e:?}"),
    };
    assert_ne!(
        with_ineffective_ep.zobrist_hash(),
        without_ep.zobrist_hash()
    );
    assert_eq!(
        match fide_repetition_hash(&with_ineffective_ep) {
            Ok(h) => h,
            Err(e) => panic!("{e:?}"),
        },
        match fide_repetition_hash(&without_ep) {
            Ok(h) => h,
            Err(e) => panic!("{e:?}"),
        }
    );

    // When a Black pawn CAN legally capture EP (e.g. Black pawn on d4), hashes MUST differ!
    let with_effective_ep =
        match parse_fen("rnbqkbnr/ppp1pppp/8/8/3pP3/8/PPPP1PPP/RNBQKBNR b KQkq e3 0 1") {
            Ok(b) => b,
            Err(e) => panic!("{e:?}"),
        };
    let without_effective_ep =
        match parse_fen("rnbqkbnr/ppp1pppp/8/8/3pP3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1") {
            Ok(b) => b,
            Err(e) => panic!("{e:?}"),
        };
    assert_ne!(
        fide_repetition_hash(&with_effective_ep).ok(),
        fide_repetition_hash(&without_effective_ep).ok()
    );
}

#[test]
fn property_fuzz_random_games_undo_redo_variations_and_preview_invariants() {
    // Deterministic SplitMix64 PRNG so any failure is 100% reproducible.
    let mut seed = 0xC4E5_5F02_2026_1202u64;
    let mut next_rand = || -> u64 {
        seed = seed.wrapping_add(0x9E37_79B9_7F4A_7C15);
        let mut z = seed;
        z = (z ^ (z >> 30)).wrapping_mul(0xBF58_476D_1CE4_E5B9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94D0_49BB_1331_11EB);
        z ^ (z >> 31)
    };

    for _game in 0..40 {
        let mut s = match GameSession::new() {
            Ok(sess) => sess,
            Err(e) => panic!("{e:?}"),
        };

        for _step in 0..80 {
            assert!(s.board().verify_invariants().is_ok());

            let legal = match s.legal_moves() {
                Ok(m) => m,
                Err(e) => panic!("{e:?}"),
            };
            if legal.is_empty() {
                break;
            }

            let roll = next_rand() % 10;
            if roll == 0 && s.current_node_id() != NodeId(0) {
                // Random undo + verify FEN & PieceId restoration + redo
                let before_fen = to_fen(s.board());
                let before_pieces = match s.snapshot() {
                    Ok(sn) => sn.pieces,
                    Err(e) => panic!("{e:?}"),
                };
                assert!(s.undo(s.epoch()).is_ok());
                assert!(s.board().verify_invariants().is_ok());

                // Also test isolated preview from undone position
                let preview_legal = match s.legal_moves() {
                    Ok(m) => m,
                    Err(e) => panic!("{e:?}"),
                };
                if !preview_legal.is_empty() {
                    let pm = preview_legal[(next_rand() as usize) % preview_legal.len()];
                    let epoch_snap = s.epoch();
                    let fen_snap = to_fen(s.board());
                    assert!(preview_moves_from_session(
                        &s,
                        &[PreviewMoveIntent {
                            from: pm.from,
                            to: pm.to,
                            promotion: pm.promotion,
                        }]
                    )
                    .is_ok());
                    assert_eq!(s.epoch(), epoch_snap);
                    assert_eq!(to_fen(s.board()), fen_snap);
                }

                // Redo last child branch
                let child_count = match s.node(s.current_node_id()) {
                    Ok(n) => n.children.len(),
                    Err(e) => panic!("{e:?}"),
                };
                let redo_res = s.redo(s.epoch(), child_count - 1);
                assert!(redo_res.is_ok());
                assert_eq!(to_fen(s.board()), before_fen);
                let after_pieces = match s.snapshot() {
                    Ok(sn) => sn.pieces,
                    Err(e) => panic!("{e:?}"),
                };
                assert_eq!(after_pieces, before_pieces);
            } else {
                // Play a random legal move
                let mv = legal[(next_rand() as usize) % legal.len()];
                let res = s.apply_move(MoveIntent {
                    expected_epoch: s.epoch(),
                    from: mv.from,
                    to: mv.to,
                    promotion: mv.promotion,
                });
                assert!(res.is_ok());
            }
        }

        // Unwind all the way back to root and verify starting FEN restored
        while s.current_node_id() != NodeId(0) {
            assert!(s.undo(s.epoch()).is_ok());
        }
        assert_eq!(
            to_fen(s.board()),
            "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
        );
    }
}

#[test]
fn promotion_undo_deltas_are_ordered_and_queenside_castle_san() {
    let mut promo = match GameSession::from_fen("1n2k3/P7/8/8/8/8/8/4K3 w - - 0 1") {
        Ok(s) => s,
        Err(e) => panic!("{e:?}"),
    };
    let forward = match promo.apply_move(intent(0, "a7", "b8", Some(PieceKind::Queen))) {
        Ok(t) => t,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(forward.san, "axb8=Q+");

    let undo = match promo.undo(1) {
        Ok(u) => u,
        Err(e) => panic!("{e:?}"),
    };
    // Exact physical order: 1. Demote at b8, 2. Move b8->a7, 3. Restore captured Knight at b8
    assert_eq!(undo.deltas.len(), 3);
    assert!(matches!(
        undo.deltas[0],
        PieceDelta::Promoted {
            square,
            from_kind: PieceKind::Queen,
            to_kind: PieceKind::Pawn,
            ..
        } if square == sq("b8")
    ));
    assert!(matches!(
        undo.deltas[1],
        PieceDelta::Moved { from, to, .. } if from == sq("b8") && to == sq("a7")
    ));
    assert!(matches!(
        undo.deltas[2],
        PieceDelta::Restored {
            square,
            kind: PieceKind::Knight,
            color: Color::Black,
            ..
        } if square == sq("b8")
    ));

    // Queenside castling SAN (`O-O-O+`)
    let mut q_castle = match GameSession::from_fen("3k4/8/8/8/8/8/8/R3K2R w KQ - 0 1") {
        Ok(s) => s,
        Err(e) => panic!("{e:?}"),
    };
    let tc = match q_castle.apply_move(intent(0, "e1", "c1", None)) {
        Ok(t) => t,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(tc.san, "O-O-O+");
}

#[test]
fn stalemate_threefold_fivefold_fifty_and_seventy_five_move_rules() {
    // 1. Stalemate detection on move
    let sm = match GameSession::from_fen("7k/5Q2/6K1/8/8/8/8/8 b - - 0 1") {
        Ok(s) => s,
        Err(e) => panic!("{e:?}"),
    };
    let sm_snap = match sm.snapshot() {
        Ok(sn) => sn,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(sm_snap.game_status, GameStatus::Stalemate);
    assert!(sm.legal_moves().ok().is_some_and(|m| m.is_empty()));

    // 2. Threefold (claimable) -> Fivefold (automatic draw) via Nf3/Ng1 & Nf6/Ng8
    let mut rep = match GameSession::new() {
        Ok(s) => s,
        Err(e) => panic!("{e:?}"),
    };
    let cycle = [("g1", "f3"), ("g8", "f6"), ("f3", "g1"), ("f6", "g8")];
    for c in 0..4 {
        for &(from, to) in &cycle {
            let t = match rep.apply_move(intent(rep.epoch(), from, to, None)) {
                Ok(tr) => tr,
                Err(e) => panic!("cycle {c} {from}->{to}: {e:?}"),
            };
            if c == 1 && (from, to) == ("f6", "g8") {
                assert_eq!(t.snapshot.game_status, GameStatus::Ongoing);
                assert_eq!(
                    t.snapshot.claimable_draw,
                    Some(DrawReason::ThreefoldRepetition)
                );
            }
            if c == 3 && (from, to) == ("f6", "g8") {
                assert_eq!(
                    t.snapshot.game_status,
                    GameStatus::Draw(DrawReason::FivefoldRepetition)
                );
            }
        }
    }

    // 3. Fifty-move (claimable at 100) and Seventy-five-move (automatic at 150),
    //    AND checkmate overrides 75-move rule!
    let mut fifty = match GameSession::from_fen("4k3/8/8/8/8/8/8/R3K3 w - - 99 50") {
        Ok(s) => s,
        Err(e) => panic!("{e:?}"),
    };
    let t100 = match fifty.apply_move(intent(0, "a1", "b1", None)) {
        Ok(t) => t,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(t100.snapshot.halfmove_clock, 100);
    assert_eq!(t100.snapshot.game_status, GameStatus::Ongoing);
    assert_eq!(
        t100.snapshot.claimable_draw,
        Some(DrawReason::FiftyMoveRule)
    );

    let mut seventy_five = match GameSession::from_fen("4k3/8/8/8/8/8/8/R3K3 w - - 149 75") {
        Ok(s) => s,
        Err(e) => panic!("{e:?}"),
    };
    let t150 = match seventy_five.apply_move(intent(0, "a1", "b1", None)) {
        Ok(t) => t,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(t150.snapshot.halfmove_clock, 150);
    assert_eq!(
        t150.snapshot.game_status,
        GameStatus::Draw(DrawReason::SeventyFiveMoveRule)
    );

    // Checkmate on halfmove 150 MUST win over 75-move draw!
    let mut mate_at_150 = match GameSession::from_fen("6k1/8/6K1/8/8/8/8/R7 w - - 149 75") {
        Ok(s) => s,
        Err(e) => panic!("{e:?}"),
    };
    let tm = match mate_at_150.apply_move(intent(0, "a1", "a8", None)) {
        Ok(t) => t,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(tm.san, "Ra8#");
    assert_eq!(
        tm.snapshot.game_status,
        GameStatus::Checkmate {
            winner: Color::White
        }
    );
}

#[test]
fn stale_epoch_and_grandchild_variation_deletion_guards() {
    let mut s = match GameSession::new() {
        Ok(sess) => sess,
        Err(e) => panic!("{e:?}"),
    };
    assert!(s.apply_move(intent(0, "e2", "e4", None)).is_ok()); // epoch 1
    let n_e4 = s.current_node_id();
    assert!(s.apply_move(intent(1, "e7", "e5", None)).is_ok()); // epoch 2
    let n_e5 = s.current_node_id();
    assert!(s.apply_move(intent(2, "g1", "f3", None)).is_ok()); // epoch 3
    let n_nf3 = s.current_node_id();

    // Stale epoch checks on undo, redo, jump_to_node, promote_variation, delete_variation
    assert!(matches!(
        s.undo(0),
        Err(StudioError::StaleEpoch {
            expected: 0,
            actual: 3
        })
    ));
    assert!(matches!(
        s.redo(0, 0),
        Err(StudioError::StaleEpoch {
            expected: 0,
            actual: 3
        })
    ));
    assert!(matches!(
        s.jump_to_node(0, n_e4),
        Err(StudioError::StaleEpoch {
            expected: 0,
            actual: 3
        })
    ));
    assert!(matches!(
        s.promote_variation(0, n_e5),
        Err(StudioError::StaleEpoch {
            expected: 0,
            actual: 3
        })
    ));
    assert!(matches!(
        s.delete_variation(0, n_e5),
        Err(StudioError::StaleEpoch {
            expected: 0,
            actual: 3
        })
    ));

    // Delete parent branch n_e5 while current == grandchild n_nf3 -> current moves safely to n_e4, and n_nf3 is pruned!
    assert!(s.delete_variation(3, n_e5).is_ok()); // epoch 4
    assert_eq!(s.current_node_id(), n_e4);
    assert!(matches!(s.node(n_nf3), Err(StudioError::InvalidNodeId(_))));

    // Add 1... c5 and 1... e6, stay on 1... c5, delete sibling 1... e6 -> current stays 1... c5!
    assert!(s.apply_move(intent(4, "c7", "c5", None)).is_ok()); // epoch 5
    let n_c5 = s.current_node_id();
    assert!(s.undo(5).is_ok()); // epoch 6
    assert!(s.apply_move(intent(6, "e7", "e6", None)).is_ok()); // epoch 7
    let n_e6 = s.current_node_id();
    assert!(s.jump_to_node(7, n_c5).is_ok()); // epoch 8
    assert!(s.delete_variation(8, n_e6).is_ok()); // epoch 9
    assert_eq!(s.current_node_id(), n_c5);
}

#[test]
fn session_comments_nags_path_and_invalid_promotion_guards() {
    let mut s = match GameSession::new() {
        Ok(sess) => sess,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(s.nodes().len(), 1);

    assert!(s.apply_move(intent(0, "e2", "e4", None)).is_ok()); // epoch 1
    let n_e4 = s.current_node_id();
    assert!(s.apply_move(intent(1, "e7", "e5", None)).is_ok()); // epoch 2
    let n_e5 = s.current_node_id();

    let path = s.path_to_current();
    assert_eq!(path, vec![NodeId(0), n_e4, n_e5]);

    // Invalid promotion target error branch (`PieceKind::Pawn` cannot be promoted to)
    assert!(matches!(
        s.apply_move(intent(2, "g1", "f3", Some(PieceKind::Pawn))),
        Err(StudioError::InvalidPromotionTarget(PieceKind::Pawn))
    ));

    // set_comment / append_comment + stale epoch + invalid node
    assert!(matches!(
        s.set_comment(0, n_e4, Some("bad".to_owned())),
        Err(StudioError::StaleEpoch {
            expected: 0,
            actual: 2
        })
    ));
    assert!(matches!(
        s.set_comment(2, NodeId(999), Some("missing".to_owned())),
        Err(StudioError::InvalidNodeId(999))
    ));
    assert!(s
        .set_comment(2, n_e4, Some("King's pawn opening".to_owned()))
        .is_ok()); // epoch 3

    assert!(matches!(
        s.append_comment(0, n_e4, "stale"),
        Err(StudioError::StaleEpoch {
            expected: 0,
            actual: 3
        })
    ));
    assert!(matches!(
        s.append_comment(3, NodeId(999), "missing"),
        Err(StudioError::InvalidNodeId(999))
    ));
    assert!(s.append_comment(3, n_e4, "(flexible)").is_ok()); // epoch 4
    assert!(s.append_comment(4, n_e5, "Classical reply").is_ok()); // epoch 5
    let e4_comment = match s.node(n_e4) {
        Ok(n) => n.comment.as_deref(),
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(e4_comment, Some("King's pawn opening (flexible)"));

    // add_nag & set_nags + stale/invalid guards
    assert!(matches!(
        s.add_nag(0, n_e4, 1),
        Err(StudioError::StaleEpoch {
            expected: 0,
            actual: 5
        })
    ));
    assert!(matches!(
        s.add_nag(5, NodeId(999), 1),
        Err(StudioError::InvalidNodeId(999))
    ));
    assert!(s.add_nag(5, n_e4, 1).is_ok()); // epoch 6
    assert!(s.add_nag(6, n_e4, 1).is_ok()); // epoch 7 (dedup)

    assert!(matches!(
        s.set_nags(0, n_e4, vec![2]),
        Err(StudioError::StaleEpoch {
            expected: 0,
            actual: 7
        })
    ));
    assert!(matches!(
        s.set_nags(7, NodeId(999), vec![2]),
        Err(StudioError::InvalidNodeId(999))
    ));
    assert!(s.set_nags(7, n_e4, vec![1, 14, 1, 5]).is_ok()); // epoch 8
    let e4_nags = match s.node(n_e4) {
        Ok(n) => n.nags.clone(),
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(e4_nags, vec![1, 14, 5]);
}
