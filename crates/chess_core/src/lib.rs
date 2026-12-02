//! Authoritative chess rules, transaction-based state transitions, and notation core.
//!
//! All FIDE chess logic lives exclusively in this crate (`CHESS_RULES.md`, `ADR-0003`).

#![forbid(unsafe_code)]

pub mod attacks;
pub mod bitboard;
pub mod board;
pub mod fen;
pub mod movegen;
pub mod pawn;
pub mod pgn;
pub mod san;
pub mod session;
pub mod types;
pub mod zobrist;

pub use attacks::{all_pawn_attacks, checking_squares, is_king_in_check, pawn_attacks_from};
pub use bitboard::{between_squares, king_attacks, knight_attacks, Bitboard};
pub use board::{BoardSnapshot, BoardState, LowLevelUndo};
pub use fen::{parse_fen, to_fen};
pub use movegen::{
    apply_legal_move, generate_legal_moves, perft, perft_no_bulk, updated_castling_rights,
    CastleSide, LegalMove,
};
pub use pawn::{
    generate_legal_pawn_moves, has_legal_en_passant, validate_pawn_move, LegalPawnMove,
    PawnMoveKind,
};
pub use pgn::{
    parse_pgn, serialize_pgn, PgnGame, PgnResult, MAX_BRANCH_PLIES, MAX_PGN_BYTES, MAX_RAV_DEPTH,
};
pub use san::{format_san, parse_san};
pub use session::{
    fide_repetition_hash, has_insufficient_material, preview_moves_from_fen,
    preview_moves_from_session, CommittedTransition, GameSession, MoveIntent, NodeId,
    PreviewMoveIntent, VariationNode,
};
pub use types::{
    CastlingRights, Color, DrawReason, GameStatus, PieceDelta, PieceId, PieceKind, PlacedPiece,
    Square, StudioError,
};

/// Returns the crate contract version for workspace smoke verification.
pub fn core_contract_version() -> &'static str {
    "0.1.0-stage1.5"
}

#[cfg(test)]
mod tests {
    use super::*;

    fn sq(name: &str) -> Square {
        match Square::from_algebraic(name) {
            Ok(s) => s,
            Err(e) => panic!("invalid test square {name}: {e:?}"),
        }
    }

    #[test]
    fn square_roundtrip_and_color_check() {
        assert!(!sq("a1").is_light());
        assert!(sq("h1").is_light());
        assert!(sq("a8").is_light());
        assert!(!sq("h8").is_light());
        assert_eq!(sq("e4").to_algebraic(), "e4");
        assert_eq!(sq("e4").file(), 4);
        assert_eq!(sq("e4").rank(), 3);
        assert!(Square::from_index(64).is_err());
        assert!(Square::from_algebraic("z9").is_err());
    }

    #[test]
    fn bitboard_shifts_never_wrap_files() {
        let a4 = Bitboard::from_square(sq("a4"));
        assert!(a4.west().is_empty());
        assert!(a4.north_west().is_empty());
        assert!(a4.south_west().is_empty());
        assert_eq!(a4.east(), Bitboard::from_square(sq("b4")));

        let h5 = Bitboard::from_square(sq("h5"));
        assert!(h5.east().is_empty());
        assert!(h5.north_east().is_empty());
        assert!(h5.south_east().is_empty());
        assert_eq!(h5.west(), Bitboard::from_square(sq("g5")));
    }

    #[test]
    fn knight_and_king_attack_tables_are_accurate() {
        assert_eq!(knight_attacks(sq("a1")).count(), 2);
        assert_eq!(knight_attacks(sq("e4")).count(), 8);
        assert_eq!(king_attacks(sq("h8")).count(), 3);
        assert_eq!(king_attacks(sq("d4")).count(), 8);

        let between = between_squares(sq("a1"), sq("d4"));
        assert_eq!(
            between,
            Bitboard::from_square(sq("b2")) | Bitboard::from_square(sq("c3"))
        );
        assert!(between_squares(sq("a1"), sq("b3")).is_empty());
    }

