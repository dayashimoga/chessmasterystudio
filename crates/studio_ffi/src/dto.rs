//! Typed serializable Data Transfer Objects (DTOs) crossing the Rust ↔ Flutter boundary.

#![forbid(unsafe_code)]

use chess_core::{
    apply_legal_move, format_san, parse_fen, BoardSnapshot, BoardState, CastlingRights, Color,
    CommittedTransition, DrawReason, GameStatus, LegalMove, MoveIntent, PieceDelta, PieceKind,
    PlacedPiece, PreviewMoveIntent, Square, StudioError,
};
use serde::{Deserialize, Serialize};

/// Uniform JSON response envelope returned across C-ABI and WASM boundaries.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct BridgeEnvelope<T> {
    /// True when the operation succeeded and `data` is populated.
    pub ok: bool,
    /// Success payload.
    pub data: Option<T>,
    /// Structured error payload on failure.
    pub error: Option<BridgeErrorDto>,
}

impl<T> BridgeEnvelope<T> {
    /// Constructs a success envelope.
    pub fn success(data: T) -> Self {
        Self {
            ok: true,
            data: Some(data),
            error: None,
        }
    }

    /// Constructs an error envelope from `StudioError`.
    pub fn err(error: BridgeErrorDto) -> Self {
        Self {
            ok: false,
            data: None,
            error: Some(error),
        }
    }
}

/// Structured error returned across the FFI/WASM boundary.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct BridgeErrorDto {
    /// Machine-readable error code (e.g. `"StaleEpoch"`, `"IllegalMove"`).
    pub code: String,
    /// Human-readable error detail.
    pub message: String,
}

impl BridgeErrorDto {
    /// Maps a [`StudioError`] into a structured [`BridgeErrorDto`].
    pub fn from_studio(err: &StudioError) -> Self {
        let code = match err {
            StudioError::StaleEpoch { .. } => "StaleEpoch",
            StudioError::InvalidSquareIndex(_) => "InvalidSquareIndex",
            StudioError::InvalidCoordinates { .. } => "InvalidCoordinates",
            StudioError::InvalidAlgebraicSquare(_) => "InvalidAlgebraicSquare",
            StudioError::SquareOccupied(_) => "SquareOccupied",
            StudioError::SquareEmpty(_) => "SquareEmpty",
            StudioError::DuplicatePieceId(_) => "DuplicatePieceId",
            StudioError::BoardInvariantViolation(_) => "BoardInvariantViolation",
            StudioError::PieceIdExhausted => "PieceIdExhausted",
            StudioError::InvalidPromotionTarget(_) => "InvalidPromotionTarget",
            StudioError::IllegalPawnMove { .. } => "IllegalPawnMove",
            StudioError::InvalidFen(_) => "InvalidFen",
            StudioError::IllegalMove { .. } => "IllegalMove",
            StudioError::GameAlreadyOver(_) => "GameAlreadyOver",
            StudioError::CannotUndoAtRoot => "CannotUndoAtRoot",
            StudioError::InvalidVariationBranch(_) => "InvalidVariationBranch",
            StudioError::InvalidNodeId(_) => "InvalidNodeId",
            StudioError::InvalidSan(_) => "InvalidSan",
            StudioError::AmbiguousSan(_) => "AmbiguousSan",
            StudioError::InvalidPgn { .. } => "InvalidPgn",
            StudioError::PgnLimitExceeded(_) => "PgnLimitExceeded",
            StudioError::NotYetImplemented(_) => "NotYetImplemented",
        };
        Self {
            code: code.to_owned(),
            message: format!("{err:?}"),
        }
    }

    /// Constructs an internal/bridge-level error.
    pub fn bridge(code: &str, message: impl Into<String>) -> Self {
        Self {
            code: code.to_owned(),
            message: message.into(),
        }
    }
}

/// Payload returned when creating a new `GameSession`.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct SessionCreatedDto {
    /// Assigned Rust session handle ID.
    pub session_id: u64,
    /// Initial board snapshot (`epoch = 0`).
    pub snapshot: BoardSnapshotDto,
    /// Legal moves at the initial position.
    pub legal_moves: Vec<LegalMoveDto>,
}

