//! Authoritative board state, bitboard/mailbox synchronization, and stable PieceId tracking.

use crate::attacks::checking_squares;
use crate::bitboard::Bitboard;
use crate::fen::to_fen;
use crate::types::{
    CastlingRights, Color, DrawReason, GameStatus, PieceId, PieceKind, PlacedPiece, Square,
    StudioError,
};
use crate::zobrist;

/// Authoritative internal chess board representation.
///
/// Maintains synchronized bitboards, an O(1) mailbox with persistent `PieceId`s,
/// FIDE counters, and an incrementally updated Zobrist hash.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct BoardState {
    pieces_by_color: [Bitboard; 2],
    pieces_by_kind: [[Bitboard; 6]; 2],
    mailbox: [Option<PlacedPiece>; 64],
    side_to_move: Color,
    castling_rights: CastlingRights,
    en_passant_target: Option<Square>,
    halfmove_clock: u16,
    fullmove_number: u32,
    zobrist_hash: u64,
    next_piece_id: u8,
}

/// Immutable, FFI-ready snapshot of a [`BoardState`] at a specific `epoch`.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct BoardSnapshot {
    /// Monotonic transaction epoch.
    pub epoch: u64,
    /// All pieces currently on the board with stable identities.
    pub pieces: Vec<PlacedPiece>,
    /// Side to move.
    pub side_to_move: Color,
    /// Remaining castling rights.
    pub castling_rights: CastlingRights,
    /// Active en passant target square (`e3`/`e6`, etc.), if any.
    pub en_passant_target: Option<Square>,
    /// Half-move clock for 50/75-move rules.
    pub halfmove_clock: u16,
    /// Full-move counter starting at 1.
    pub fullmove_number: u32,
    /// Zobrist position hash.
    pub zobrist_hash: u64,
    /// Canonical FEN string of the position.
    pub fen: String,
    /// Whether the side to move is currently in check.
    pub in_check: bool,
    /// Squares of enemy pieces giving check to the side to move.
    pub checking_squares: Vec<Square>,
    /// Authoritative game status (`Ongoing`, `Checkmate`, `Stalemate`, `Draw`).
    pub game_status: GameStatus,
    /// Optional claimable draw reason (`ThreefoldRepetition`, `FiftyMoveRule`).
    pub claimable_draw: Option<DrawReason>,
}

/// Exact reversible record for a primitive piece movement/replacement operation.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct LowLevelUndo {
    /// Prior side to move.
    pub prev_side: Color,
    /// Prior castling rights.
    pub prev_castling: CastlingRights,
    /// Prior en passant target square.
    pub prev_ep: Option<Square>,
    /// Prior halfmove clock.
    pub prev_halfmove: u16,
    /// Prior fullmove number.
    pub prev_fullmove: u32,
    /// Prior Zobrist hash.
    pub prev_hash: u64,
    /// Piece removed from `from` (and moved to `to`, possibly promoted).
    pub moved_piece: PlacedPiece,
    /// Destination square of the primary piece.
    pub to: Square,
    /// Captured piece (either on `to` or en passant square), if any.
    pub captured_piece: Option<PlacedPiece>,
    /// Castling rook move `(original_rook, to_square)`, if castling occurred.
    pub castling_rook: Option<(PlacedPiece, Square)>,
}

impl BoardState {
    /// Creates an empty board with White to move, no castling rights, and fullmove `1`.
    pub fn empty() -> Self {
        let mut state = Self {
            pieces_by_color: [Bitboard::EMPTY; 2],
            pieces_by_kind: [[Bitboard::EMPTY; 6]; 2],
            mailbox: [None; 64],
            side_to_move: Color::White,
            castling_rights: CastlingRights::NONE,
            en_passant_target: None,
            halfmove_clock: 0,
            fullmove_number: 1,
            zobrist_hash: 0,
            next_piece_id: 0,
        };
        state.recompute_zobrist();
        state
    }

