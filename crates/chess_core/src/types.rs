//! Core chess domain types, coordinates, piece identities, and error definitions.

use core::fmt;

/// Stable identity assigned to each piece across a game timeline.
///
/// Preserved across normal moves, castling, promotions (coupled with a
/// `Promoted` delta), and deterministic undo/redo.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, PartialOrd, Ord)]
pub struct PieceId(pub u8);

/// Player color.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
#[repr(u8)]
pub enum Color {
    /// White pieces (moves first, pawns advance toward rank 8).
    White = 0,
    /// Black pieces (pawns advance toward rank 1).
    Black = 1,
}

impl Color {
    /// Returns the opposing color.
    #[inline]
    pub const fn opponent(self) -> Self {
        match self {
            Self::White => Self::Black,
            Self::Black => Self::White,
        }
    }

    /// Returns the array index (`0` for White, `1` for Black).
    #[inline]
    pub const fn index(self) -> usize {
        self as usize
    }
}

/// Chess piece type.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
#[repr(u8)]
pub enum PieceKind {
    /// Pawn.
    Pawn = 0,
    /// Knight.
    Knight = 1,
    /// Bishop.
    Bishop = 2,
    /// Rook.
    Rook = 3,
    /// Queen.
    Queen = 4,
    /// King.
    King = 5,
}

impl PieceKind {
    /// All six piece kinds in canonical index order.
    pub const ALL: [Self; 6] = [
        Self::Pawn,
        Self::Knight,
        Self::Bishop,
        Self::Rook,
        Self::Queen,
        Self::King,
    ];

    /// Returns the canonical array index (`0..6`).
    #[inline]
    pub const fn index(self) -> usize {
        self as usize
    }

    /// Returns true if this piece kind is valid as a pawn promotion target.
    #[inline]
    pub const fn is_valid_promotion_target(self) -> bool {
        matches!(self, Self::Knight | Self::Bishop | Self::Rook | Self::Queen)
    }

    /// Returns the uppercase FEN character (`P`, `N`, `B`, `R`, `Q`, `K`),
    /// or lowercase for Black.
    #[inline]
    pub const fn fen_char(self, color: Color) -> char {
        let upper = match self {
            Self::Pawn => 'P',
            Self::Knight => 'N',
            Self::Bishop => 'B',
            Self::Rook => 'R',
            Self::Queen => 'Q',
            Self::King => 'K',
        };
        match color {
            Color::White => upper,
            Color::Black => upper.to_ascii_lowercase(),
        }
    }
}

/// Board square indexed `0..=63` (`a1 = 0`, `h1 = 7`, `a8 = 56`, `h8 = 63`).
#[derive(Clone, Copy, PartialEq, Eq, Hash, PartialOrd, Ord)]
pub struct Square(u8);

impl Square {
    /// Total squares on a standard chessboard.
    pub const COUNT: usize = 64;

    /// Constructs a `Square` from raw index `0..=63`.
    #[inline]
    pub const fn from_index(index: u8) -> Result<Self, StudioError> {
        if index < 64 {
            Ok(Self(index))
        } else {
            Err(StudioError::InvalidSquareIndex(index))
        }
    }

    /// Const-friendly constructor returning `None` if `index >= 64`.
    #[inline]
    pub const fn from_index_opt(index: u8) -> Option<Self> {
        if index < 64 {
            Some(Self(index))
        } else {
            None
        }
    }

    /// Constructs a `Square` from 0-based `file` (`0..=7`, `a..=h`) and `rank` (`0..=7`, `1..=8`).
    #[inline]
    pub const fn from_coords(file: u8, rank: u8) -> Result<Self, StudioError> {
        if file < 8 && rank < 8 {
            Ok(Self((rank << 3) | file))
        } else {
            Err(StudioError::InvalidCoordinates { file, rank })
        }
    }

    /// Parses a 2-character algebraic square such as `"e4"` or `"a1"`.
    pub fn from_algebraic(s: &str) -> Result<Self, StudioError> {
        let bytes = s.as_bytes();
        if bytes.len() != 2 {
            return Err(StudioError::InvalidAlgebraicSquare(s.to_owned()));
        }
        let file = bytes[0].wrapping_sub(b'a');
        let rank = bytes[1].wrapping_sub(b'1');
        Self::from_coords(file, rank).map_err(|_| StudioError::InvalidAlgebraicSquare(s.to_owned()))
    }

    /// Returns the raw index `0..=63`.
    #[inline]
    pub const fn index(self) -> u8 {
        self.0
    }

