//! Bounded UCI wire parser, FEN sanitizer, and `chess_core`-backed PV->SAN converter.

use chess_core::{
    is_king_in_check, parse_fen, to_fen, Color, GameSession, MoveIntent, PieceKind, Square,
};

use crate::types::{
    normalize_cp_for_white, normalize_mate_for_white, EngineError, NormalizedScore, ScoreBound,
    SearchLimit, WinDrawLoss, MAX_MULTIPV_LINES, MAX_PV_MOVES, MAX_UCI_LINE_BYTES,
};

/// Raw side-to-move score before White-perspective normalization.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum RawUciScore {
    /// Centipawns from side-to-move perspective.
    Centipawns(i32),
    /// Forced mate in N plies/moves from side-to-move perspective.
    MateIn(i16),
}

/// Parsed fields from a single UCI `info` line.
#[derive(Debug, Clone, PartialEq, Eq, Default)]
pub struct ParsedInfoLine {
    /// Nominal depth in plies.
    pub depth: Option<u16>,
    /// Selective depth in plies.
    pub seldepth: Option<u16>,
    /// 1-based MultiPV line index.
    pub multipv: Option<u16>,
    /// Side-to-move score if present.
    pub score: Option<RawUciScore>,
    /// Score bound qualifier.
    pub bound: Option<ScoreBound>,
    /// Side-to-move WDL permille triple `(w, d, l)`.
    pub wdl: Option<(u16, u16, u16)>,
    /// Nodes searched.
    pub nodes: Option<u64>,
    /// Nodes per second.
    pub nps: Option<u64>,
    /// Elapsed search time in milliseconds.
    pub time_ms: Option<u64>,
    /// Principal variation coordinate moves (`e2e4`, `e7e8q`, ...).
    pub pv_uci: Vec<String>,
}

/// Typed UCI event parsed from one bounded stdout/worker line.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum UciEvent {
    /// `id name <name>`
    IdName(String),
    /// `id author <author>`
    IdAuthor(String),
    /// `option name <name> ...`
    OptionAdvertised {
        /// Option name.
        name: String,
    },
    /// `uciok`
    UciOk,
    /// `readyok`
    ReadyOk,
    /// `info ...`
    Info(ParsedInfoLine),
    /// `bestmove <mv|none> [ponder <mv>]`
    BestMove {
        /// Selected best move in UCI format (`None` for `(none)` or `0000`).
        best_move: Option<String>,
        /// Optional ponder move.
        ponder: Option<String>,
    },
    /// Empty or non-actionable UCI line.
    Ignored,
}

/// Validates and canonicalizes a FEN via authoritative `chess_core::parse_fen`,
/// returning `(canonical_fen, white_to_move)`.
pub fn sanitize_fen(raw_fen: &str) -> Result<(String, bool), EngineError> {
    let board = parse_fen(raw_fen)
        .map_err(|e| EngineError::InvalidPositionFen(format!("invalid FEN: {e:?}")))?;
    let white_to_move = board.side_to_move() == Color::White;
    let canonical = to_fen(&board);
    Ok((canonical, white_to_move))
}

/// Computes an ephemeral null-move FEN (`ENGINE_INTEGRATION.md` §5.1) for
/// genuine opponent threat search when the side to move is **not** in check.
///
/// Returns `Ok(None)` when the current side to move is in check (passing turn
/// would leave own king in check), or `Err(InvalidPositionFen)` on invalid FEN.
pub fn null_move_fen(raw_fen: &str) -> Result<Option<String>, EngineError> {
    let board = parse_fen(raw_fen)
        .map_err(|e| EngineError::InvalidPositionFen(format!("invalid FEN: {e:?}")))?;
    let stm = board.side_to_move();
    if is_king_in_check(&board, stm) {
        return Ok(None);
    }

    let mut null_board = board;
    let next_side = stm.opponent();
    null_board.set_side_to_move(next_side);
    null_board.set_en_passant_target(None);
    if stm == Color::Black {
        null_board.set_counters(
            null_board.halfmove_clock().saturating_add(1),
            null_board.fullmove_number().saturating_add(1),
        );
    } else {
        null_board.set_counters(
            null_board.halfmove_clock().saturating_add(1),
            null_board.fullmove_number(),
        );
    }

    let candidate = to_fen(&null_board);
    let verified = parse_fen(&candidate)
        .map_err(|e| EngineError::InvalidPositionFen(format!("null-move FEN invalid: {e:?}")))?;
    Ok(Some(to_fen(&verified)))
}

