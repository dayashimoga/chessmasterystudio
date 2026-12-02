//! Transaction-based `GameSession`, deterministic undo/redo, branching variation tree,
//! and isolated read-only `preview_moves` API (`CHESS_RULES.md`, `ADR-0003`).

use crate::attacks::is_king_in_check;
use crate::bitboard::Bitboard;
use crate::board::{BoardSnapshot, BoardState};
use crate::fen::parse_fen;
use crate::movegen::{apply_legal_move, castling_rook_squares, generate_legal_moves, LegalMove};
use crate::pawn::has_legal_en_passant;
use crate::san::format_san;
use crate::types::{Color, DrawReason, GameStatus, PieceDelta, PieceKind, Square, StudioError};
use crate::zobrist;

/// Intent submitted by UI/client to commit a move on a [`GameSession`].
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct MoveIntent {
    /// Epoch expected by the caller (guards against stale concurrent submissions).
    pub expected_epoch: u64,
    /// Origin square.
    pub from: Square,
    /// Destination square.
    pub to: Square,
    /// Promotion target piece kind (`Q/R/B/N`) when moving onto promotion rank.
    pub promotion: Option<PieceKind>,
}

/// Hypothetical move intent for isolated read-only preview exploration (`ADR-0003`).
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct PreviewMoveIntent {
    /// Origin square.
    pub from: Square,
    /// Destination square.
    pub to: Square,
    /// Promotion target piece kind (`Q/R/B/N`) when moving onto promotion rank.
    pub promotion: Option<PieceKind>,
}

/// Authoritative output of a committed state transition (move, undo, or redo).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct CommittedTransition {
    /// New monotonic session epoch after commit.
    pub epoch: u64,
    /// UCI move notation (`"e2e4"`, `"e7e8q"`), or `"undo"` when reverting.
    pub uci: String,
    /// FIDE SAN notation (`"e4"`, `"O-O"`, `"exd8=Q#"`), or `"undo"` when reverting.
    pub san: String,
    /// Exact piece deltas for synchronized renderer animation.
    pub deltas: Vec<PieceDelta>,
    /// Updated immutable snapshot at `epoch`.
    pub snapshot: BoardSnapshot,
}

/// Node identifier inside a [`GameSession`] variation tree.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub struct NodeId(pub usize);

/// Single node inside a game's branching variation tree.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct VariationNode {
    /// Node identifier.
    pub id: NodeId,
    /// Parent node (`None` for root).
    pub parent: Option<NodeId>,
    /// Ordered child variations (`children[0]` is mainline continuation at this ply).
    pub children: Vec<NodeId>,
    /// Move that led to this node (`None` at root).
    pub incoming_move: Option<LegalMove>,
    /// UCI string of `incoming_move`.
    pub uci: Option<String>,
    /// SAN string of `incoming_move`.
    pub san: Option<String>,
    /// Forward piece deltas from parent -> this node.
    pub forward_deltas: Vec<PieceDelta>,
    /// Reverse piece deltas from this node -> parent (for animated undo).
    pub undo_deltas: Vec<PieceDelta>,
    /// Authoritative board state at this node.
    pub board: BoardState,
    /// Polyglot / FIDE effective-EP repetition hash for this node.
    pub repetition_hash: u64,
    /// Optional PGN/study comment attached to this node.
    pub comment: Option<String>,
    /// Numeric Annotation Glyphs (`$1`, `$2`, etc.).
    pub nags: Vec<u8>,
    /// False if pruned via `delete_variation`.
    pub active: bool,
}

/// Authoritative game session owning move history, variation tree, and monotonic epochs.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct GameSession {
    epoch: u64,
    current: NodeId,
    nodes: Vec<VariationNode>,
}

impl GameSession {
    /// Creates a new session starting from the standard FIDE initial position (`epoch = 0`).
    pub fn new() -> Result<Self, StudioError> {
        let board = BoardState::starting_position()?;
        Self::from_board(board)
    }

    /// Creates a new session initialized from a validated FEN position (`epoch = 0`).
    pub fn from_fen(fen: &str) -> Result<Self, StudioError> {
        let board = parse_fen(fen)?;
        Self::from_board(board)
    }

    fn from_board(board: BoardState) -> Result<Self, StudioError> {
        let repetition_hash = fide_repetition_hash(&board)?;
        let root = VariationNode {
            id: NodeId(0),
            parent: None,
            children: Vec::new(),
            incoming_move: None,
            uci: None,
            san: None,
            forward_deltas: Vec::new(),
            undo_deltas: Vec::new(),
            board,
            repetition_hash,
            comment: None,
            nags: Vec::new(),
            active: true,
        };
        Ok(Self {
            epoch: 0,
            current: NodeId(0),
            nodes: vec![root],
        })
    }