    /// Constructs the standard FIDE starting chess position with deterministic `PieceId`s (`0..32`).
    pub fn starting_position() -> Result<Self, StudioError> {
        let mut board = Self::empty();
        let back_rank = [
            PieceKind::Rook,
            PieceKind::Knight,
            PieceKind::Bishop,
            PieceKind::Queen,
            PieceKind::King,
            PieceKind::Bishop,
            PieceKind::Knight,
            PieceKind::Rook,
        ];

        for (file, &kind) in back_rank.iter().enumerate() {
            let f = file as u8;
            board.place_new_piece(Square::from_coords(f, 0)?, Color::White, kind)?;
            board.place_new_piece(Square::from_coords(f, 1)?, Color::White, PieceKind::Pawn)?;
            board.place_new_piece(Square::from_coords(f, 6)?, Color::Black, PieceKind::Pawn)?;
            board.place_new_piece(Square::from_coords(f, 7)?, Color::Black, kind)?;
        }

        board.set_castling_rights(CastlingRights::ALL);
        board.verify_invariants()?;
        Ok(board)
    }

    /// Places a newly minted piece on an empty square, assigning a deterministic `PieceId`.
    pub fn place_new_piece(
        &mut self,
        square: Square,
        color: Color,
        kind: PieceKind,
    ) -> Result<PieceId, StudioError> {
        if self.next_piece_id == u8::MAX {
            return Err(StudioError::PieceIdExhausted);
        }
        let id = PieceId(self.next_piece_id);
        self.place_piece_with_id(PlacedPiece {
            piece_id: id,
            square,
            color,
            kind,
        })?;
        Ok(id)
    }

    /// Places a piece with an explicit [`PieceId`] onto an empty square.
    pub fn place_piece_with_id(&mut self, piece: PlacedPiece) -> Result<(), StudioError> {
        let idx = piece.square.index() as usize;
        if self.mailbox[idx].is_some() {
            return Err(StudioError::SquareOccupied(piece.square));
        }
        if self
            .mailbox
            .iter()
            .flatten()
            .any(|p| p.piece_id == piece.piece_id)
        {
            return Err(StudioError::DuplicatePieceId(piece.piece_id));
        }

        self.mailbox[idx] = Some(piece);
        let sq_bb = Bitboard::from_square(piece.square);
        self.pieces_by_color[piece.color.index()] |= sq_bb;
        self.pieces_by_kind[piece.color.index()][piece.kind.index()] |= sq_bb;
        self.zobrist_hash ^= zobrist::piece_key(piece.color, piece.kind, piece.square);
        self.next_piece_id = self.next_piece_id.max(piece.piece_id.0.saturating_add(1));
        Ok(())
    }

    /// Removes and returns the piece at `square`.
    pub fn remove_piece_at(&mut self, square: Square) -> Result<PlacedPiece, StudioError> {
        let idx = square.index() as usize;
        let piece = self.mailbox[idx]
            .take()
            .ok_or(StudioError::SquareEmpty(square))?;
        let sq_bb = Bitboard::from_square(square);
        self.pieces_by_color[piece.color.index()] &= !sq_bb;
        self.pieces_by_kind[piece.color.index()][piece.kind.index()] &= !sq_bb;
        self.zobrist_hash ^= zobrist::piece_key(piece.color, piece.kind, square);
        Ok(piece)
    }

    /// Applies a low-level piece movement (optionally with capture, promotion, and castling rook move)
    /// while preserving `PieceId`s and returning an exact [`LowLevelUndo`] record.
    ///
    /// Atomic on error: if any precondition fails, `self` remains unmodified.
    #[allow(clippy::too_many_arguments)]
    pub fn apply_primitive_transition(
        &mut self,
        from: Square,
        to: Square,
        promotion: Option<PieceKind>,
        capture_square: Option<Square>,
        castling_rook: Option<(Square, Square)>,
        new_castling: CastlingRights,
        new_ep: Option<Square>,
        reset_halfmove: bool,
    ) -> Result<LowLevelUndo, StudioError> {
        if let Some(promo_kind) = promotion {
            if !promo_kind.is_valid_promotion_target() {
                return Err(StudioError::InvalidPromotionTarget(promo_kind));
            }
        }

        let mut next = self.clone();
        let prev_side = next.side_to_move;
        let prev_castling = next.castling_rights;
        let prev_ep = next.en_passant_target;
        let prev_halfmove = next.halfmove_clock;
        let prev_fullmove = next.fullmove_number;
        let prev_hash = next.zobrist_hash;

        let captured_piece = if let Some(cap_sq) = capture_square {
            Some(next.remove_piece_at(cap_sq)?)
        } else {
            None
        };

        let moved_piece = next.remove_piece_at(from)?;
        let landed_kind = promotion.unwrap_or(moved_piece.kind);
        next.place_piece_with_id(PlacedPiece {
            piece_id: moved_piece.piece_id,
            square: to,
            color: moved_piece.color,
            kind: landed_kind,
        })?;

        let rook_record = if let Some((rook_from, rook_to)) = castling_rook {
            let rook = next.remove_piece_at(rook_from)?;
            next.place_piece_with_id(PlacedPiece {
                piece_id: rook.piece_id,
                square: rook_to,
                color: rook.color,
                kind: rook.kind,
            })?;
            Some((rook, rook_to))
        } else {
            None
        };

        next.set_castling_rights(new_castling);
        next.set_en_passant_target(new_ep);
        next.toggle_side_to_move();

        if reset_halfmove || captured_piece.is_some() || moved_piece.kind == PieceKind::Pawn {
            next.halfmove_clock = 0;
        } else {
            next.halfmove_clock = next.halfmove_clock.saturating_add(1);
        }

        if prev_side == Color::Black {
            next.fullmove_number = next.fullmove_number.saturating_add(1);
        }

        *self = next;

        Ok(LowLevelUndo {
            prev_side,
            prev_castling,
            prev_ep,
            prev_halfmove,
            prev_fullmove,
            prev_hash,
            moved_piece,
            to,
            captured_piece,
            castling_rook: rook_record,
        })
    }