    /// Returns the 0-based file (`0 = a .. 7 = h`).
    #[inline]
    pub const fn file(self) -> u8 {
        self.0 & 7
    }

    /// Returns the 0-based rank (`0 = rank 1 .. 7 = rank 8`).
    #[inline]
    pub const fn rank(self) -> u8 {
        self.0 >> 3
    }

    /// Formats the square in algebraic notation (e.g. `"e4"`).
    pub fn to_algebraic(self) -> String {
        let file_char = char::from(b'a' + self.file());
        let rank_char = char::from(b'1' + self.rank());
        let mut out = String::with_capacity(2);
        out.push(file_char);
        out.push(rank_char);
        out
    }

    /// Returns true if this square is a light square (`h1` is light, `a1` is dark).
    #[inline]
    pub const fn is_light(self) -> bool {
        (self.file() + self.rank()) % 2 == 1
    }
}

impl fmt::Debug for Square {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "Square({})", self.to_algebraic())
    }
}

impl fmt::Display for Square {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(&self.to_algebraic())
    }
}

/// Bitflag representation of castling rights (`K`, `Q`, `k`, `q`).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Default)]
pub struct CastlingRights(u8);

impl CastlingRights {
    /// No castling rights remaining.
    pub const NONE: Self = Self(0);
    /// White kingside castling (`K`).
    pub const WHITE_KINGSIDE: u8 = 0b0001;
    /// White queenside castling (`Q`).
    pub const WHITE_QUEENSIDE: u8 = 0b0010;
    /// Black kingside castling (`k`).
    pub const BLACK_KINGSIDE: u8 = 0b0100;
    /// Black queenside castling (`q`).
    pub const BLACK_QUEENSIDE: u8 = 0b1000;
    /// All four castling rights active (`KQkq`).
    pub const ALL: Self = Self(0b1111);

    /// Constructs castling rights masked to the 4 valid bits.
    #[inline]
    pub const fn from_bits(bits: u8) -> Self {
        Self(bits & 0b1111)
    }

    /// Returns the raw 4-bit mask (`0..=15`).
    #[inline]
    pub const fn bits(self) -> u8 {
        self.0
    }

    /// Returns true if all specified flag bits are active.
    #[inline]
    pub const fn has(self, flag: u8) -> bool {
        (self.0 & flag) == flag
    }

    /// Returns a copy with the specified flag bits enabled.
    #[inline]
    pub const fn with(self, flag: u8) -> Self {
        Self(self.0 | (flag & 0b1111))
    }

    /// Returns a copy with the specified flag bits cleared.
    #[inline]
    pub const fn without(self, flag: u8) -> Self {
        Self(self.0 & !flag)
    }

    /// Formats castling rights as a FEN field (`"KQkq"` or `"-"`).
    pub fn to_fen_str(self) -> String {
        if self.0 == 0 {
            return "-".to_owned();
        }
        let mut s = String::with_capacity(4);
        if self.has(Self::WHITE_KINGSIDE) {
            s.push('K');
        }
        if self.has(Self::WHITE_QUEENSIDE) {
            s.push('Q');
        }
        if self.has(Self::BLACK_KINGSIDE) {
            s.push('k');
        }
        if self.has(Self::BLACK_QUEENSIDE) {
            s.push('q');
        }
        s
    }
}

/// Piece placed on a specific square with a persistent identity.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub struct PlacedPiece {
    /// Persistent identity within the game timeline.
    pub piece_id: PieceId,
    /// Current square occupied by this piece.
    pub square: Square,
    /// Piece owner color.
    pub color: Color,
    /// Piece type.
    pub kind: PieceKind,
}

/// Reason a game ended or can be claimed as a draw.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub enum DrawReason {
    /// Threefold repetition (claimable).
    ThreefoldRepetition,
    /// Fivefold repetition (automatic FIDE draw).
    FivefoldRepetition,
    /// Fifty-move rule (claimable).
    FiftyMoveRule,
    /// Seventy-five-move rule (automatic FIDE draw).
    SeventyFiveMoveRule,
    /// FIDE insufficient mating material (automatic draw).
    InsufficientMaterial,
}

/// Overall authoritative game termination state.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub enum GameStatus {
    /// Game is still active.
    Ongoing,
    /// Side to move is checkmated; `winner` won.
    Checkmate {
        /// Winning side.
        winner: Color,
    },
    /// Side to move has no legal moves and is not in check.
    Stalemate,
    /// Automatic draw under FIDE laws.
    Draw(DrawReason),
}