    /// Returns the current monotonic transaction epoch.
    #[inline]
    pub const fn epoch(&self) -> u64 {
        self.epoch
    }

    /// Returns the active variation tree node ID.
    #[inline]
    pub const fn current_node_id(&self) -> NodeId {
        self.current
    }

    /// Returns the internal node backing slice (filter by `.active`).
    #[inline]
    pub fn nodes(&self) -> &[VariationNode] {
        &self.nodes
    }

    /// Returns a reference to an active node by `id`.
    pub fn node(&self, id: NodeId) -> Result<&VariationNode, StudioError> {
        self.nodes
            .get(id.0)
            .filter(|n| n.active)
            .ok_or(StudioError::InvalidNodeId(id.0))
    }

    /// Returns the current authoritative [`BoardState`].
    pub fn board(&self) -> &BoardState {
        &self.nodes[self.current.0].board
    }

    /// Computes the current immutable [`BoardSnapshot`].
    pub fn snapshot(&self) -> Result<BoardSnapshot, StudioError> {
        let board = self.board();
        let (status, claimable) = self.evaluate_status_at(self.current)?;
        Ok(board.to_snapshot_with_status(self.epoch, status, claimable))
    }

    /// Returns all FIDE-legal moves at the current position (empty if terminal).
    pub fn legal_moves(&self) -> Result<Vec<LegalMove>, StudioError> {
        let (status, _) = self.evaluate_status_at(self.current)?;
        if status != GameStatus::Ongoing {
            return Ok(Vec::new());
        }
        generate_legal_moves(self.board())
    }

    /// Validates and commits a [`MoveIntent`], advancing `epoch` and variation tree state.
    pub fn apply_move(&mut self, intent: MoveIntent) -> Result<CommittedTransition, StudioError> {
        if intent.expected_epoch != self.epoch {
            return Err(StudioError::StaleEpoch {
                expected: intent.expected_epoch,
                actual: self.epoch,
            });
        }

        let (cur_status, _) = self.evaluate_status_at(self.current)?;
        if cur_status != GameStatus::Ongoing {
            return Err(StudioError::GameAlreadyOver(cur_status));
        }

        let board_before = self.nodes[self.current.0].board.clone();
        let legal_before = generate_legal_moves(&board_before)?;
        let matched = legal_before.iter().copied().find(|m| {
            m.from == intent.from && m.to == intent.to && m.promotion == intent.promotion
        });

        let mv = match matched {
            Some(m) => m,
            None => {
                if let Some(promo) = intent.promotion {
                    if !promo.is_valid_promotion_target() {
                        return Err(StudioError::InvalidPromotionTarget(promo));
                    }
                }
                return Err(StudioError::IllegalMove {
                    from: intent.from,
                    to: intent.to,
                    promotion: intent.promotion,
                });
            }
        };

        // If an identical variation child already exists under `current`, navigate to it cleanly!
        let existing_child = self.nodes[self.current.0]
            .children
            .iter()
            .copied()
            .find(|&cid| self.nodes[cid.0].active && self.nodes[cid.0].incoming_move == Some(mv));

        if let Some(cid) = existing_child {
            self.epoch = self.epoch.saturating_add(1);
            self.current = cid;
            let (status, claimable) = self.evaluate_status_at(cid)?;
            let node = &self.nodes[cid.0];
            return Ok(CommittedTransition {
                epoch: self.epoch,
                uci: node.uci.clone().unwrap_or_default(),
                san: node.san.clone().unwrap_or_default(),
                deltas: node.forward_deltas.clone(),
                snapshot: node
                    .board
                    .to_snapshot_with_status(self.epoch, status, claimable),
            });
        }

        // Compute exact forward & reverse piece deltas BEFORE mutating board_after
        let (forward_deltas, undo_deltas) = compute_transition_deltas(&board_before, mv)?;

        let mut board_after = board_before.clone();
        apply_legal_move(&mut board_after, mv)?;
        let uci = mv.to_uci();
        let san = format_san(&board_before, mv, &board_after, &legal_before)?;
        let repetition_hash = fide_repetition_hash(&board_after)?;

        let new_id = NodeId(self.nodes.len());
        let new_node = VariationNode {
            id: new_id,
            parent: Some(self.current),
            children: Vec::new(),
            incoming_move: Some(mv),
            uci: Some(uci.clone()),
            san: Some(san.clone()),
            forward_deltas: forward_deltas.clone(),
            undo_deltas,
            board: board_after,
            repetition_hash,
            comment: None,
            nags: Vec::new(),
            active: true,
        };

        self.nodes.push(new_node);
        self.nodes[self.current.0].children.push(new_id);
        self.current = new_id;
        self.epoch = self.epoch.saturating_add(1);

        let (status, claimable) = self.evaluate_status_at(new_id)?;
        let snapshot = self.nodes[new_id.0]
            .board
            .to_snapshot_with_status(self.epoch, status, claimable);

        Ok(CommittedTransition {
            epoch: self.epoch,
            uci,
            san,
            deltas: forward_deltas,
            snapshot,
        })
    }