    #[test]
    fn starting_position_invariants_and_piece_ids() {
        let board = match BoardState::starting_position() {
            Ok(b) => b,
            Err(e) => panic!("starting_position failed: {e:?}"),
        };
        assert_eq!(board.all_occupancy().count(), 32);
        assert_eq!(board.occupancy_of(Color::White).count(), 16);
        assert_eq!(board.occupancy_of(Color::Black).count(), 16);
        assert_eq!(board.castling_rights().to_fen_str(), "KQkq");
        assert_eq!(board.fullmove_number(), 1);
        assert_eq!(board.halfmove_clock(), 0);
        assert!(board.verify_invariants().is_ok());

        let snapshot = board.to_snapshot(0);
        assert_eq!(snapshot.pieces.len(), 32);
        assert_eq!(snapshot.epoch, 0);
    }

    #[test]
    fn primitive_transition_and_undo_preserve_piece_ids_and_zobrist() {
        let mut board = match BoardState::starting_position() {
            Ok(b) => b,
            Err(e) => panic!("starting_position failed: {e:?}"),
        };
        let orig_hash = board.zobrist_hash();
        let e2_piece = match board.piece_at(sq("e2")) {
            Some(p) => p,
            None => panic!("expected white pawn on e2"),
        };

        let undo1 = match board.apply_primitive_transition(
            sq("e2"),
            sq("e4"),
            None,
            None,
            None,
            CastlingRights::ALL,
            Some(sq("e3")),
            true,
        ) {
            Ok(u) => u,
            Err(e) => panic!("apply_primitive_transition failed: {e:?}"),
        };
        assert!(board.verify_invariants().is_ok());
        assert_eq!(board.side_to_move(), Color::Black);
        assert_eq!(board.en_passant_target(), Some(sq("e3")));
        let moved = match board.piece_at(sq("e4")) {
            Some(p) => p,
            None => panic!("expected white pawn on e4"),
        };
        assert_eq!(moved.piece_id, e2_piece.piece_id);
        assert_ne!(board.zobrist_hash(), orig_hash);

        if let Err(e) = board.revert_primitive_transition(&undo1) {
            panic!("revert_primitive_transition failed: {e:?}");
        }
        assert!(board.verify_invariants().is_ok());
        assert_eq!(board.zobrist_hash(), orig_hash);
        assert_eq!(board.piece_at(sq("e2")), Some(e2_piece));
        assert_eq!(board.piece_at(sq("e4")), None);
        assert_eq!(board.en_passant_target(), None);
        assert_eq!(board.side_to_move(), Color::White);
    }

    #[test]
    fn zobrist_hash_is_transposition_invariant_across_move_orders() {
        // 1. Nf3 Nc6 2. d4 d5 3. Nc3 vs 1. d4 d5 2. Nc3 Nc6 3. Nf3
        let mut b1 = match BoardState::starting_position() {
            Ok(b) => b,
            Err(e) => panic!("init b1 failed: {e:?}"),
        };
        let mut b2 = match BoardState::starting_position() {
            Ok(b) => b,
            Err(e) => panic!("init b2 failed: {e:?}"),
        };

        let seq1 = [
            (sq("g1"), sq("f3"), None),
            (sq("b8"), sq("c6"), None),
            (sq("d2"), sq("d4"), Some(sq("d3"))),
            (sq("d7"), sq("d5"), Some(sq("d6"))),
            (sq("b1"), sq("c3"), None),
        ];
        let seq2 = [
            (sq("d2"), sq("d4"), Some(sq("d3"))),
            (sq("d7"), sq("d5"), Some(sq("d6"))),
            (sq("b1"), sq("c3"), None),
            (sq("b8"), sq("c6"), None),
            (sq("g1"), sq("f3"), None),
        ];

        for (from, to, ep) in seq1 {
            if let Err(e) = b1.apply_primitive_transition(
                from,
                to,
                None,
                None,
                None,
                CastlingRights::ALL,
                ep,
                false,
            ) {
                panic!("seq1 failed: {e:?}");
            }
        }
        for (from, to, ep) in seq2 {
            if let Err(e) = b2.apply_primitive_transition(
                from,
                to,
                None,
                None,
                None,
                CastlingRights::ALL,
                ep,
                false,
            ) {
                panic!("seq2 failed: {e:?}");
            }
        }

        assert_eq!(b1.zobrist_hash(), b2.zobrist_hash());
    }