/// Placed piece DTO with stable identity.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct PlacedPieceDto {
    /// Persistent piece identity across moves/undo.
    pub piece_id: u8,
    /// Algebraic square (e.g. `"e4"`).
    pub square: String,
    /// Square index (`0..63`, `a1 = 0`).
    pub square_index: u8,
    /// `"white"` or `"black"`.
    pub color: String,
    /// `"pawn" | "knight" | "bishop" | "rook" | "queen" | "king"`.
    pub kind: String,
}

impl From<&PlacedPiece> for PlacedPieceDto {
    fn from(p: &PlacedPiece) -> Self {
        Self {
            piece_id: p.piece_id.0,
            square: p.square.to_algebraic(),
            square_index: p.square.index(),
            color: color_str(p.color).to_owned(),
            kind: piece_str(p.kind).to_owned(),
        }
    }
}

/// Immutable authoritative board snapshot DTO.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct BoardSnapshotDto {
    /// Monotonic transaction epoch.
    pub epoch: u64,
    /// Active pieces on the board.
    pub pieces: Vec<PlacedPieceDto>,
    /// `"white"` or `"black"`.
    pub side_to_move: String,
    /// FEN castling string (`"KQkq"` or `"-"`).
    pub castling_rights: String,
    /// Active en passant target square (`"e3"`), if any.
    pub en_passant_target: Option<String>,
    /// Half-move clock.
    pub halfmove_clock: u16,
    /// Full-move number.
    pub fullmove_number: u32,
    /// Zobrist position hash formatted as decimal string (exact 64-bit safe in JS/Web!).
    pub zobrist_hash: String,
    /// Canonical 6-field FEN.
    pub fen: String,
    /// True if side to move is in check.
    pub in_check: bool,
    /// Checking squares in algebraic notation.
    pub checking_squares: Vec<String>,
    /// `"ongoing" | "checkmate" | "stalemate" | "draw"`.
    pub game_status: String,
    /// Winner (`"white"` / `"black"`) if checkmate.
    pub winner: Option<String>,
    /// Draw reason if automatic draw or claimable draw.
    pub draw_reason: Option<String>,
    /// Claimable draw reason (`ThreefoldRepetition` / `FiftyMoveRule`), if any.
    pub claimable_draw: Option<String>,
}

impl From<&BoardSnapshot> for BoardSnapshotDto {
    fn from(s: &BoardSnapshot) -> Self {
        let (game_status, winner, draw_reason) = match s.game_status {
            GameStatus::Ongoing => ("ongoing", None, None),
            GameStatus::Checkmate { winner } => {
                ("checkmate", Some(color_str(winner).to_owned()), None)
            }
            GameStatus::Stalemate => ("stalemate", None, None),
            GameStatus::Draw(r) => ("draw", None, Some(draw_reason_str(r).to_owned())),
        };
        Self {
            epoch: s.epoch,
            pieces: s.pieces.iter().map(PlacedPieceDto::from).collect(),
            side_to_move: color_str(s.side_to_move).to_owned(),
            castling_rights: castling_str(s.castling_rights),
            en_passant_target: s.en_passant_target.map(Square::to_algebraic),
            halfmove_clock: s.halfmove_clock,
            fullmove_number: s.fullmove_number,
            zobrist_hash: s.zobrist_hash.to_string(),
            fen: s.fen.clone(),
            in_check: s.in_check,
            checking_squares: s
                .checking_squares
                .iter()
                .map(|sq| sq.to_algebraic())
                .collect(),
            game_status: game_status.to_owned(),
            winner,
            draw_reason,
            claimable_draw: s.claimable_draw.map(|r| draw_reason_str(r).to_owned()),
        }
    }
}

/// Incoming move intent from Dart UI.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct MoveIntentDto {
    /// Expected monotonic epoch.
    pub expected_epoch: u64,
    /// Origin algebraic square (e.g. `"e2"`).
    pub from: String,
    /// Destination algebraic square (e.g. `"e4"`).
    pub to: String,
    /// Optional promotion kind (`"queen" | "rook" | "bishop" | "knight"`).
    pub promotion: Option<String>,
}