/// Parses one raw UCI line cleanly while enforcing `MAX_UCI_LINE_BYTES`.
pub fn parse_uci_line(raw_line: &str) -> Result<UciEvent, EngineError> {
    if raw_line.len() > MAX_UCI_LINE_BYTES {
        return Err(EngineError::MalformedUciOutput(format!(
            "UCI line exceeded {} byte safety cap",
            MAX_UCI_LINE_BYTES
        )));
    }

    let trimmed = raw_line.trim();
    if trimmed.is_empty() {
        return Ok(UciEvent::Ignored);
    }

    if trimmed == "uciok" {
        return Ok(UciEvent::UciOk);
    }
    if trimmed == "readyok" {
        return Ok(UciEvent::ReadyOk);
    }
    if let Some(rest) = trimmed.strip_prefix("id name ") {
        return Ok(UciEvent::IdName(rest.trim().to_owned()));
    }
    if let Some(rest) = trimmed.strip_prefix("id author ") {
        return Ok(UciEvent::IdAuthor(rest.trim().to_owned()));
    }
    if let Some(rest) = trimmed.strip_prefix("option name ") {
        let name = rest
            .split(" type ")
            .next()
            .unwrap_or(rest)
            .trim()
            .to_owned();
        return Ok(UciEvent::OptionAdvertised { name });
    }

    let tokens: Vec<&str> = trimmed.split_whitespace().collect();
    if tokens.is_empty() {
        return Ok(UciEvent::Ignored);
    }

    match tokens[0] {
        "bestmove" => Ok(parse_bestmove_tokens(&tokens)),
        "info" => Ok(UciEvent::Info(parse_info_tokens(&tokens[1..]))),
        _ => Ok(UciEvent::Ignored),
    }
}

fn parse_bestmove_tokens(tokens: &[&str]) -> UciEvent {
    let best_move = tokens
        .get(1)
        .copied()
        .filter(|mv| *mv != "(none)" && *mv != "0000" && !mv.is_empty())
        .map(str::to_owned);

    let ponder = if tokens.get(2) == Some(&"ponder") {
        tokens
            .get(3)
            .copied()
            .filter(|mv| *mv != "(none)" && *mv != "0000" && !mv.is_empty())
            .map(str::to_owned)
    } else {
        None
    };

    UciEvent::BestMove { best_move, ponder }
}

fn parse_info_tokens(tokens: &[&str]) -> ParsedInfoLine {
    let mut info = ParsedInfoLine::default();
    let mut idx = 0;

    while idx < tokens.len() {
        match tokens[idx] {
            "string" => break,
            "depth" => {
                if let Some(v) = tokens.get(idx + 1).and_then(|s| s.parse::<u16>().ok()) {
                    info.depth = Some(v);
                    idx += 2;
                    continue;
                }
            }
            "seldepth" => {
                if let Some(v) = tokens.get(idx + 1).and_then(|s| s.parse::<u16>().ok()) {
                    info.seldepth = Some(v);
                    idx += 2;
                    continue;
                }
            }
            "multipv" => {
                if let Some(v) = tokens.get(idx + 1).and_then(|s| s.parse::<u16>().ok()) {
                    info.multipv = Some(v.clamp(1, MAX_MULTIPV_LINES));
                    idx += 2;
                    continue;
                }
            }
            "nodes" => {
                if let Some(v) = tokens.get(idx + 1).and_then(|s| s.parse::<u64>().ok()) {
                    info.nodes = Some(v);
                    idx += 2;
                    continue;
                }
            }
            "nps" => {
                if let Some(v) = tokens.get(idx + 1).and_then(|s| s.parse::<u64>().ok()) {
                    info.nps = Some(v);
                    idx += 2;
                    continue;
                }
            }
            "time" => {
                if let Some(v) = tokens.get(idx + 1).and_then(|s| s.parse::<u64>().ok()) {
                    info.time_ms = Some(v);
                    idx += 2;
                    continue;
                }
            }
            "score" => {
                let kind = tokens.get(idx + 1).copied();
                let val_str = tokens.get(idx + 2).copied();
                match (kind, val_str) {
                    (Some("cp"), Some(s)) => {
                        if let Ok(cp) = s.parse::<i32>() {
                            info.score = Some(RawUciScore::Centipawns(cp));
                        }
                        idx += 3;
                    }
                    (Some("mate"), Some(s)) => {
                        if let Ok(mate) = s.parse::<i16>() {
                            info.score = Some(RawUciScore::MateIn(mate));
                        }
                        idx += 3;
                    }
                    _ => idx += 1,
                }
                if tokens.get(idx) == Some(&"lowerbound") {
                    info.bound = Some(ScoreBound::LowerBound);
                    idx += 1;
                } else if tokens.get(idx) == Some(&"upperbound") {
                    info.bound = Some(ScoreBound::UpperBound);
                    idx += 1;
                }
                continue;
            }
            "wdl" => {
                let w = tokens.get(idx + 1).and_then(|s| s.parse::<u16>().ok());
                let d = tokens.get(idx + 2).and_then(|s| s.parse::<u16>().ok());
                let l = tokens.get(idx + 3).and_then(|s| s.parse::<u16>().ok());
                if let (Some(w), Some(d), Some(l)) = (w, d, l) {
                    info.wdl = Some((w, d, l));
                    idx += 4;
                    continue;
                }
            }
            "pv" => {
                info.pv_uci = tokens[idx + 1..]
                    .iter()
                    .take(MAX_PV_MOVES)
                    .map(|s| (*s).to_owned())
                    .collect();
                break;
            }
            _ => {}
        }
        idx += 1;
    }

    info
}