    /// Deterministically steps back one ply to the parent node, returning reverse animation deltas.
    pub fn undo(&mut self, expected_epoch: u64) -> Result<CommittedTransition, StudioError> {
        if expected_epoch != self.epoch {
            return Err(StudioError::StaleEpoch {
                expected: expected_epoch,
                actual: self.epoch,
            });
        }
        let cur = &self.nodes[self.current.0];
        let parent_id = cur.parent.ok_or(StudioError::CannotUndoAtRoot)?;
        let undo_deltas = cur.undo_deltas.clone();

        self.current = parent_id;
        self.epoch = self.epoch.saturating_add(1);
        let (status, claimable) = self.evaluate_status_at(parent_id)?;
        let snapshot = self.nodes[parent_id.0]
            .board
            .to_snapshot_with_status(self.epoch, status, claimable);

        Ok(CommittedTransition {
            epoch: self.epoch,
            uci: "undo".to_owned(),
            san: "undo".to_owned(),
            deltas: undo_deltas,
            snapshot,
        })
    }

    /// Deterministically steps forward along `children[child_index]` (`0` = mainline).
    pub fn redo(
        &mut self,
        expected_epoch: u64,
        child_index: usize,
    ) -> Result<CommittedTransition, StudioError> {
        if expected_epoch != self.epoch {
            return Err(StudioError::StaleEpoch {
                expected: expected_epoch,
                actual: self.epoch,
            });
        }
        let child_id = self.nodes[self.current.0]
            .children
            .get(child_index)
            .copied()
            .filter(|&cid| self.nodes[cid.0].active)
            .ok_or(StudioError::InvalidVariationBranch(child_index))?;

        self.current = child_id;
        self.epoch = self.epoch.saturating_add(1);
        let (status, claimable) = self.evaluate_status_at(child_id)?;
        let child = &self.nodes[child_id.0];

        Ok(CommittedTransition {
            epoch: self.epoch,
            uci: child.uci.clone().unwrap_or_default(),
            san: child.san.clone().unwrap_or_default(),
            deltas: child.forward_deltas.clone(),
            snapshot: child
                .board
                .to_snapshot_with_status(self.epoch, status, claimable),
        })
    }

    /// Jumps directly to any active node in the variation tree (Position Time Machine).
    pub fn jump_to_node(
        &mut self,
        expected_epoch: u64,
        target: NodeId,
    ) -> Result<BoardSnapshot, StudioError> {
        if expected_epoch != self.epoch {
            return Err(StudioError::StaleEpoch {
                expected: expected_epoch,
                actual: self.epoch,
            });
        }
        if !self.nodes.get(target.0).is_some_and(|n| n.active) {
            return Err(StudioError::InvalidNodeId(target.0));
        }

        self.current = target;
        self.epoch = self.epoch.saturating_add(1);
        self.snapshot()
    }

    /// Promotes `target` to be the mainline (`children[0]`) branch of its parent node.
    pub fn promote_variation(
        &mut self,
        expected_epoch: u64,
        target: NodeId,
    ) -> Result<u64, StudioError> {
        if expected_epoch != self.epoch {
            return Err(StudioError::StaleEpoch {
                expected: expected_epoch,
                actual: self.epoch,
            });
        }
        let parent_id = self
            .node(target)?
            .parent
            .ok_or(StudioError::InvalidNodeId(target.0))?;
        let children = &mut self.nodes[parent_id.0].children;
        if let Some(pos) = children.iter().position(|&id| id == target) {
            children.remove(pos);
            children.insert(0, target);
        }
        self.epoch = self.epoch.saturating_add(1);
        Ok(self.epoch)
    }