impl MoveIntentDto {
    /// Converts DTO into authoritative [`MoveIntent`].
    pub fn try_into_core(&self) -> Result<MoveIntent, StudioError> {
        let from = Square::from_algebraic(&self.from)?;
        let to = Square::from_algebraic(&self.to)?;
        let promotion = match &self.promotion {
            Some(p) => Some(parse_piece_kind(p)?),
            None => None,
        };
        Ok(MoveIntent {
            expected_epoch: self.expected_epoch,
            from,
            to,
            promotion,
        })
    }
}

/// Incoming isolated preview move intent.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct PreviewMoveIntentDto {
    /// Origin algebraic square.
    pub from: String,
    /// Destination algebraic square.
    pub to: String,
    /// Optional promotion kind.
    pub promotion: Option<String>,
}

impl PreviewMoveIntentDto {
    /// Converts DTO into [`PreviewMoveIntent`].
    pub fn try_into_core(&self) -> Result<PreviewMoveIntent, StudioError> {
        let from = Square::from_algebraic(&self.from)?;
        let to = Square::from_algebraic(&self.to)?;
        let promotion = match &self.promotion {
            Some(p) => Some(parse_piece_kind(p)?),
            None => None,
        };
        Ok(PreviewMoveIntent {
            from,
            to,
            promotion,
        })
    }
}

/// Request payload for `preview_from_fen`.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct PreviewFromFenRequestDto {
    /// Base FEN string.
    pub base_fen: String,
    /// Hypothetical move sequence.
    pub moves: Vec<PreviewMoveIntentDto>,
}

/// Exact piece delta emitted by a committed transition.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
#[serde(tag = "type")]
pub enum PieceDeltaDto {
    /// Piece moved from `from` to `to`.
    Moved {
        /// Persistent piece ID.
        piece_id: u8,
        /// Origin algebraic square.
        from: String,
        /// Destination algebraic square.
        to: String,
    },
    /// Piece captured on `square`.
    Captured {
        /// Captured piece ID.
        piece_id: u8,
        /// Square of capture.
        square: String,
        /// Kind of captured piece.
        kind: String,
        /// Color of captured piece.
        color: String,
    },
    /// En passant pawn removed from `pawn_square`.
    EnPassantCaptured {
        /// Captured pawn ID.
        piece_id: u8,
        /// Square of captured pawn.
        pawn_square: String,
        /// Color of captured pawn.
        color: String,
    },
    /// Castling rook moved from `from` to `to`.
    CastlingRookMoved {
        /// Rook piece ID.
        piece_id: u8,
        /// Origin square.
        from: String,
        /// Destination square.
        to: String,
    },
    /// Pawn promoted or demoted on `square`.
    Promoted {
        /// Piece ID.
        piece_id: u8,
        /// Square where promotion occurred.
        square: String,
        /// Prior piece kind.
        from_kind: String,
        /// New piece kind.
        to_kind: String,
    },
    /// Captured piece restored on `square` during undo.
    Restored {
        /// Restored piece ID.
        piece_id: u8,
        /// Destination square.
        square: String,
        /// Kind of restored piece.
        kind: String,
        /// Color of restored piece.
        color: String,
    },
}

impl From<&PieceDelta> for PieceDeltaDto {
    fn from(d: &PieceDelta) -> Self {
        match d {
            PieceDelta::Moved { piece_id, from, to } => Self::Moved {
                piece_id: piece_id.0,
                from: from.to_algebraic(),
                to: to.to_algebraic(),
            },
            PieceDelta::Captured {
                piece_id,
                square,
                kind,
                color,
            } => Self::Captured {
                piece_id: piece_id.0,
                square: square.to_algebraic(),
                kind: piece_str(*kind).to_owned(),
                color: color_str(*color).to_owned(),
            },
            PieceDelta::EnPassantCaptured {
                piece_id,
                pawn_square,
                color,
            } => Self::EnPassantCaptured {
                piece_id: piece_id.0,
                pawn_square: pawn_square.to_algebraic(),
                color: color_str(*color).to_owned(),
            },
            PieceDelta::CastlingRookMoved { piece_id, from, to } => Self::CastlingRookMoved {
                piece_id: piece_id.0,
                from: from.to_algebraic(),
                to: to.to_algebraic(),
            },
            PieceDelta::Promoted {
                piece_id,
                square,
                from_kind,
                to_kind,
            } => Self::Promoted {
                piece_id: piece_id.0,
                square: square.to_algebraic(),
                from_kind: piece_str(*from_kind).to_owned(),
                to_kind: piece_str(*to_kind).to_owned(),
            },
            PieceDelta::Restored {
                piece_id,
                square,
                kind,
                color,
            } => Self::Restored {
                piece_id: piece_id.0,
                square: square.to_algebraic(),
                kind: piece_str(*kind).to_owned(),
                color: color_str(*color).to_owned(),
            },
        }
    }
}