    #[test]
    fn castling_promotion_and_capture_undo_restore_exact_state() {
        let mut board = BoardState::empty();
        let wk = match board.place_new_piece(sq("e1"), Color::White, PieceKind::King) {
            Ok(id) => id,
            Err(e) => panic!("{e:?}"),
        };
        let wr = match board.place_new_piece(sq("h1"), Color::White, PieceKind::Rook) {
            Ok(id) => id,
            Err(e) => panic!("{e:?}"),
        };
        let wp = match board.place_new_piece(sq("a7"), Color::White, PieceKind::Pawn) {
            Ok(id) => id,
            Err(e) => panic!("{e:?}"),
        };
        let bk = match board.place_new_piece(sq("e8"), Color::Black, PieceKind::King) {
            Ok(id) => id,
            Err(e) => panic!("{e:?}"),
        };
        let bn = match board.place_new_piece(sq("b8"), Color::Black, PieceKind::Knight) {
            Ok(id) => id,
            Err(e) => panic!("{e:?}"),
        };
        board.set_castling_rights(CastlingRights::from_bits(CastlingRights::WHITE_KINGSIDE));
        assert!(board.verify_invariants().is_ok());
        let h0 = board.zobrist_hash();

        // White castles kingside
        let u_castle = match board.apply_primitive_transition(
            sq("e1"),
            sq("g1"),
            None,
            None,
            Some((sq("h1"), sq("f1"))),
            CastlingRights::NONE,
            None,
            false,
        ) {
            Ok(u) => u,
            Err(e) => panic!("{e:?}"),
        };
        assert_eq!(board.piece_at(sq("g1")).map(|p| p.piece_id), Some(wk));
        assert_eq!(board.piece_at(sq("f1")).map(|p| p.piece_id), Some(wr));
        assert!(board.verify_invariants().is_ok());

        // Black king steps e8->d8
        let u_bk = match board.apply_primitive_transition(
            sq("e8"),
            sq("d8"),
            None,
            None,
            None,
            CastlingRights::NONE,
            None,
            false,
        ) {
            Ok(u) => u,
            Err(e) => panic!("{e:?}"),
        };
        assert_eq!(board.piece_at(sq("d8")).map(|p| p.piece_id), Some(bk));

        // White pawn captures knight on b8 and promotes to Queen, preserving PieceId(wp)
        let u_promo = match board.apply_primitive_transition(
            sq("a7"),
            sq("b8"),
            Some(PieceKind::Queen),
            Some(sq("b8")),
            None,
            CastlingRights::NONE,
            None,
            true,
        ) {
            Ok(u) => u,
            Err(e) => panic!("{e:?}"),
        };
        let promoted = match board.piece_at(sq("b8")) {
            Some(p) => p,
            None => panic!("expected promoted queen on b8"),
        };
        assert_eq!(promoted.piece_id, wp);
        assert_eq!(promoted.kind, PieceKind::Queen);
        assert!(board.verify_invariants().is_ok());

        // Undo in reverse order
        assert!(board.revert_primitive_transition(&u_promo).is_ok());
        assert_eq!(board.piece_at(sq("b8")).map(|p| p.piece_id), Some(bn));
        assert_eq!(
            board.piece_at(sq("a7")).map(|p| (p.piece_id, p.kind)),
            Some((wp, PieceKind::Pawn))
        );
        assert!(board.revert_primitive_transition(&u_bk).is_ok());
        assert!(board.revert_primitive_transition(&u_castle).is_ok());
        assert_eq!(board.zobrist_hash(), h0);
        assert_eq!(board.piece_at(sq("e1")).map(|p| p.piece_id), Some(wk));
        assert_eq!(board.piece_at(sq("h1")).map(|p| p.piece_id), Some(wr));
        assert!(board.verify_invariants().is_ok());
    }