    /// Deletes a variation branch rooted at `target` (cannot delete root node `0`).
    ///
    /// If `current` lies inside the deleted subtree, `current` moves safely to `target`'s parent.
    pub fn delete_variation(
        &mut self,
        expected_epoch: u64,
        target: NodeId,
    ) -> Result<u64, StudioError> {
        if expected_epoch != self.epoch {
            return Err(StudioError::StaleEpoch {
                expected: expected_epoch,
                actual: self.epoch,
            });
        }
        if target.0 == 0 {
            return Err(StudioError::InvalidNodeId(0));
        }
        let parent_id = self
            .node(target)?
            .parent
            .ok_or(StudioError::InvalidNodeId(target.0))?;

        let mut stack = vec![target];
        let mut current_deleted = false;
        while let Some(nid) = stack.pop() {
            if nid == self.current {
                current_deleted = true;
            }
            self.nodes[nid.0].active = false;
            let children = self.nodes[nid.0].children.clone();
            for cid in children {
                if self.nodes[cid.0].active {
                    stack.push(cid);
                }
            }
        }

        self.nodes[parent_id.0].children.retain(|&id| id != target);
        if current_deleted {
            self.current = parent_id;
        }
        self.epoch = self.epoch.saturating_add(1);
        Ok(self.epoch)
    }

    /// Returns the mainline SAN sequence from root following `children[0]`.
    pub fn mainline_san(&self) -> Vec<String> {
        let mut out = Vec::new();
        let mut cursor = NodeId(0);
        while let Some(&first_child) = self.nodes[cursor.0]
            .children
            .iter()
            .find(|&&cid| self.nodes[cid.0].active)
        {
            if let Some(san) = &self.nodes[first_child.0].san {
                out.push(san.clone());
            }
            cursor = first_child;
        }
        out
    }

    /// Returns the active path from root down to `self.current` (inclusive).
    pub fn path_to_current(&self) -> Vec<NodeId> {
        let mut path = Vec::new();
        let mut cursor = Some(self.current);
        while let Some(id) = cursor {
            path.push(id);
            cursor = self.nodes[id.0].parent;
        }
        path.reverse();
        path
    }

    /// Attaches or updates the PGN/study comment on `target` node.
    pub fn set_comment(
        &mut self,
        expected_epoch: u64,
        target: NodeId,
        comment: Option<String>,
    ) -> Result<u64, StudioError> {
        if expected_epoch != self.epoch {
            return Err(StudioError::StaleEpoch {
                expected: expected_epoch,
                actual: self.epoch,
            });
        }
        if !self.nodes.get(target.0).is_some_and(|n| n.active) {
            return Err(StudioError::InvalidNodeId(target.0));
        }
        self.nodes[target.0].comment = comment;
        self.epoch = self.epoch.saturating_add(1);
        Ok(self.epoch)
    }

    /// Appends `text` to `target`'s comment buffer in-place (`O(N)` amortized, avoiding quadratic copies).
    pub fn append_comment(
        &mut self,
        expected_epoch: u64,
        target: NodeId,
        text: &str,
    ) -> Result<u64, StudioError> {
        if expected_epoch != self.epoch {
            return Err(StudioError::StaleEpoch {
                expected: expected_epoch,
                actual: self.epoch,
            });
        }
        if !self.nodes.get(target.0).is_some_and(|n| n.active) {
            return Err(StudioError::InvalidNodeId(target.0));
        }
        if !text.is_empty() {
            match &mut self.nodes[target.0].comment {
                Some(existing) if !existing.is_empty() => {
                    existing.push(' ');
                    existing.push_str(text);
                }
                slot => {
                    *slot = Some(text.to_owned());
                }
            }
        }
        self.epoch = self.epoch.saturating_add(1);
        Ok(self.epoch)
    }

    /// Appends a Numeric Annotation Glyph (`$NAG`) to `target` node if not already present.
    pub fn add_nag(
        &mut self,
        expected_epoch: u64,
        target: NodeId,
        nag: u8,
    ) -> Result<u64, StudioError> {
        if expected_epoch != self.epoch {
            return Err(StudioError::StaleEpoch {
                expected: expected_epoch,
                actual: self.epoch,
            });
        }
        if !self.nodes.get(target.0).is_some_and(|n| n.active) {
            return Err(StudioError::InvalidNodeId(target.0));
        }
        let nags = &mut self.nodes[target.0].nags;
        if !nags.contains(&nag) {
            nags.push(nag);
        }
        self.epoch = self.epoch.saturating_add(1);
        Ok(self.epoch)
    }