/// Committed transition result returned to Flutter UI.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct CommittedTransitionDto {
    /// New monotonic epoch.
    pub epoch: u64,
    /// UCI notation (`"e2e4"` / `"undo"`).
    pub uci: String,
    /// SAN notation (`"e4"` / `"undo"`).
    pub san: String,
    /// Exact deltas to animate.
    pub deltas: Vec<PieceDeltaDto>,
    /// Authoritative snapshot after transition.
    pub snapshot: BoardSnapshotDto,
    /// Legal moves at the new snapshot (empty if terminal).
    pub legal_moves: Vec<LegalMoveDto>,
}

impl CommittedTransitionDto {
    /// Builds a [`CommittedTransitionDto`] from a [`CommittedTransition`] and legal moves.
    pub fn from_core(t: &CommittedTransition, legal: &[LegalMove]) -> Self {
        Self {
            epoch: t.epoch,
            uci: t.uci.clone(),
            san: t.san.clone(),
            deltas: t.deltas.iter().map(PieceDeltaDto::from).collect(),
            snapshot: BoardSnapshotDto::from(&t.snapshot),
            legal_moves: LegalMoveDto::vec_from_fen(&t.snapshot.fen, legal),
        }
    }
}

/// Legal move DTO exposed for UI legal-target highlighting (zero rule checks in Dart).
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct LegalMoveDto {
    /// Origin square.
    pub from: String,
    /// Destination square.
    pub to: String,
    /// UCI move string.
    pub uci: String,
    /// Canonical FIDE Standard Algebraic Notation computed by `chess_core::format_san`.
    #[serde(default)]
    pub san: Option<String>,
    /// Moving piece kind.
    pub piece: String,
    /// Promotion kind if this move is a promotion.
    pub promotion: Option<String>,
    /// True if move is a capture (including en passant).
    pub is_capture: bool,
    /// True if move is castling.
    pub is_castle: bool,
}

impl LegalMoveDto {
    /// Converts `legal` moves on `board` into DTOs carrying authoritative FIDE SAN strings.
    pub fn vec_from_board(board: &BoardState, legal: &[LegalMove]) -> Vec<Self> {
        legal
            .iter()
            .map(|mv| {
                let mut next = board.clone();
                let san = apply_legal_move(&mut next, *mv)
                    .ok()
                    .and_then(|_| format_san(board, *mv, &next, legal).ok());
                Self {
                    from: mv.from.to_algebraic(),
                    to: mv.to.to_algebraic(),
                    uci: mv.to_uci(),
                    san,
                    piece: piece_str(mv.piece).to_owned(),
                    promotion: mv.promotion.map(|p| piece_str(p).to_owned()),
                    is_capture: mv.capture_square.is_some(),
                    is_castle: mv.castle.is_some(),
                }
            })
            .collect()
    }

    /// Converts `legal` moves at `fen` into DTOs carrying authoritative FIDE SAN strings.
    pub fn vec_from_fen(fen: &str, legal: &[LegalMove]) -> Vec<Self> {
        if legal.is_empty() {
            return Vec::new();
        }
        match parse_fen(fen) {
            Ok(board) => Self::vec_from_board(&board, legal),
            Err(_) => legal.iter().map(Self::from).collect(),
        }
    }
}

impl From<&LegalMove> for LegalMoveDto {
    fn from(m: &LegalMove) -> Self {
        Self {
            from: m.from.to_algebraic(),
            to: m.to.to_algebraic(),
            uci: m.to_uci(),
            san: None,
            piece: piece_str(m.piece).to_owned(),
            promotion: m.promotion.map(|p| piece_str(p).to_owned()),
            is_capture: m.capture_square.is_some(),
            is_castle: m.castle.is_some(),
        }
    }
}