    #[test]
    fn en_passant_capture_distinct_from_destination_and_undo() {
        let mut board = BoardState::empty();
        assert!(board
            .place_new_piece(sq("e1"), Color::White, PieceKind::King)
            .is_ok());
        assert!(board
            .place_new_piece(sq("e8"), Color::Black, PieceKind::King)
            .is_ok());
        let wp = match board.place_new_piece(sq("e5"), Color::White, PieceKind::Pawn) {
            Ok(id) => id,
            Err(e) => panic!("{e:?}"),
        };
        let bp = match board.place_new_piece(sq("d5"), Color::Black, PieceKind::Pawn) {
            Ok(id) => id,
            Err(e) => panic!("{e:?}"),
        };
        board.set_en_passant_target(Some(sq("d6")));
        assert!(board.verify_invariants().is_ok());
        let h0 = board.zobrist_hash();

        let undo = match board.apply_primitive_transition(
            sq("e5"),
            sq("d6"),
            None,
            Some(sq("d5")),
            None,
            CastlingRights::NONE,
            None,
            true,
        ) {
            Ok(u) => u,
            Err(e) => panic!("{e:?}"),
        };
        assert!(board.verify_invariants().is_ok());
        assert_eq!(board.piece_at(sq("d6")).map(|p| p.piece_id), Some(wp));
        assert_eq!(board.piece_at(sq("d5")), None);
        assert_eq!(board.piece_at(sq("e5")), None);
        assert_eq!(board.en_passant_target(), None);

        assert!(board.revert_primitive_transition(&undo).is_ok());
        assert_eq!(board.zobrist_hash(), h0);
        assert_eq!(board.piece_at(sq("e5")).map(|p| p.piece_id), Some(wp));
        assert_eq!(board.piece_at(sq("d5")).map(|p| p.piece_id), Some(bp));
        assert_eq!(board.piece_at(sq("d6")), None);
        assert_eq!(board.en_passant_target(), Some(sq("d6")));
        assert!(board.verify_invariants().is_ok());
    }

    #[test]
    fn bitboard_masks_light_dark_and_iterators_match_all_squares() {
        for idx in 0..64u8 {
            let s = match Square::from_index(idx) {
                Ok(sq_val) => sq_val,
                Err(e) => panic!("{e:?}"),
            };
            assert_eq!(Bitboard::LIGHT_SQUARES.contains(s), s.is_light());
            assert_eq!(Bitboard::DARK_SQUARES.contains(s), !s.is_light());
            assert!(Bitboard::file_mask(s.file()).contains(s));
            assert!(Bitboard::rank_mask(s.rank()).contains(s));
        }

        let mut bb = Bitboard::EMPTY
            .with(sq("a1"))
            .with(sq("d4"))
            .with(sq("h8"))
            .without(sq("d4"));
        assert!(bb.contains(sq("a1")));
        assert!(!bb.contains(sq("d4")));
        assert_eq!(bb.lsb(), Some(sq("a1")));
        let collected: Vec<Square> = bb.iter().collect();
        assert_eq!(collected, vec![sq("a1"), sq("h8")]);
        assert_eq!(bb.pop_lsb(), Some(sq("a1")));
        assert_eq!(bb.pop_lsb(), Some(sq("h8")));
        assert_eq!(bb.pop_lsb(), None);

        assert_eq!(
            Bitboard::from_square(sq("e4")).north(),
            Bitboard::from_square(sq("e5"))
        );
        assert_eq!(
            Bitboard::from_square(sq("e4")).south(),
            Bitboard::from_square(sq("e3"))
        );
    }

    #[test]
    fn zobrist_keys_are_distinct_nonzero_and_consistent_across_states() {
        use std::collections::HashSet;
        let mut seen = HashSet::with_capacity(793);

        for color in [Color::White, Color::Black] {
            for kind in PieceKind::ALL {
                for idx in 0..64u8 {
                    let s = match Square::from_index(idx) {
                        Ok(sq_val) => sq_val,
                        Err(e) => panic!("{e:?}"),
                    };
                    let key = zobrist::piece_key(color, kind, s);
                    assert_ne!(key, 0);
                    assert!(seen.insert(key));
                }
            }
        }
        assert_ne!(zobrist::side_to_move_key(), 0);
        assert!(seen.insert(zobrist::side_to_move_key()));

        for bits in 0..16u8 {
            let key = zobrist::castling_key(CastlingRights::from_bits(bits));
            assert_ne!(key, 0);
            assert!(seen.insert(key));
        }
        for file in 0..8u8 {
            let key = zobrist::ep_file_key(file);
            assert_ne!(key, 0);
            assert!(seen.insert(key));
        }
        assert_eq!(seen.len(), 793);

        let mut board = match BoardState::starting_position() {
            Ok(b) => b,
            Err(e) => panic!("{e:?}"),
        };
        for bits in 0..16u8 {
            board.set_castling_rights(CastlingRights::from_bits(bits));
            assert_eq!(board.zobrist_hash(), board.compute_full_zobrist());
        }
        for file in 0..8u8 {
            let ep = match Square::from_coords(file, 2) {
                Ok(s) => s,
                Err(e) => panic!("{e:?}"),
            };
            board.set_en_passant_target(Some(ep));
            assert_eq!(board.zobrist_hash(), board.compute_full_zobrist());
        }
    }