    /// Deterministically reverts a [`LowLevelUndo`] transition, restoring exact `PieceId`s and hash.
    ///
    /// Atomic on error: if any restoration step fails, `self` remains unmodified.
    pub fn revert_primitive_transition(&mut self, undo: &LowLevelUndo) -> Result<(), StudioError> {
        let mut next = self.clone();

        if let Some((orig_rook, rook_to)) = undo.castling_rook {
            let _ = next.remove_piece_at(rook_to)?;
            next.place_piece_with_id(orig_rook)?;
        }

        let _ = next.remove_piece_at(undo.to)?;
        next.place_piece_with_id(undo.moved_piece)?;

        if let Some(captured) = undo.captured_piece {
            next.place_piece_with_id(captured)?;
        }

        next.side_to_move = undo.prev_side;
        next.castling_rights = undo.prev_castling;
        next.en_passant_target = undo.prev_ep;
        next.halfmove_clock = undo.prev_halfmove;
        next.fullmove_number = undo.prev_fullmove;
        next.zobrist_hash = undo.prev_hash;

        *self = next;
        Ok(())
    }

    #[allow(clippy::too_many_arguments)]
    pub(crate) fn apply_validated_in_place(
        &mut self,
        from: Square,
        to: Square,
        promotion: Option<PieceKind>,
        capture_square: Option<Square>,
        castling_rook: Option<(Square, Square)>,
        new_castling: CastlingRights,
        new_ep: Option<Square>,
        reset_halfmove: bool,
    ) -> Result<LowLevelUndo, StudioError> {
        let prev_side = self.side_to_move;
        let prev_castling = self.castling_rights;
        let prev_ep = self.en_passant_target;
        let prev_halfmove = self.halfmove_clock;
        let prev_fullmove = self.fullmove_number;
        let prev_hash = self.zobrist_hash;

        let captured_piece = if let Some(cap_sq) = capture_square {
            Some(self.remove_piece_at(cap_sq)?)
        } else {
            None
        };

        let moved_piece = self.remove_piece_at(from)?;
        let landed_kind = promotion.unwrap_or(moved_piece.kind);
        self.place_piece_with_id(PlacedPiece {
            piece_id: moved_piece.piece_id,
            square: to,
            color: moved_piece.color,
            kind: landed_kind,
        })?;

        let rook_record = if let Some((rook_from, rook_to)) = castling_rook {
            let rook = self.remove_piece_at(rook_from)?;
            self.place_piece_with_id(PlacedPiece {
                piece_id: rook.piece_id,
                square: rook_to,
                color: rook.color,
                kind: rook.kind,
            })?;
            Some((rook, rook_to))
        } else {
            None
        };

        self.set_castling_rights(new_castling);
        self.set_en_passant_target(new_ep);
        self.toggle_side_to_move();

        if reset_halfmove || captured_piece.is_some() || moved_piece.kind == PieceKind::Pawn {
            self.halfmove_clock = 0;
        } else {
            self.halfmove_clock = self.halfmove_clock.saturating_add(1);
        }

        if prev_side == Color::Black {
            self.fullmove_number = self.fullmove_number.saturating_add(1);
        }

        Ok(LowLevelUndo {
            prev_side,
            prev_castling,
            prev_ep,
            prev_halfmove,
            prev_fullmove,
            prev_hash,
            moved_piece,
            to,
            captured_piece,
            castling_rook: rook_record,
        })
    }