/// Summary DTO returned when parsing a PGN into a new live session.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct PgnSessionCreatedDto {
    /// Assigned session handle ID.
    pub session_id: u64,
    /// PGN result marker (`"1-0"`, `"0-1"`, `"1/2-1/2"`, `"*"`).
    pub result: String,
    /// Parsed PGN tag pairs.
    pub headers: Vec<(String, String)>,
    /// Mainline SAN moves.
    pub mainline_san: Vec<String>,
    /// Initial (root) snapshot (`epoch`).
    pub snapshot: BoardSnapshotDto,
    /// Legal moves at root.
    pub legal_moves: Vec<LegalMoveDto>,
}

/// Single active node in the session's branching variation tree.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct VariationNodeDto {
    /// Stable node identifier inside the current session.
    pub id: usize,
    /// Parent node ID (`None` at root).
    pub parent_id: Option<usize>,
    /// Active ordered child node IDs (`children_ids[0]` is mainline continuation).
    pub children_ids: Vec<usize>,
    /// Ply distance from root (`0` at root).
    pub ply: usize,
    /// SAN string of the incoming move (`None` at root).
    pub san: Option<String>,
    /// UCI string of the incoming move (`None` at root).
    pub uci: Option<String>,
    /// Authoritative FEN at this node.
    pub fen: String,
    /// Side to move at this node.
    pub side_to_move: String,
    /// Optional study/PGN comment attached to this node.
    pub comment: Option<String>,
    /// Numeric Annotation Glyphs (`$1`..`$255`).
    pub nags: Vec<u8>,
}

/// Complete serialized active variation tree for `GameSession`.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct VariationTreeDto {
    /// Authoritative session epoch matching this tree snapshot.
    pub epoch: u64,
    /// Root node ID (`0`).
    pub root_id: usize,
    /// Currently active cursor node ID.
    pub current_node_id: usize,
    /// Ordered node IDs from root down to `current_node_id`.
    pub active_path_ids: Vec<usize>,
    /// All active variation nodes in preorder traversal.
    pub nodes: Vec<VariationNodeDto>,
}

/// Synchronized session snapshot + legal moves + variation tree returned after tree mutations.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct SessionTreeSnapshotDto {
    /// Authoritative board snapshot.
    pub snapshot: BoardSnapshotDto,
    /// Legal moves at `snapshot`.
    pub legal_moves: Vec<LegalMoveDto>,
    /// Updated variation tree.
    pub tree: VariationTreeDto,
}

fn color_str(c: Color) -> &'static str {
    match c {
        Color::White => "white",
        Color::Black => "black",
    }
}

fn piece_str(k: PieceKind) -> &'static str {
    match k {
        PieceKind::Pawn => "pawn",
        PieceKind::Knight => "knight",
        PieceKind::Bishop => "bishop",
        PieceKind::Rook => "rook",
        PieceKind::Queen => "queen",
        PieceKind::King => "king",
    }
}

fn draw_reason_str(r: DrawReason) -> &'static str {
    match r {
        DrawReason::ThreefoldRepetition => "threefold_repetition",
        DrawReason::FivefoldRepetition => "fivefold_repetition",
        DrawReason::FiftyMoveRule => "fifty_move_rule",
        DrawReason::SeventyFiveMoveRule => "seventy_five_move_rule",
        DrawReason::InsufficientMaterial => "insufficient_material",
    }
}

fn castling_str(c: CastlingRights) -> String {
    c.to_fen_str()
}

fn parse_piece_kind(s: &str) -> Result<PieceKind, StudioError> {
    match s.to_ascii_lowercase().as_str() {
        "queen" | "q" => Ok(PieceKind::Queen),
        "rook" | "r" => Ok(PieceKind::Rook),
        "bishop" | "b" => Ok(PieceKind::Bishop),
        "knight" | "n" => Ok(PieceKind::Knight),
        "king" | "k" => Ok(PieceKind::King),
        "pawn" | "p" => Ok(PieceKind::Pawn),
        other => Err(StudioError::InvalidSan(format!(
            "invalid piece kind '{other}'"
        ))),
    }
}