    #[test]
    fn board_error_branches_atomic_rollback_and_invariant_failures() {
        // Missing kings fail invariants
        let mut board = BoardState::empty();
        assert!(matches!(
            board.verify_invariants(),
            Err(StudioError::BoardInvariantViolation(_))
        ));

        assert!(board
            .place_new_piece(sq("e1"), Color::White, PieceKind::King)
            .is_ok());
        assert!(board
            .place_new_piece(sq("e8"), Color::Black, PieceKind::King)
            .is_ok());
        assert!(board.verify_invariants().is_ok());

        // Pawn on rank 1 or rank 8 fails invariants
        let mut rank1_pawn_board = board.clone();
        assert!(rank1_pawn_board
            .place_new_piece(sq("a1"), Color::White, PieceKind::Pawn)
            .is_ok());
        assert!(matches!(
            rank1_pawn_board.verify_invariants(),
            Err(StudioError::BoardInvariantViolation(_))
        ));

        let mut rank8_pawn_board = board.clone();
        assert!(rank8_pawn_board
            .place_new_piece(sq("h8"), Color::Black, PieceKind::Pawn)
            .is_ok());
        assert!(matches!(
            rank8_pawn_board.verify_invariants(),
            Err(StudioError::BoardInvariantViolation(_))
        ));

        // Occupied / empty / duplicate PieceId errors
        assert!(matches!(
            board.place_new_piece(sq("e1"), Color::White, PieceKind::Queen),
            Err(StudioError::SquareOccupied(_))
        ));
        assert!(matches!(
            board.remove_piece_at(sq("d4")),
            Err(StudioError::SquareEmpty(_))
        ));
        assert!(matches!(
            board.place_piece_with_id(PlacedPiece {
                piece_id: PieceId(0),
                square: sq("d4"),
                color: Color::White,
                kind: PieceKind::Knight,
            }),
            Err(StudioError::DuplicatePieceId(PieceId(0)))
        ));

        // Invalid promotion target & atomic non-mutation on failed apply_primitive_transition
        assert!(board
            .place_new_piece(sq("a7"), Color::White, PieceKind::Pawn)
            .is_ok());
        let snapshot_before = board.clone();
        assert!(matches!(
            board.apply_primitive_transition(
                sq("a7"),
                sq("a8"),
                Some(PieceKind::King),
                None,
                None,
                CastlingRights::NONE,
                None,
                true,
            ),
            Err(StudioError::InvalidPromotionTarget(PieceKind::King))
        ));
        assert_eq!(board, snapshot_before);

        // Failing mid-transition (moving onto occupied e8 without capture_square) leaves board unchanged
        assert!(matches!(
            board.apply_primitive_transition(
                sq("a7"),
                sq("e8"),
                None,
                None,
                None,
                CastlingRights::NONE,
                None,
                false,
            ),
            Err(StudioError::SquareOccupied(_))
        ));
        assert_eq!(board, snapshot_before);

        // PieceId exhaustion at 255 minted IDs
        let mut id_board = BoardState::empty();
        for n in 0..255u8 {
            let sq_target = sq("a1");
            assert!(id_board
                .place_new_piece(sq_target, Color::White, PieceKind::Queen)
                .is_ok());
            assert!(id_board.remove_piece_at(sq_target).is_ok());
            let _ = n;
        }
        assert!(matches!(
            id_board.place_new_piece(sq("a1"), Color::White, PieceKind::Queen),
            Err(StudioError::PieceIdExhausted)
        ));
    }
}