    pub(crate) fn revert_validated_in_place(
        &mut self,
        undo: &LowLevelUndo,
    ) -> Result<(), StudioError> {
        if let Some((orig_rook, rook_to)) = undo.castling_rook {
            let _ = self.remove_piece_at(rook_to)?;
            self.place_piece_with_id(orig_rook)?;
        }

        let _ = self.remove_piece_at(undo.to)?;
        self.place_piece_with_id(undo.moved_piece)?;

        if let Some(captured) = undo.captured_piece {
            self.place_piece_with_id(captured)?;
        }

        self.side_to_move = undo.prev_side;
        self.castling_rights = undo.prev_castling;
        self.en_passant_target = undo.prev_ep;
        self.halfmove_clock = undo.prev_halfmove;
        self.fullmove_number = undo.prev_fullmove;
        self.zobrist_hash = undo.prev_hash;
        Ok(())
    }

    /// Updates castling rights and incrementally updates Zobrist hash.
    pub fn set_castling_rights(&mut self, rights: CastlingRights) {
        if self.castling_rights != rights {
            self.zobrist_hash ^= zobrist::castling_key(self.castling_rights);
            self.castling_rights = rights;
            self.zobrist_hash ^= zobrist::castling_key(self.castling_rights);
        }
    }

    /// Updates en passant target square and incrementally updates Zobrist hash.
    pub fn set_en_passant_target(&mut self, ep: Option<Square>) {
        if let Some(old_ep) = self.en_passant_target {
            self.zobrist_hash ^= zobrist::ep_file_key(old_ep.file());
        }
        self.en_passant_target = ep;
        if let Some(new_ep) = ep {
            self.zobrist_hash ^= zobrist::ep_file_key(new_ep.file());
        }
    }

    /// Sets side to move and updates Zobrist hash if changed.
    pub fn set_side_to_move(&mut self, side: Color) {
        if self.side_to_move != side {
            self.toggle_side_to_move();
        }
    }

    /// Toggles side to move and updates Zobrist hash.
    pub fn toggle_side_to_move(&mut self) {
        self.side_to_move = self.side_to_move.opponent();
        self.zobrist_hash ^= zobrist::side_to_move_key();
    }

    /// Sets halfmove clock and fullmove number explicitly (used by FEN parser).
    pub fn set_counters(&mut self, halfmove_clock: u16, fullmove_number: u32) {
        self.halfmove_clock = halfmove_clock;
        self.fullmove_number = fullmove_number;
    }

    /// Returns the piece occupying `square`, if any.
    #[inline]
    pub fn piece_at(&self, square: Square) -> Option<PlacedPiece> {
        self.mailbox[square.index() as usize]
    }

    /// Returns all occupied squares for `color`.
    #[inline]
    pub fn occupancy_of(&self, color: Color) -> Bitboard {
        self.pieces_by_color[color.index()]
    }

    /// Returns all occupied squares across both colors.
    #[inline]
    pub fn all_occupancy(&self) -> Bitboard {
        self.pieces_by_color[0] | self.pieces_by_color[1]
    }

    /// Returns bitboard for `(color, kind)`.
    #[inline]
    pub fn pieces(&self, color: Color, kind: PieceKind) -> Bitboard {
        self.pieces_by_kind[color.index()][kind.index()]
    }

    /// Returns side to move.
    #[inline]
    pub const fn side_to_move(&self) -> Color {
        self.side_to_move
    }

    /// Returns castling rights.
    #[inline]
    pub const fn castling_rights(&self) -> CastlingRights {
        self.castling_rights
    }

    /// Returns active en passant target square.
    #[inline]
    pub const fn en_passant_target(&self) -> Option<Square> {
        self.en_passant_target
    }

    /// Returns half-move clock.
    #[inline]
    pub const fn halfmove_clock(&self) -> u16 {
        self.halfmove_clock
    }

    /// Returns full-move number.
    #[inline]
    pub const fn fullmove_number(&self) -> u32 {
        self.fullmove_number
    }

