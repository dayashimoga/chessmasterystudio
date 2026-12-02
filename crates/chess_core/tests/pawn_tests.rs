//! Exhaustive dedicated test suite for `chess_core::pawn` and `chess_core::attacks`.

use chess_core::attacks::{
    all_pawn_attacks, bishop_attacks, is_king_in_check, is_square_attacked_after,
    pawn_attacks_from, queen_attacks, rook_attacks,
};
use chess_core::{
    generate_legal_pawn_moves, has_legal_en_passant, validate_pawn_move, Bitboard, BoardState,
    CastlingRights, Color, LegalPawnMove, PawnMoveKind, PieceKind, Square, StudioError,
};

fn sq(name: &str) -> Square {
    match Square::from_algebraic(name) {
        Ok(s) => s,
        Err(e) => panic!("invalid square {name}: {e:?}"),
    }
}

fn empty_with_kings(wk: &str, bk: &str, side: Color) -> BoardState {
    let mut b = BoardState::empty();
    if let Err(e) = b.place_new_piece(sq(wk), Color::White, PieceKind::King) {
        panic!("{e:?}");
    }
    if let Err(e) = b.place_new_piece(sq(bk), Color::Black, PieceKind::King) {
        panic!("{e:?}");
    }
    b.set_side_to_move(side);
    b
}

