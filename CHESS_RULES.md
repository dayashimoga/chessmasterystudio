# Chess Rules & Authoritative Core Specification (`CHESS_RULES.md`)

**Document Status:** Baseline v0.1 (Stage 0, Phase 0.1, Subphase 0.2)  
**Authoritative Implementation Target:** `crates/chess_core` (Rust)  
**Compliance Standard:** FIDE Laws of Chess (Standard Chess) + Strict Transaction Semantics  

---

## 1. Non-Negotiable Invariants

1. **Single Authoritative Engine:** `crates/chess_core` is the *only* code permitted to compute legal moves, validate moves, parse/format FEN/SAN/PGN, or determine game termination/draws.
2. **Transaction-Only State Mutation:** Every move executes through `apply_move(session, MoveIntent) -> Result<CommittedTransition, StudioError>`. The UI and renderer never calculate piece side-effects (captures, en passant removal, castling rook hops, promotions).
3. **Stable Piece Identities (`PieceId`):** Every piece on the board carries a persistent `u8` / `PieceId` across normal moves, castling, and undo/redo; promotions preserve or deterministically transition identity via explicit `PieceDelta::Promoted` so animation state never guesses or teleports pieces.
4. **Isolated Preview Layer:** Hypothetical exploration (`preview_moves(base_fen, &[MoveIntent])`) operates on ephemeral cloned states and never alters `GameSession` epoch or history.

---

## 2. Core Data Contracts (Rust ↔ Flutter Boundary)

```rust
pub struct PieceId(pub u8); // Stable within a game timeline

pub enum Color { White, Black }
pub enum PieceKind { Pawn, Knight, Bishop, Rook, Queen, King }

pub struct MoveIntent {
    pub expected_epoch: u64,
    pub from: Square,            // 0..=63 (a1=0 .. h8=63)
    pub to: Square,
    pub promotion: Option<PieceKind>, // Queen, Rook, Bishop, Knight only
}

pub enum PieceDelta {
    Moved { piece_id: PieceId, from: Square, to: Square },
    Captured { piece_id: PieceId, square: Square, kind: PieceKind, color: Color },
    EnPassantCaptured { piece_id: PieceId, pawn_square: Square, color: Color },
    CastlingRookMoved { piece_id: PieceId, from: Square, to: Square },
    Promoted { piece_id: PieceId, square: Square, from_kind: PieceKind, to_kind: PieceKind },
}

pub struct CommittedTransition {
    pub epoch: u64,
    pub uci: String,             // e.g. "e2e4", "e7e8q"
    pub san: String,             // e.g. "e4", "O-O", "exd8=Q+"
    pub deltas: Vec<PieceDelta>,
    pub snapshot: BoardSnapshot,
}
```