    /// Replaces `target` node's Numeric Annotation Glyphs (`$NAG`), deduplicating in order.
    pub fn set_nags(
        &mut self,
        expected_epoch: u64,
        target: NodeId,
        nags: Vec<u8>,
    ) -> Result<u64, StudioError> {
        if expected_epoch != self.epoch {
            return Err(StudioError::StaleEpoch {
                expected: expected_epoch,
                actual: self.epoch,
            });
        }
        if !self.nodes.get(target.0).is_some_and(|n| n.active) {
            return Err(StudioError::InvalidNodeId(target.0));
        }
        let mut deduped = Vec::with_capacity(nags.len());
        for nag in nags {
            if !deduped.contains(&nag) {
                deduped.push(nag);
            }
        }
        self.nodes[target.0].nags = deduped;
        self.epoch = self.epoch.saturating_add(1);
        Ok(self.epoch)
    }

    fn evaluate_status_at(
        &self,
        node_id: NodeId,
    ) -> Result<(GameStatus, Option<DrawReason>), StudioError> {
        let board = &self.nodes[node_id.0].board;
        let legal = generate_legal_moves(board)?;
        if legal.is_empty() {
            if is_king_in_check(board, board.side_to_move()) {
                return Ok((
                    GameStatus::Checkmate {
                        winner: board.side_to_move().opponent(),
                    },
                    None,
                ));
            }
            return Ok((GameStatus::Stalemate, None));
        }

        if has_insufficient_material(board) {
            return Ok((GameStatus::Draw(DrawReason::InsufficientMaterial), None));
        }

        // Count repetitions along the active path from root to `node_id`
        let target_hash = self.nodes[node_id.0].repetition_hash;
        let mut rep_count = 0usize;
        let mut cursor = Some(node_id);
        while let Some(id) = cursor {
            if self.nodes[id.0].repetition_hash == target_hash {
                rep_count += 1;
            }
            cursor = self.nodes[id.0].parent;
        }

        if rep_count >= 5 {
            return Ok((GameStatus::Draw(DrawReason::FivefoldRepetition), None));
        }
        if board.halfmove_clock() >= 150 {
            return Ok((GameStatus::Draw(DrawReason::SeventyFiveMoveRule), None));
        }

        let claimable = if rep_count >= 3 {
            Some(DrawReason::ThreefoldRepetition)
        } else if board.halfmove_clock() >= 100 {
            Some(DrawReason::FiftyMoveRule)
        } else {
            None
        };

        Ok((GameStatus::Ongoing, claimable))
    }
}

/// Returns true if neither side can legally construct checkmate (`CHESS_RULES.md` §3.4).
///
/// Covers `K vs K`, `K+N vs K`, `K+B vs K`, and `K+B(s) vs K+B(s)` where all bishops
/// on the board occupy squares of the same color.
pub fn has_insufficient_material(board: &BoardState) -> bool {
    let pawns_or_heavy = board.pieces(Color::White, PieceKind::Pawn)
        | board.pieces(Color::Black, PieceKind::Pawn)
        | board.pieces(Color::White, PieceKind::Rook)
        | board.pieces(Color::Black, PieceKind::Rook)
        | board.pieces(Color::White, PieceKind::Queen)
        | board.pieces(Color::Black, PieceKind::Queen);
    if !pawns_or_heavy.is_empty() {
        return false;
    }

    let knights = board.pieces(Color::White, PieceKind::Knight)
        | board.pieces(Color::Black, PieceKind::Knight);
    let bishops = board.pieces(Color::White, PieceKind::Bishop)
        | board.pieces(Color::Black, PieceKind::Bishop);

    let knight_count = knights.count();
    let bishop_count = bishops.count();

    if knight_count == 0 && bishop_count == 0 {
        return true; // K vs K
    }
    if knight_count == 1 && bishop_count == 0 {
        return true; // K+N vs K
    }
    if knight_count == 0 {
        // K+B vs K, or all bishops on same square color
        let all_light = (bishops & Bitboard::DARK_SQUARES).is_empty();
        let all_dark = (bishops & Bitboard::LIGHT_SQUARES).is_empty();
        return all_light || all_dark;
    }

    false
}

/// Pure, non-mutating What-If preview execution from an existing [`GameSession`] (`ADR-0003`).
///
/// Takes `&GameSession` immutably, guaranteeing at compile time that `session` cannot be mutated.
pub fn preview_moves_from_session(
    session: &GameSession,
    moves: &[PreviewMoveIntent],
) -> Result<Vec<CommittedTransition>, StudioError> {
    let mut ephemeral = GameSession::from_board(session.board().clone())?;
    run_preview_sequence(&mut ephemeral, moves)
}