#[test]
fn initial_position_generates_16_pawn_moves_and_black_symmetry() {
    let mut b = match BoardState::starting_position() {
        Ok(board) => board,
        Err(e) => panic!("{e:?}"),
    };
    let white_moves = match generate_legal_pawn_moves(&b) {
        Ok(m) => m,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(white_moves.len(), 16);
    assert_eq!(
        white_moves
            .iter()
            .filter(|m| matches!(m.kind, PawnMoveKind::SinglePush))
            .count(),
        8
    );
    assert_eq!(
        white_moves
            .iter()
            .filter(|m| matches!(m.kind, PawnMoveKind::DoublePush { .. }))
            .count(),
        8
    );

    b.set_side_to_move(Color::Black);
    let black_moves = match generate_legal_pawn_moves(&b) {
        Ok(m) => m,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(black_moves.len(), 16);
}

#[test]
fn blocked_single_and_double_pushes_for_both_colors() {
    let mut b = empty_with_kings("a1", "h8", Color::White);
    // White e2 blocked at e3 by enemy, b2 blocked at b3 by friendly
    assert!(b
        .place_new_piece(sq("e2"), Color::White, PieceKind::Pawn)
        .is_ok());
    assert!(b
        .place_new_piece(sq("e3"), Color::Black, PieceKind::Knight)
        .is_ok());
    assert!(b
        .place_new_piece(sq("b2"), Color::White, PieceKind::Pawn)
        .is_ok());
    assert!(b
        .place_new_piece(sq("b3"), Color::White, PieceKind::Knight)
        .is_ok());
    // White d2 blocked at d4 -> only d3 legal, not d4
    assert!(b
        .place_new_piece(sq("d2"), Color::White, PieceKind::Pawn)
        .is_ok());
    assert!(b
        .place_new_piece(sq("d4"), Color::Black, PieceKind::Bishop)
        .is_ok());
    // White c3 (not home rank) -> only c4 legal, never double push c5
    assert!(b
        .place_new_piece(sq("c3"), Color::White, PieceKind::Pawn)
        .is_ok());

    let w_moves = match generate_legal_pawn_moves(&b) {
        Ok(m) => m,
        Err(e) => panic!("{e:?}"),
    };
    assert!(w_moves.contains(&LegalPawnMove {
        from: sq("d2"),
        to: sq("d3"),
        kind: PawnMoveKind::SinglePush,
    }));
    assert!(!w_moves.iter().any(|m| m.from == sq("e2")));
    assert!(!w_moves.iter().any(|m| m.from == sq("b2")));
    assert!(!w_moves
        .iter()
        .any(|m| m.from == sq("d2") && m.to == sq("d4")));
    assert!(!w_moves
        .iter()
        .any(|m| m.from == sq("c3") && m.to == sq("c5")));

    // Black: f7 blocked at f5, g7 blocked at g6 (intermediate), c6 (not home rank)
    b.set_side_to_move(Color::Black);
    assert!(b
        .place_new_piece(sq("f7"), Color::Black, PieceKind::Pawn)
        .is_ok());
    assert!(b
        .place_new_piece(sq("f5"), Color::White, PieceKind::Knight)
        .is_ok());
    assert!(b
        .place_new_piece(sq("g7"), Color::Black, PieceKind::Pawn)
        .is_ok());
    assert!(b
        .place_new_piece(sq("g6"), Color::White, PieceKind::Rook)
        .is_ok());
    assert!(b
        .place_new_piece(sq("c6"), Color::Black, PieceKind::Pawn)
        .is_ok());

    let b_moves = match generate_legal_pawn_moves(&b) {
        Ok(m) => m,
        Err(e) => panic!("{e:?}"),
    };
    assert!(b_moves
        .iter()
        .any(|m| m.from == sq("f7") && m.to == sq("f6")));
    assert!(!b_moves
        .iter()
        .any(|m| m.from == sq("f7") && m.to == sq("f5")));
    assert!(!b_moves.iter().any(|m| m.from == sq("g7")));
    assert!(!b_moves
        .iter()
        .any(|m| m.from == sq("c6") && m.to == sq("c4")));
}

#[test]
fn pawn_attacks_and_diagonal_captures_never_wrap_files_or_capture_king() {
    let a_attacks = pawn_attacks_from(Color::White, sq("a4"));
    assert_eq!(a_attacks.count(), 1);
    assert!(a_attacks.contains(sq("b5")));

    let h_attacks = pawn_attacks_from(Color::Black, sq("h5"));
    assert_eq!(h_attacks.count(), 1);
    assert!(h_attacks.contains(sq("g4")));

    // Rank 8 White / Rank 1 Black pawn attack shifts return empty
    assert!(pawn_attacks_from(Color::White, sq("d8")).is_empty());
    assert!(pawn_attacks_from(Color::Black, sq("d1")).is_empty());

    // Friendly piece on diagonal is NOT capturable; wrap-around square is NOT capturable;
    // enemy King directly on diagonal capture square is guarded against capture.
    let mut b = empty_with_kings("e1", "b5", Color::White);
    assert!(b
        .place_new_piece(sq("a4"), Color::White, PieceKind::Pawn)
        .is_ok());
    assert!(b
        .place_new_piece(sq("h4"), Color::Black, PieceKind::Pawn)
        .is_ok());
    assert!(b
        .place_new_piece(sq("h5"), Color::Black, PieceKind::Pawn)
        .is_ok());
    assert!(b
        .place_new_piece(sq("c4"), Color::White, PieceKind::Pawn)
        .is_ok());
    assert!(b
        .place_new_piece(sq("d5"), Color::White, PieceKind::Knight)
        .is_ok());

    let w_moves = match generate_legal_pawn_moves(&b) {
        Ok(m) => m,
        Err(e) => panic!("{e:?}"),
    };
    // a4->a5 only (b5 has Black King -> guarded!); c4->c5 only (d5 friendly, b5 Black King)
    assert!(!w_moves.iter().any(|m| m.to == sq("b5")));
    assert!(!w_moves.iter().any(|m| m.to == sq("d5")));
    assert!(w_moves
        .iter()
        .any(|m| m.from == sq("a4") && m.to == sq("a5")));

    // Black symmetry on h5: cannot wrap-capture a4, CAN capture g4 if enemy occupied
    let mut bb = empty_with_kings("e1", "e8", Color::Black);
    assert!(bb
        .place_new_piece(sq("h5"), Color::Black, PieceKind::Pawn)
        .is_ok());
    assert!(bb
        .place_new_piece(sq("h4"), Color::White, PieceKind::Pawn)
        .is_ok());
    assert!(bb
        .place_new_piece(sq("a4"), Color::White, PieceKind::Pawn)
        .is_ok());
    assert!(bb
        .place_new_piece(sq("g4"), Color::White, PieceKind::Bishop)
        .is_ok());
    let b_moves = match generate_legal_pawn_moves(&bb) {
        Ok(m) => m,
        Err(e) => panic!("{e:?}"),
    };
    assert!(b_moves.contains(&LegalPawnMove {
        from: sq("h5"),
        to: sq("g4"),
        kind: PawnMoveKind::Capture,
    }));
    assert!(!b_moves
        .iter()
        .any(|m| m.from == sq("h5") && m.to == sq("a4")));
}

#[test]
fn promotion_blocked_pinned_and_four_way_choices_for_both_colors() {
    // 1. White unblocked push + capture promotion (8 moves), plus blocked promotion & pinned promotion
    let mut b = empty_with_kings("e1", "h8", Color::White);
    assert!(b
        .place_new_piece(sq("a7"), Color::White, PieceKind::Pawn)
        .is_ok());
    assert!(b
        .place_new_piece(sq("b8"), Color::Black, PieceKind::Rook)
        .is_ok());
    // Blocked promotion on c7->c8
    assert!(b
        .place_new_piece(sq("c7"), Color::White, PieceKind::Pawn)
        .is_ok());
    assert!(b
        .place_new_piece(sq("c8"), Color::Black, PieceKind::Knight)
        .is_ok());
    // Horizontally/diagonally pinned pawn on f7 (Ke1? Let's pin f7 to Ke6? Put Ke5, Black Qa8 -> f6/f7: easier: Ke1, Pe7, Black Re8? No, e8 blocks e7; put Ke1, Pf7, Black Bg8? No, put Ke1, Pd7 blocked/pinned by Ba4? Put Ke1, Pc3? For rank 7->8 pin: Ke5, Pf6? Wait: Ke6, Pe7 blocked; Ke4, Pf7, Black Bg8? Put Ka7, Pb7, Black Rh7 -> Pb7-b8 exposes Ka7 to Rh7!)
    let mut promo_pin = empty_with_kings("a7", "h1", Color::White);
    assert!(promo_pin
        .place_new_piece(sq("b7"), Color::White, PieceKind::Pawn)
        .is_ok());
    assert!(promo_pin
        .place_new_piece(sq("h7"), Color::Black, PieceKind::Rook)
        .is_ok());
    assert!(promo_pin
        .place_new_piece(sq("c8"), Color::Black, PieceKind::Knight)
        .is_ok());
    let pp_moves = match generate_legal_pawn_moves(&promo_pin) {
        Ok(m) => m,
        Err(e) => panic!("{e:?}"),
    };
    // Both b7->b8 and b7xc8 promotions expose Ka7 to Rh7 -> 0 legal moves!
    assert!(pp_moves.is_empty());

    let moves = match generate_legal_pawn_moves(&b) {
        Ok(m) => m,
        Err(e) => panic!("{e:?}"),
    };
    let a7_moves: Vec<_> = moves.iter().filter(|m| m.from == sq("a7")).collect();
    assert_eq!(a7_moves.len(), 8);
    assert!(a7_moves.iter().all(|m| m.promotion().is_some()));
    assert!(!moves.iter().any(|m| m.from == sq("c7") && m.to == sq("c8")));

    // Missing promotion piece on rank 8 must fail validation
    assert!(matches!(
        validate_pawn_move(&b, sq("a7"), sq("a8"), None),
        Err(StudioError::IllegalPawnMove { .. })
    ));
    // Valid promotion piece on non-promotion square must fail validation
    assert!(matches!(
        validate_pawn_move(&b, sq("a7"), sq("a6"), Some(PieceKind::Queen)),
        Err(StudioError::IllegalPawnMove { .. })
    ));
    // Non-promotion illegal square with None
    assert!(matches!(
        validate_pawn_move(&b, sq("a7"), sq("a5"), None),
        Err(StudioError::IllegalPawnMove { .. })
    ));
    // Promoting to King or Pawn must fail with InvalidPromotionTarget
    assert!(matches!(
        validate_pawn_move(&b, sq("a7"), sq("a8"), Some(PieceKind::King)),
        Err(StudioError::InvalidPromotionTarget(PieceKind::King))
    ));
    assert!(matches!(
        validate_pawn_move(&b, sq("a7"), sq("a8"), Some(PieceKind::Pawn)),
        Err(StudioError::InvalidPromotionTarget(PieceKind::Pawn))
    ));
    // Valid underpromotion succeeds
    let valid_cap_promo = match validate_pawn_move(&b, sq("a7"), sq("b8"), Some(PieceKind::Knight))
    {
        Ok(m) => m,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(valid_cap_promo.capture_square(), Some(sq("b8")));

    // Black promotion on rank 1 (including blocked d2->d1)
    let mut bb = empty_with_kings("e1", "e8", Color::Black);
    assert!(bb
        .place_new_piece(sq("g2"), Color::Black, PieceKind::Pawn)
        .is_ok());
    assert!(bb
        .place_new_piece(sq("f1"), Color::White, PieceKind::Bishop)
        .is_ok());
    assert!(bb
        .place_new_piece(sq("d2"), Color::Black, PieceKind::Pawn)
        .is_ok());
    assert!(bb
        .place_new_piece(sq("d1"), Color::White, PieceKind::Rook)
        .is_ok());
    let bm = match generate_legal_pawn_moves(&bb) {
        Ok(m) => m,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(bm.iter().filter(|m| m.from == sq("g2")).count(), 8);
    assert!(!bm.iter().any(|m| m.from == sq("d2") && m.to == sq("d1")));
    assert!(validate_pawn_move(&bb, sq("g2"), sq("f1"), Some(PieceKind::Rook)).is_ok());
}

#[test]
fn en_passant_pins_forged_targets_and_black_white_symmetry() {
    // 1. Classic horizontal pin trap: White Ka5, Pb5; Black Pc5, Rh5 -> b5xc6 illegal
    let mut b = empty_with_kings("a5", "e8", Color::White);
    assert!(b
        .place_new_piece(sq("b5"), Color::White, PieceKind::Pawn)
        .is_ok());
    assert!(b
        .place_new_piece(sq("c5"), Color::Black, PieceKind::Pawn)
        .is_ok());
    assert!(b
        .place_new_piece(sq("h5"), Color::Black, PieceKind::Rook)
        .is_ok());
    b.set_en_passant_target(Some(sq("c6")));
    assert!(!match has_legal_en_passant(&b) {
        Ok(v) => v,
        Err(e) => panic!("{e:?}"),
    });

    // Place Knight on f5 -> EP becomes legal
    assert!(b
        .place_new_piece(sq("f5"), Color::Black, PieceKind::Knight)
        .is_ok());
    assert!(match has_legal_en_passant(&b) {
        Ok(v) => v,
        Err(e) => panic!("{e:?}"),
    });
    let ep_move = match validate_pawn_move(&b, sq("b5"), sq("c6"), None) {
        Ok(m) => m,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(ep_move.capture_square(), Some(sq("c5")));

    // 2. Black horizontal EP pin symmetry + Black legal EP execution & undo
    let mut bb = empty_with_kings("e1", "h4", Color::Black);
    assert!(bb
        .place_new_piece(sq("g4"), Color::Black, PieceKind::Pawn)
        .is_ok());
    assert!(bb
        .place_new_piece(sq("f4"), Color::White, PieceKind::Pawn)
        .is_ok());
    assert!(bb
        .place_new_piece(sq("a4"), Color::White, PieceKind::Rook)
        .is_ok());
    bb.set_en_passant_target(Some(sq("f3")));
    assert!(!match has_legal_en_passant(&bb) {
        Ok(v) => v,
        Err(e) => panic!("{e:?}"),
    });

    // Remove pin via blocker on c4 -> Black g4xf3 e.p. becomes legal & executes cleanly
    assert!(bb
        .place_new_piece(sq("c4"), Color::White, PieceKind::Knight)
        .is_ok());
    let b_ep = match validate_pawn_move(&bb, sq("g4"), sq("f3"), None) {
        Ok(m) => m,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(
        b_ep.kind,
        PawnMoveKind::EnPassant {
            captured_pawn_square: sq("f4")
        }
    );
    let undo_b_ep = match bb.apply_primitive_transition(
        b_ep.from,
        b_ep.to,
        b_ep.promotion(),
        b_ep.capture_square(),
        None,
        CastlingRights::NONE,
        None,
        true,
    ) {
        Ok(u) => u,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(bb.piece_at(sq("f4")), None);
    assert!(bb.piece_at(sq("f3")).is_some());
    assert!(bb.revert_primitive_transition(&undo_b_ep).is_ok());

    // 3. Vertical & diagonal pins + EP
    // Vertically pinned White pawn on e5 (Ke1, Re8) cannot EP d5->d6
    let mut vpin_ep = empty_with_kings("e1", "h8", Color::White);
    assert!(vpin_ep
        .place_new_piece(sq("e5"), Color::White, PieceKind::Pawn)
        .is_ok());
    assert!(vpin_ep
        .place_new_piece(sq("d5"), Color::Black, PieceKind::Pawn)
        .is_ok());
    assert!(vpin_ep
        .place_new_piece(sq("e8"), Color::Black, PieceKind::Rook)
        .is_ok());
    vpin_ep.set_en_passant_target(Some(sq("d6")));
    assert!(!match has_legal_en_passant(&vpin_ep) {
        Ok(v) => v,
        Err(e) => panic!("{e:?}"),
    });

    // Diagonally pinned White pawn on e5 (Kd4, Bg7): off-ray EP d6 illegal; along-ray EP f6 legal!
    let mut dpin_ep = empty_with_kings("d4", "a8", Color::White);
    assert!(dpin_ep
        .place_new_piece(sq("e5"), Color::White, PieceKind::Pawn)
        .is_ok());
    assert!(dpin_ep
        .place_new_piece(sq("d5"), Color::Black, PieceKind::Pawn)
        .is_ok());
    assert!(dpin_ep
        .place_new_piece(sq("f5"), Color::Black, PieceKind::Pawn)
        .is_ok());
    assert!(dpin_ep
        .place_new_piece(sq("g7"), Color::Black, PieceKind::Bishop)
        .is_ok());
    dpin_ep.set_en_passant_target(Some(sq("d6")));
    assert!(!match has_legal_en_passant(&dpin_ep) {
        Ok(v) => v,
        Err(e) => panic!("{e:?}"),
    });
    dpin_ep.set_en_passant_target(Some(sq("f6")));
    assert!(match has_legal_en_passant(&dpin_ep) {
        Ok(v) => v,
        Err(e) => panic!("{e:?}"),
    });

    // EP exposing king through captured pawn's vacated square (Kc3, Pe5, Black Pd5, Bf6) -> e5xd6 exposes Kc3 along f6-c3!
    let mut cap_vacate = empty_with_kings("c3", "h8", Color::White);
    assert!(cap_vacate
        .place_new_piece(sq("e5"), Color::White, PieceKind::Pawn)
        .is_ok());
    assert!(cap_vacate
        .place_new_piece(sq("d5"), Color::Black, PieceKind::Pawn)
        .is_ok());
    assert!(cap_vacate
        .place_new_piece(sq("f7"), Color::Black, PieceKind::Bishop)
        .is_ok());
    // Diagonal f7-e6-d5-c4-b3? Wait: f7(5,6)->e6(4,5)->d5(3,4)->c4(2,3)->b3(1,2)! Put King on b3, Bf7, Pd5, Pe5 -> e5xd6 vacates d5 exposing Kb3 to Bf7!
    let mut cap_vacate2 = empty_with_kings("b3", "h8", Color::White);
    assert!(cap_vacate2
        .place_new_piece(sq("e5"), Color::White, PieceKind::Pawn)
        .is_ok());
    assert!(cap_vacate2
        .place_new_piece(sq("d5"), Color::Black, PieceKind::Pawn)
        .is_ok());
    assert!(cap_vacate2
        .place_new_piece(sq("f7"), Color::Black, PieceKind::Bishop)
        .is_ok());
    cap_vacate2.set_en_passant_target(Some(sq("d6")));
    assert!(!match has_legal_en_passant(&cap_vacate2) {
        Ok(v) => v,
        Err(e) => panic!("{e:?}"),
    });

    // 4. Forged / invalid EP target edge cases (including Bug 1 regression!)
    let mut forged = empty_with_kings("e1", "e8", Color::White);
    assert!(forged
        .place_new_piece(sq("e5"), Color::White, PieceKind::Pawn)
        .is_ok());
    assert!(forged
        .place_new_piece(sq("d5"), Color::Black, PieceKind::Pawn)
        .is_ok());
    // (a) ep_sq occupied by a FRIENDLY piece -> must NOT allow EP!
    assert!(forged
        .place_new_piece(sq("d6"), Color::White, PieceKind::Knight)
        .is_ok());
    forged.set_en_passant_target(Some(sq("d6")));
    assert!(!match has_legal_en_passant(&forged) {
        Ok(v) => v,
        Err(e) => panic!("{e:?}"),
    });
    assert!(forged.remove_piece_at(sq("d6")).is_ok());

    // (b) ep_sq occupied by an ENEMY piece -> standard Capture, NOT EnPassant
    assert!(forged
        .place_new_piece(sq("d6"), Color::Black, PieceKind::Knight)
        .is_ok());
    let cap_not_ep = match validate_pawn_move(&forged, sq("e5"), sq("d6"), None) {
        Ok(m) => m,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(cap_not_ep.kind, PawnMoveKind::Capture);
    assert!(!match has_legal_en_passant(&forged) {
        Ok(v) => v,
        Err(e) => panic!("{e:?}"),
    });
    assert!(forged.remove_piece_at(sq("d6")).is_ok());

    // (c) ep_sq on wrong rank (d3 for White)
    assert!(forged
        .place_new_piece(sq("e2"), Color::White, PieceKind::Pawn)
        .is_ok());
    forged.set_en_passant_target(Some(sq("d3")));
    assert!(!match has_legal_en_passant(&forged) {
        Ok(v) => v,
        Err(e) => panic!("{e:?}"),
    });

    // (d) captured_pawn_sq empty
    forged.set_en_passant_target(Some(sq("f6")));
    assert!(!match has_legal_en_passant(&forged) {
        Ok(v) => v,
        Err(e) => panic!("{e:?}"),
    });

    // (e) captured_pawn_sq has friendly pawn
    assert!(forged
        .place_new_piece(sq("f5"), Color::White, PieceKind::Pawn)
        .is_ok());
    assert!(!match has_legal_en_passant(&forged) {
        Ok(v) => v,
        Err(e) => panic!("{e:?}"),
    });
    assert!(forged.remove_piece_at(sq("f5")).is_ok());

    // (f) captured_pawn_sq has enemy non-pawn
    assert!(forged
        .place_new_piece(sq("f5"), Color::Black, PieceKind::Knight)
        .is_ok());
    assert!(!match has_legal_en_passant(&forged) {
        Ok(v) => v,
        Err(e) => panic!("{e:?}"),
    });

    // (g) has_legal_en_passant fast path when None
    forged.set_en_passant_target(None);
    assert!(!match has_legal_en_passant(&forged) {
        Ok(v) => v,
        Err(e) => panic!("{e:?}"),
    });
}

#[test]
fn pins_interpositions_captures_and_double_checks_govern_pawn_legality() {
    // 1. Vertical pin on e-file: White Ke1, Pe2; Black Re8, Bd3 -> e2 pushes e3/e4, cannot capture d3
    let mut b = empty_with_kings("e1", "a8", Color::White);
    assert!(b
        .place_new_piece(sq("e2"), Color::White, PieceKind::Pawn)
        .is_ok());
    assert!(b
        .place_new_piece(sq("e8"), Color::Black, PieceKind::Rook)
        .is_ok());
    assert!(b
        .place_new_piece(sq("d3"), Color::Black, PieceKind::Bishop)
        .is_ok());
    let moves = match generate_legal_pawn_moves(&b) {
        Ok(m) => m,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(moves.len(), 2);
    assert!(moves.iter().all(|m| m.to.file() == 4));

    // 2. Diagonal pin on a5-e1: White Ke1, Pd2; Black Ba5 -> d2 cannot push or capture e3
    let mut bd = empty_with_kings("e1", "h8", Color::White);
    assert!(bd
        .place_new_piece(sq("d2"), Color::White, PieceKind::Pawn)
        .is_ok());
    assert!(bd
        .place_new_piece(sq("a5"), Color::Black, PieceKind::Bishop)
        .is_ok());
    assert!(bd
        .place_new_piece(sq("e3"), Color::Black, PieceKind::Knight)
        .is_ok());
    assert!(match generate_legal_pawn_moves(&bd) {
        Ok(m) => m.is_empty(),
        Err(e) => panic!("{e:?}"),
    });

    // Pinning Bishop adjacent on c3 -> Pd2xc3 IS legal
    let mut bd2 = empty_with_kings("e1", "h8", Color::White);
    assert!(bd2
        .place_new_piece(sq("d2"), Color::White, PieceKind::Pawn)
        .is_ok());
    assert!(bd2
        .place_new_piece(sq("c3"), Color::Black, PieceKind::Bishop)
        .is_ok());
    let bd2_moves = match generate_legal_pawn_moves(&bd2) {
        Ok(m) => m,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(
        bd2_moves,
        vec![LegalPawnMove {
            from: sq("d2"),
            to: sq("c3"),
            kind: PawnMoveKind::Capture,
        }]
    );

    // 3. Check evasion via single-push interposition (Ke1, Pd2, Ba5 -> Pd2-d3 only? Wait: Ba5-e1 passes d2? No, Ba5-b4-c3-d2-e1! Put Kb1, Pe2, Bf5 -> Pf3? Put Ka1, Pd2, Bf6 -> f6-e5-d4-c3-b2-a1: Pe2-e3? No, Pd2-d4 blocks? Wait: d4 IS on f6-a1! So Pd2-d3 does NOT block f6-a1, ONLY double push Pd2-d4 blocks f6-a1!)
    let mut dbl_block = empty_with_kings("a1", "h8", Color::White);
    assert!(dbl_block
        .place_new_piece(sq("d2"), Color::White, PieceKind::Pawn)
        .is_ok());
    assert!(dbl_block
        .place_new_piece(sq("f6"), Color::Black, PieceKind::Bishop)
        .is_ok());
    let dbl_evasion = match generate_legal_pawn_moves(&dbl_block) {
        Ok(m) => m,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(
        dbl_evasion,
        vec![LegalPawnMove {
            from: sq("d2"),
            to: sq("d4"),
            kind: PawnMoveKind::DoublePush {
                ep_target: sq("d3")
            },
        }]
    );

    // Single-push interposition + diagonal capture of checking piece
    // Ka1, Pc2, Pd2, Black Nc3? Put Black Bc3 checking Ka1 -> Pd2xc3 captures checker, Pc2 is blocked!
    // And Ka1, Pc2, Black Bd4 -> Pc2-c3 blocks d4-a1!
    let mut single_and_cap = empty_with_kings("a1", "h8", Color::White);
    assert!(single_and_cap
        .place_new_piece(sq("c2"), Color::White, PieceKind::Pawn)
        .is_ok());
    assert!(single_and_cap
        .place_new_piece(sq("d2"), Color::White, PieceKind::Pawn)
        .is_ok());
    assert!(single_and_cap
        .place_new_piece(sq("c3"), Color::Black, PieceKind::Bishop)
        .is_ok());
    let sc_evasion = match generate_legal_pawn_moves(&single_and_cap) {
        Ok(m) => m,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(
        sc_evasion,
        vec![LegalPawnMove {
            from: sq("d2"),
            to: sq("c3"),
            kind: PawnMoveKind::Capture,
        }]
    );

    let mut single_block = empty_with_kings("a1", "h8", Color::White);
    assert!(single_block
        .place_new_piece(sq("c2"), Color::White, PieceKind::Pawn)
        .is_ok());
    assert!(single_block
        .place_new_piece(sq("d4"), Color::Black, PieceKind::Bishop)
        .is_ok());
    let sb_evasion = match generate_legal_pawn_moves(&single_block) {
        Ok(m) => m,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(
        sb_evasion,
        vec![LegalPawnMove {
            from: sq("c2"),
            to: sq("c3"),
            kind: PawnMoveKind::SinglePush,
        }]
    );

    // 4. EP capture of checking pawn (White Ke4, Pe5, Black Pf5 ep f6 -> e5xf6 e.p.)
    let mut ep_check_board = empty_with_kings("e4", "h8", Color::White);
    assert!(ep_check_board
        .place_new_piece(sq("f5"), Color::Black, PieceKind::Pawn)
        .is_ok());
    assert!(ep_check_board
        .place_new_piece(sq("e5"), Color::White, PieceKind::Pawn)
        .is_ok());
    ep_check_board.set_en_passant_target(Some(sq("f6")));
    assert!(is_king_in_check(&ep_check_board, Color::White));
    let ep_evasion = match generate_legal_pawn_moves(&ep_check_board) {
        Ok(m) => m,
        Err(e) => panic!("{e:?}"),
    };
    assert_eq!(
        ep_evasion,
        vec![LegalPawnMove {
            from: sq("e5"),
            to: sq("f6"),
            kind: PawnMoveKind::EnPassant {
                captured_pawn_square: sq("f5")
            },
        }]
    );

    // 5. Double check -> zero pawn moves possible (Ke1 checked by Re8 AND Nf3; pawns on d2/g2)
    let mut double_check = empty_with_kings("e1", "h8", Color::White);
    assert!(double_check
        .place_new_piece(sq("e8"), Color::Black, PieceKind::Rook)
        .is_ok());
    assert!(double_check
        .place_new_piece(sq("f3"), Color::Black, PieceKind::Knight)
        .is_ok());
    assert!(double_check
        .place_new_piece(sq("d2"), Color::White, PieceKind::Pawn)
        .is_ok());
    assert!(double_check
        .place_new_piece(sq("g2"), Color::White, PieceKind::Pawn)
        .is_ok());
    assert!(match generate_legal_pawn_moves(&double_check) {
        Ok(m) => m.is_empty(),
        Err(e) => panic!("{e:?}"),
    });
}

#[test]
fn en_passant_discovered_check_and_primitive_execution_roundtrip() {
    // White Ke1, Ra5, Pe5, Black Kh5, Pf5 (ep f6) -> e5xf6 e.p. delivers discovered horizontal check
    let mut b = empty_with_kings("e1", "h5", Color::White);
    assert!(b
        .place_new_piece(sq("a5"), Color::White, PieceKind::Rook)
        .is_ok());
    assert!(b
        .place_new_piece(sq("e5"), Color::White, PieceKind::Pawn)
        .is_ok());
    assert!(b
        .place_new_piece(sq("f5"), Color::Black, PieceKind::Pawn)
        .is_ok());
    b.set_en_passant_target(Some(sq("f6")));

    let m = match validate_pawn_move(&b, sq("e5"), sq("f6"), None) {
        Ok(mv) => mv,
        Err(e) => panic!("{e:?}"),
    };
    let undo = match b.apply_primitive_transition(
        m.from,
        m.to,
        m.promotion(),
        m.capture_square(),
        None,
        CastlingRights::NONE,
        None,
        true,
    ) {
        Ok(u) => u,
        Err(e) => panic!("{e:?}"),
    };
    assert!(is_king_in_check(&b, Color::Black));
    assert!(b.verify_invariants().is_ok());
    assert!(b.revert_primitive_transition(&undo).is_ok());
    assert!(!is_king_in_check(&b, Color::Black));
}

#[test]
fn defensive_guards_capture_square_helpers_and_attack_queries() {
    // Missing friendly king returns BoardInvariantViolation in both generate and validate
    let no_king = BoardState::empty();
    assert!(matches!(
        generate_legal_pawn_moves(&no_king),
        Err(StudioError::BoardInvariantViolation(_))
    ));
    assert!(matches!(
        validate_pawn_move(&no_king, sq("e2"), sq("e4"), None),
        Err(StudioError::BoardInvariantViolation(_))
    ));
    assert!(!is_king_in_check(&no_king, Color::White));

    // Defensive skip if custom board contains pawns on rank 1 or rank 8
    let mut custom = empty_with_kings("e1", "e8", Color::White);
    assert!(custom
        .place_new_piece(sq("a1"), Color::White, PieceKind::Pawn)
        .is_ok());
    assert!(custom
        .place_new_piece(sq("h8"), Color::White, PieceKind::Pawn)
        .is_ok());
    assert!(match generate_legal_pawn_moves(&custom) {
        Ok(m) => m.is_empty(),
        Err(e) => panic!("{e:?}"),
    });

    // LegalPawnMove::capture_square() on quiet & push-promo variants
    let quiet = LegalPawnMove {
        from: sq("e2"),
        to: sq("e3"),
        kind: PawnMoveKind::SinglePush,
    };
    let dbl = LegalPawnMove {
        from: sq("e2"),
        to: sq("e4"),
        kind: PawnMoveKind::DoublePush {
            ep_target: sq("e3"),
        },
    };
    let promo = LegalPawnMove {
        from: sq("e7"),
        to: sq("e8"),
        kind: PawnMoveKind::PushPromotion(PieceKind::Queen),
    };
    assert_eq!(quiet.capture_square(), None);
    assert_eq!(dbl.capture_square(), None);
    assert_eq!(promo.capture_square(), None);

    // attacks.rs: all_pawn_attacks, queen_attacks, rook_attacks, bishop_attacks, King & Queen attack detection
    let w_pawns = Bitboard::from_square(sq("a2")) | Bitboard::from_square(sq("e4"));
    assert_eq!(
        all_pawn_attacks(w_pawns, Color::White),
        Bitboard::from_square(sq("b3"))
            | Bitboard::from_square(sq("d5"))
            | Bitboard::from_square(sq("f5"))
    );
    let b_pawns = Bitboard::from_square(sq("h7")) | Bitboard::from_square(sq("d5"));
    assert_eq!(
        all_pawn_attacks(b_pawns, Color::Black),
        Bitboard::from_square(sq("g6"))
            | Bitboard::from_square(sq("c4"))
            | Bitboard::from_square(sq("e4"))
    );

    let occ = Bitboard::from_square(sq("d6"));
    let q_att = queen_attacks(sq("d4"), occ);
    assert_eq!(
        q_att,
        rook_attacks(sq("d4"), occ) | bishop_attacks(sq("d4"), occ)
    );
    assert!(q_att.contains(sq("d6")));
    assert!(!q_att.contains(sq("d7")));

    // is_square_attacked_after via enemy King adjacency and enemy Queen
    let mut att_board = empty_with_kings("e1", "e3", Color::White);
    assert!(is_square_attacked_after(
        &att_board,
        sq("d2"),
        Color::Black,
        att_board.all_occupancy(),
        Bitboard::EMPTY,
    ));
    assert!(att_board
        .place_new_piece(sq("a4"), Color::Black, PieceKind::Queen)
        .is_ok());
    assert!(is_square_attacked_after(
        &att_board,
        sq("d1"),
        Color::Black,
        att_board.all_occupancy(),
        Bitboard::EMPTY,
    ));
}