    /// Returns current Zobrist hash.
    #[inline]
    pub const fn zobrist_hash(&self) -> u64 {
        self.zobrist_hash
    }

    /// Builds an immutable [`BoardSnapshot`] tagged with `epoch` (with `Ongoing` status default).
    pub fn to_snapshot(&self, epoch: u64) -> BoardSnapshot {
        self.to_snapshot_with_status(epoch, GameStatus::Ongoing, None)
    }

    /// Builds an immutable [`BoardSnapshot`] tagged with `epoch` and explicit game status.
    pub fn to_snapshot_with_status(
        &self,
        epoch: u64,
        game_status: GameStatus,
        claimable_draw: Option<DrawReason>,
    ) -> BoardSnapshot {
        let pieces = self.mailbox.iter().flatten().copied().collect();
        let checkers = checking_squares(self, self.side_to_move);
        BoardSnapshot {
            epoch,
            pieces,
            side_to_move: self.side_to_move,
            castling_rights: self.castling_rights,
            en_passant_target: self.en_passant_target,
            halfmove_clock: self.halfmove_clock,
            fullmove_number: self.fullmove_number,
            zobrist_hash: self.zobrist_hash,
            fen: to_fen(self),
            in_check: !checkers.is_empty(),
            checking_squares: checkers,
            game_status,
            claimable_draw,
        }
    }

    /// Recomputes Zobrist hash from scratch from current board state.
    pub fn compute_full_zobrist(&self) -> u64 {
        let mut hash = 0u64;
        for piece in self.mailbox.iter().flatten() {
            hash ^= zobrist::piece_key(piece.color, piece.kind, piece.square);
        }
        if self.side_to_move == Color::Black {
            hash ^= zobrist::side_to_move_key();
        }
        hash ^= zobrist::castling_key(self.castling_rights);
        if let Some(ep) = self.en_passant_target {
            hash ^= zobrist::ep_file_key(ep.file());
        }
        hash
    }

    fn recompute_zobrist(&mut self) {
        self.zobrist_hash = self.compute_full_zobrist();
    }

    /// Verifies complete internal consistency between mailbox, bitboards, kings,
    /// pawns, unique `PieceId`s, and Zobrist hash.
    pub fn verify_invariants(&self) -> Result<(), StudioError> {
        let mut seen_ids = [false; 256];
        let mut expected_color = [Bitboard::EMPTY; 2];
        let mut expected_kind = [[Bitboard::EMPTY; 6]; 2];

        for (idx, slot) in self.mailbox.iter().enumerate() {
            if let Some(piece) = slot {
                if piece.square.index() as usize != idx {
                    return Err(StudioError::BoardInvariantViolation(
                        "mailbox piece square disagrees with slot index",
                    ));
                }
                let id_idx = piece.piece_id.0 as usize;
                if seen_ids[id_idx] {
                    return Err(StudioError::DuplicatePieceId(piece.piece_id));
                }
                seen_ids[id_idx] = true;

                let sq_bb = Bitboard::from_square(piece.square);
                expected_color[piece.color.index()] |= sq_bb;
                expected_kind[piece.color.index()][piece.kind.index()] |= sq_bb;
            }
        }

        if expected_color != self.pieces_by_color || expected_kind != self.pieces_by_kind {
            return Err(StudioError::BoardInvariantViolation(
                "bitboard occupancy disagrees with mailbox",
            ));
        }

        if !(self.pieces_by_color[0] & self.pieces_by_color[1]).is_empty() {
            return Err(StudioError::BoardInvariantViolation(
                "white and black occupancy overlap",
            ));
        }

        if self.pieces(Color::White, PieceKind::King).count() != 1
            || self.pieces(Color::Black, PieceKind::King).count() != 1
        {
            return Err(StudioError::BoardInvariantViolation(
                "both sides must have exactly one king",
            ));
        }

        let all_pawns =
            self.pieces(Color::White, PieceKind::Pawn) | self.pieces(Color::Black, PieceKind::Pawn);
        if !(all_pawns & (Bitboard::RANK_1 | Bitboard::RANK_8)).is_empty() {
            return Err(StudioError::BoardInvariantViolation(
                "pawns cannot exist on rank 1 or rank 8",
            ));
        }

        if self.zobrist_hash != self.compute_full_zobrist() {
            return Err(StudioError::BoardInvariantViolation(
                "incremental zobrist hash disagrees with recomputed hash",
            ));
        }

        Ok(())
    }
}