/// Pure, non-mutating What-If preview execution from any valid FEN string.
pub fn preview_moves_from_fen(
    base_fen: &str,
    moves: &[PreviewMoveIntent],
) -> Result<Vec<CommittedTransition>, StudioError> {
    let mut ephemeral = GameSession::from_fen(base_fen)?;
    run_preview_sequence(&mut ephemeral, moves)
}

fn run_preview_sequence(
    ephemeral: &mut GameSession,
    moves: &[PreviewMoveIntent],
) -> Result<Vec<CommittedTransition>, StudioError> {
    let mut transitions = Vec::with_capacity(moves.len());
    for m in moves {
        let transition = ephemeral.apply_move(MoveIntent {
            expected_epoch: ephemeral.epoch(),
            from: m.from,
            to: m.to,
            promotion: m.promotion,
        })?;
        transitions.push(transition);
    }
    Ok(transitions)
}

/// Computes the Polyglot / FIDE Article 9.2 repetition hash (`CHESS_RULES.md` §2).
///
/// Includes the en passant file key **only** when a legal en passant capture actually exists.
pub fn fide_repetition_hash(board: &BoardState) -> Result<u64, StudioError> {
    let mut hash = board.zobrist_hash();
    if let Some(ep_sq) = board.en_passant_target() {
        if !has_legal_en_passant(board)? {
            hash ^= zobrist::ep_file_key(ep_sq.file());
        }
    }
    Ok(hash)
}

fn compute_transition_deltas(
    board_before: &BoardState,
    mv: LegalMove,
) -> Result<(Vec<PieceDelta>, Vec<PieceDelta>), StudioError> {
    let moved = board_before
        .piece_at(mv.from)
        .ok_or(StudioError::SquareEmpty(mv.from))?;

    let mut forward = Vec::with_capacity(3);
    let mut undo = Vec::with_capacity(3);

    // 1. Capture (if any)
    if let Some(cap_sq) = mv.capture_square {
        let victim = board_before
            .piece_at(cap_sq)
            .ok_or(StudioError::SquareEmpty(cap_sq))?;
        if cap_sq == mv.to {
            forward.push(PieceDelta::Captured {
                piece_id: victim.piece_id,
                square: cap_sq,
                kind: victim.kind,
                color: victim.color,
            });
        } else {
            forward.push(PieceDelta::EnPassantCaptured {
                piece_id: victim.piece_id,
                pawn_square: cap_sq,
                color: victim.color,
            });
        }
        undo.push(PieceDelta::Restored {
            piece_id: victim.piece_id,
            square: cap_sq,
            kind: victim.kind,
            color: victim.color,
        });
    }

    // 2. Primary piece movement
    forward.push(PieceDelta::Moved {
        piece_id: moved.piece_id,
        from: mv.from,
        to: mv.to,
    });
    undo.push(PieceDelta::Moved {
        piece_id: moved.piece_id,
        from: mv.to,
        to: mv.from,
    });

    // 3. Promotion (if any)
    if let Some(promo_kind) = mv.promotion {
        forward.push(PieceDelta::Promoted {
            piece_id: moved.piece_id,
            square: mv.to,
            from_kind: mv.piece,
            to_kind: promo_kind,
        });
        undo.push(PieceDelta::Promoted {
            piece_id: moved.piece_id,
            square: mv.to,
            from_kind: promo_kind,
            to_kind: mv.piece,
        });
    }

    // 4. Castling rook movement (if any)
    if let Some(castle_side) = mv.castle {
        let (rf_idx, rt_idx) = castling_rook_squares(board_before.side_to_move(), castle_side);
        let rook_from = Square::from_index(rf_idx)?;
        let rook_to = Square::from_index(rt_idx)?;
        let rook = board_before
            .piece_at(rook_from)
            .ok_or(StudioError::SquareEmpty(rook_from))?;
        forward.push(PieceDelta::CastlingRookMoved {
            piece_id: rook.piece_id,
            from: rook_from,
            to: rook_to,
        });
        undo.push(PieceDelta::CastlingRookMoved {
            piece_id: rook.piece_id,
            from: rook_to,
            to: rook_from,
        });
    }

    // Reverse undo order so moving pieces vacate squares before restored captured piece returns
    undo.reverse();

    Ok((forward, undo))
}