/// Exact piece delta emitted inside a committed transaction (`CHESS_RULES.md`).
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum PieceDelta {
    /// Piece moved from `from` to `to`.
    Moved {
        /// Persistent piece ID.
        piece_id: PieceId,
        /// Origin square.
        from: Square,
        /// Destination square.
        to: Square,
    },
    /// Piece on `square` was captured.
    Captured {
        /// Persistent ID of captured piece.
        piece_id: PieceId,
        /// Square where capture occurred.
        square: Square,
        /// Kind of captured piece.
        kind: PieceKind,
        /// Color of captured piece.
        color: Color,
    },
    /// Enemy pawn removed via en passant on `pawn_square` (distinct from `to`).
    EnPassantCaptured {
        /// Persistent ID of captured pawn.
        piece_id: PieceId,
        /// Actual square of the captured pawn.
        pawn_square: Square,
        /// Color of the captured pawn.
        color: Color,
    },
    /// Castling partner rook moved from `from` to `to`.
    CastlingRookMoved {
        /// Persistent ID of the castling rook.
        piece_id: PieceId,
        /// Rook origin square.
        from: Square,
        /// Rook destination square.
        to: Square,
    },
    /// Pawn promoted on `square`.
    Promoted {
        /// Persistent piece ID.
        piece_id: PieceId,
        /// Promotion square.
        square: Square,
        /// Original kind (`Pawn`).
        from_kind: PieceKind,
        /// Promoted kind (`Queen | Rook | Bishop | Knight`).
        to_kind: PieceKind,
    },
    /// Captured piece restored onto `square` during an undo transition.
    Restored {
        /// Persistent ID of the restored piece.
        piece_id: PieceId,
        /// Square where the piece reappears.
        square: Square,
        /// Kind of restored piece.
        kind: PieceKind,
        /// Color of restored piece.
        color: Color,
    },
}

/// Error type returned by all authoritative chess core operations.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum StudioError {
    /// Operation requested against an outdated state epoch.
    StaleEpoch {
        /// Epoch expected by the caller.
        expected: u64,
        /// Current authoritative epoch.
        actual: u64,
    },
    /// Raw square index outside `0..64`.
    InvalidSquareIndex(u8),
    /// Coordinates outside `file < 8, rank < 8`.
    InvalidCoordinates {
        /// Invalid file.
        file: u8,
        /// Invalid rank.
        rank: u8,
    },
    /// Invalid algebraic square string.
    InvalidAlgebraicSquare(String),
    /// Square already occupied when placing a piece.
    SquareOccupied(Square),
    /// Square unexpectedly empty.
    SquareEmpty(Square),
    /// Duplicate `PieceId` detected on the board.
    DuplicatePieceId(PieceId),
    /// Board invariant violation (mailbox/bitboard mismatch, missing king, etc.).
    BoardInvariantViolation(&'static str),
    /// Piece ID space exhausted (exceeded 255 distinct pieces).
    PieceIdExhausted,
    /// Invalid promotion target piece kind (only Q/R/B/N allowed).
    InvalidPromotionTarget(PieceKind),
    /// Illegal pawn move attempted.
    IllegalPawnMove {
        /// Origin square.
        from: Square,
        /// Destination square.
        to: Square,
        /// Requested promotion kind.
        promotion: Option<PieceKind>,
    },
    /// Invalid FEN string.
    InvalidFen(String),
    /// Illegal chess move attempted.
    IllegalMove {
        /// Origin square.
        from: Square,
        /// Destination square.
        to: Square,
        /// Requested promotion kind.
        promotion: Option<PieceKind>,
    },
    /// Cannot apply a move after the game has ended.
    GameAlreadyOver(GameStatus),
    /// Cannot undo when already at the root node.
    CannotUndoAtRoot,
    /// Requested redo child index or variation branch does not exist.
    InvalidVariationBranch(usize),
    /// Referenced variation tree node ID is invalid or deleted.
    InvalidNodeId(usize),
    /// Invalid Standard Algebraic Notation (SAN) move token.
    InvalidSan(String),
    /// Ambiguous SAN move token matching multiple legal moves.
    AmbiguousSan(String),
    /// Malformed PGN input.
    InvalidPgn {
        /// 1-based line number where parsing failed.
        line: usize,
        /// 1-based column number where parsing failed.
        col: usize,
        /// Diagnostic message.
        message: String,
    },
    /// Untrusted PGN exceeded safety limits (`SECURITY.md`, `CHESS_RULES.md` §4.3).
    PgnLimitExceeded(&'static str),
    /// Feature scheduled for an upcoming subphase.
    NotYetImplemented(&'static str),
}