/// Normalizes raw side-to-move score to White perspective.
pub fn normalize_raw_score(raw: RawUciScore, white_to_move: bool) -> NormalizedScore {
    match raw {
        RawUciScore::Centipawns(cp) => normalize_cp_for_white(cp, white_to_move),
        RawUciScore::MateIn(m) => normalize_mate_for_white(m, white_to_move),
    }
}

/// Normalizes optional side-to-move WDL permille values to White perspective.
pub fn normalize_wdl(wdl: Option<(u16, u16, u16)>, white_to_move: bool) -> Option<WinDrawLoss> {
    wdl.map(|(w, d, l)| WinDrawLoss::from_side_to_move(w, d, l, white_to_move))
}

/// Converts a UCI PV move sequence starting from `canonical_fen` into SAN moves
/// using authoritative `chess_core::GameSession`. Stops cleanly at the first
/// invalid/truncated move without failing.
pub fn uci_pv_to_san(canonical_fen: &str, uci_moves: &[String]) -> Vec<String> {
    let Ok(mut session) = GameSession::from_fen(canonical_fen) else {
        return Vec::new();
    };
    let mut san_out = Vec::with_capacity(uci_moves.len());

    for raw in uci_moves.iter().take(MAX_PV_MOVES) {
        let Some((from, to, promotion)) = parse_uci_move_token(raw) else {
            break;
        };
        let intent = MoveIntent {
            expected_epoch: session.epoch(),
            from,
            to,
            promotion,
        };
        match session.apply_move(intent) {
            Ok(transition) => san_out.push(transition.san),
            Err(_) => break,
        }
    }
    san_out
}

/// Parses a single UCI move string (`e2e4`, `e7e8q`) into `(from, to, promotion)`.
pub fn parse_uci_move_token(uci: &str) -> Option<(Square, Square, Option<PieceKind>)> {
    let trimmed = uci.trim();
    if !trimmed.is_ascii() || (trimmed.len() != 4 && trimmed.len() != 5) {
        return None;
    }
    let from = Square::from_algebraic(&trimmed[0..2]).ok()?;
    let to = Square::from_algebraic(&trimmed[2..4]).ok()?;
    let promotion = match trimmed.as_bytes().get(4).copied() {
        None => None,
        Some(b'q' | b'Q') => Some(PieceKind::Queen),
        Some(b'r' | b'R') => Some(PieceKind::Rook),
        Some(b'b' | b'B') => Some(PieceKind::Bishop),
        Some(b'n' | b'N') => Some(PieceKind::Knight),
        _ => return None,
    };
    Some((from, to, promotion))
}

/// Formats a UCI `go` command matching `SearchLimit`.
pub fn format_go_command(limit: &SearchLimit) -> String {
    match limit {
        SearchLimit::Depth(d) => format!("go depth {}", (*d).max(1)),
        SearchLimit::MoveTimeMs(ms) => format!("go movetime {}", (*ms).max(1)),
        SearchLimit::Nodes(n) => format!("go nodes {}", (*n).max(1)),
        SearchLimit::Infinite => "go infinite".to_owned(),
    }
}