### Required `BoardSnapshot` Fields
- `epoch: u64`
- `pieces: Vec<PlacedPiece>` (`piece_id`, `square`, `color`, `kind`)
- `side_to_move: Color`
- `castling_rights: CastlingRights` (`WK`, `WQ`, `BK`, `BQ`)
- `en_passant_target: Option<Square>` (the *skip-over* square, e.g. `e3` after `1. e4`, or `None`)
- `halfmove_clock: u16` (50-move rule counter; resets on pawn push or capture)
- `fullmove_number: u32` (starts at `1`, increments after Black's move)
- `zobrist_hash: u64` (includes side to move, castling rights, and *only* legal en passant file if an EP capture is actually pseudo-legally/legally possible per Polyglot/FIDE equivalence—explicitly documented in Stage 1)
- `fen: String`
- `in_check: bool`
- `checking_squares: Vec<Square>`
- `game_status: GameStatus` (`Ongoing`, `Checkmate { winner }`, `Stalemate`, `Draw(DrawReason)`)
- `claimable_draw: Option<DrawReason>` (`ThreefoldRepetition`, `FiftyMoveRule`)

---

## 3. Complete FIDE Rules & Edge-Case Matrix

### 3.1 Dedicated Pawn Mechanics Specification
Pawn logic receives a dedicated module (`crates/chess_core/src/pawn.rs`) and 100% branch test coverage:
1. **Directionality:** White moves `+rank` (`rank 1 -> 7`, index `1..=6` where `0` is rank 1); Black moves `-rank` (`rank 6 -> 0`).
2. **Single Advance:** Forward 1 square must be empty. If destination is the promotion rank (`rank 8` for White, `rank 1` for Black), `promotion` **must** be `Some(Q|R|B|N)` and **cannot** be `None` or `King`/`Pawn`.
3. **Initial Double Advance:** Permitted **only** from starting rank (`rank 2` for White, `rank 7` for Black). **Both** intermediate and destination squares must be empty. Sets `en_passant_target` to the intermediate square.
4. **Diagonal Captures:** Forward-left and forward-right (no wrap-around across files `a`↔`h`). Target square must hold an enemy piece (not friendly, not empty unless valid en passant). If destination is promotion rank, promotion is mandatory (`Q|R|B|N`).
5. **En Passant (EP) — Critical Edge Cases:**
   - Valid **only** on the immediately following half-move when `en_passant_target` is `Some(sq)` and capturing pawn sits on the adjacent file on rank 5 (White) or rank 4 (Black).
   - Removes the enemy pawn on `(target_file, capturing_pawn_rank)`, **not** on `en_passant_target`.
   - **Horizontal Pin Edge Case (Classic Bug Trap):** Even when the capturing pawn is *not* pinned vertically or diagonally before the move, removing *both* pawns from the 5th/4th rank can expose the friendly King on that same rank to an enemy Rook or Queen! Legality checking **must** test king safety *after* removing both the moving pawn and the captured EP pawn from the rank occupancy bitboard.
   - **Discovered Check via EP:** Capturing en passant vacates two squares and can deliver discovered check (recorded with `+` or `#` in SAN).
   - **Double-Pinned EP:** Moving pawn pinned diagonally cannot capture off-ray even via EP.
6. **Promotion:** Moving onto the 8th/1st rank without specifying `Q/R/B/N` (or specifying `Pawn`/`King`) is rejected as `IllegalMove`. Promotion resets `halfmove_clock` to `0`.

### 3.2 Castling Rules & Edge Cases
- Permitted only if:
  1. Corresponding castling right (`WK`, `WQ`, `BK`, `BQ`) is active (neither King nor that Rook has ever moved, nor has that Rook been captured).
  2. All squares strictly between King and Rook are empty (`f1,g1` / `b1,c1,d1` for White; `f8,g8` / `b8,c8,d8` for Black).
  3. King is **not** currently in check.
  4. King does **not** pass through a square attacked by any enemy piece (`f1`/`d1`, `f8`/`d8`).
  5. King does **not** land on a square attacked by any enemy piece (`g1`/`c1`, `g8`/`c8`).
  - *Note:* For Queenside castling (`O-O-O`), `b1`/`b8` **may** be attacked (only the Rook passes over `b1`/`b8`, not the King), and the Rook itself on `a1`/`a8` may be attacked!
- **Castling Rights Revocation:** Moving the King revokes both rights for that color; moving or **capturing** a Rook on its home square (`a1`, `h1`, `a8`, `h8`) immediately revokes that specific right.

### 3.3 Pins, Checks & King Safety
- **Absolute Pins:** A piece pinned to its own King along a rank, file, or diagonal may move *only* along that pin ray (including capturing the pinning slider).
- **Double Check:** When two enemy pieces simultaneously give check (e.g., discovered check + mover), **only** legal King moves exist (no captures of a single checker or interpositions).
- **King Captures & Opposition:** King may never move onto any square attacked by an enemy piece (including squares defended by enemy pawns, knights, or enemy King, and sliding rays *behind* the King's current square!).

### 3.4 Game Termination & FIDE Draw Conditions
| Condition | Rule | Status Behavior |
|-----------|------|-----------------|
| **Checkmate** | Side to move is in check and has 0 legal moves | Automatic terminal `Checkmate { winner }` |
| **Stalemate** | Side to move is NOT in check and has 0 legal moves | Automatic terminal `Stalemate` |
| **Insufficient Material** | Exact FIDE dead-position check: `K vs K`, `K+N vs K`, `K+B vs K`, `K+B vs K+B` (same-color bishops only). *(Note: `K+N vs K+N`, `K+B vs K+N`, `K+2N vs K` are NOT automatic FIDE draws because mate is legally constructible, though dead-position heuristics stay strict to FIDE)* | Automatic terminal `Draw(InsufficientMaterial)` |
| **Threefold Repetition** | Identical position (pieces, side to move, castling rights, **effective** EP availability) occurs 3 times | Sets `claimable_draw = Some(ThreefoldRepetition)` |
| **Fivefold Repetition** | Identical position occurs 5 times (FIDE Article 9.6.1) | Automatic terminal `Draw(FivefoldRepetition)` |
| **50-Move Rule** | `halfmove_clock >= 100` (50 full moves per side without pawn move or capture) | Sets `claimable_draw = Some(FiftyMoveRule)` |
| **75-Move Rule** | `halfmove_clock >= 150` (FIDE Article 9.6.2, unless last move is checkmate!) | Automatic terminal `Draw(SeventyFiveMoveRule)` |

---

## 4. FEN, SAN & PGN Standards + DoS Guardrails

### 4.1 FEN (Forsyth–Edwards Notation)
- Must strictly validate all 6 space-delimited fields: piece placement (8 ranks summing to 8 files each, both Kings present exactly once, no pawns on rank 1 or 8), active color (`w`/`b`), castling (`-` or subset of `KQkq` consistent with King/Rook placement or valid FEN semantics), EP target (`-` or valid rank 3/6 square with compatible pawn geometry), halfmove (`>= 0`), fullmove (`>= 1`).
- Position Editor uses `chess_core::validate_fen` before accepting custom setups.

### 4.2 SAN (Standard Algebraic Notation)
- Formatting follows FIDE/PGN specification:
  - Castling: `O-O`, `O-O-O`
  - Piece letter: `N`, `B`, `R`, `Q`, `K` (omitted for pawns)
  - Minimal disambiguation: file first (`Rad1`), else rank (`R1a3`), else both (`Qh4e1`)
  - Capture marker: `x` (pawn captures include origin file, e.g. `exd5`)
  - Promotion: `=Q`, `=R`, `=B`, `=N`
  - Suffix: `+` for check, `#` for checkmate
- Parser accepts optional check/mate symbols cleanly while validating exact disambiguation and uniqueness.

### 4.3 PGN & Variation Trees + Security Limits
- Supports standard 7-tag roster (`Event`, `Site`, `Date`, `Round`, `White`, `Black`, `Result`) + arbitrary headers (`FEN`, `SetUp`, `ECO`, `Opening`, etc.), recursive RAV variations `( ... )`, `{comments}`, `; line comments`, and `$NAG` codes.
- **Untrusted Input Guardrails:**
  - Max PGN single-game byte size: `2 MB` (streaming split for multi-game databases).
  - Max RAV variation nesting depth: `32` levels (prevents stack-overflow DoS).
  - Max plies per variation branch: `2,000`.
  - All parser errors return structured `StudioError::InvalidPgn { line, col, message }`—never panic.

---

## 5. Mandatory Verification Benchmark (Stage 1 Gate)

| Position | Depth | Expected Node Count (`Perft`) | Purpose |
|----------|-------|-------------------------------|---------|
| Initial Position | 1–6 | 20 / 400 / 8,902 / 197,281 / 4,865,609 / 119,060,324 | Baseline legal move gen |
| KiwiPete (`r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1`) | 1–5 | 48 / 2,039 / 97,862 / 4,085,603 / 193,690,690 | Castling, captures, pins, EP, promotions |
| Position 3 (`8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1`) | 1–6 | 14 / 191 / 2,812 / 43,238 / 674,624 / 11,030,083 | Horizontal EP pin, rook endgames |
| Position 4 (`r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1`) | 1–5 | 6 / 264 / 9,467 / 422,333 / 15,833,292 | Promotions + castling rights revocation |
| Position 5 (`rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8`) | 1–5 | 44 / 1,486 / 62,379 / 2,103,487 / 89,941,194 | Underpromotion + castling interactions |
| Position 6 (`r4rk1/1pp1qppp/p1np1n2/2b1p1B1/2B1P1b1/P1NP1N2/1PP1QPPP/R4RK1 w - - 0 10`) | 1–5 | 46 / 2,079 / 89,890 / 3,894,594 / 164,075,551 | Complex middlegame symmetry & pins |
