//! Authoritative Master Game Explorer, Annotated Classics, FIDE Endgame Proof,
//! and Genuine Syzygy Endgame Tablebase Probe (`REQUIREMENTS.md` §FR-05,
//! `ENGINE_INTEGRATION.md` §1, `CURRICULUM.md` Tier 9).

use chess_core::{generate_legal_moves, parse_fen, parse_pgn, GameSession, GameStatus};
use serde::{Deserialize, Serialize};

/// Single pre-validated half-move step inside a [`MasterGameEntry`].
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct MasterGameMoveStep {
    /// 1-based ply index.
    pub ply: usize,
    /// FIDE SAN move (`e4`, `Bxb5+`, `Rd8#`).
    pub move_san: String,
    /// UCI move (`e2e4`, `b5d7`).
    pub move_uci: String,
    /// Side that played this move (`"white"` or `"black"`).
    pub side_to_move: String,
    /// Canonical FEN *after* this move via `chess_core`.
    pub fen_after: String,
    /// Historical/instructional annotation attached in the PGN, if any.
    pub comment: Option<String>,
}

/// Curated annotated master game verified move-by-move by `chess_core::parse_pgn`.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct MasterGameEntry {
    /// Stable game identifier.
    pub id: String,
    /// Display title.
    pub title: String,
    /// White player name.
    pub white: String,
    /// Black player name.
    pub black: String,
    /// Event / venue label.
    pub event: String,
    /// Year (`1858`, `1889`, ...).
    pub year: u16,
    /// Canonical PGN termination result (`"1-0"`, `"0-1"`, `"1/2-1/2"`, `"*"`).
    pub result: String,
    /// Opening name / motif label.
    pub opening: String,
    /// Searchable theme tags (`"development"`, `"bishop_pair"`, `"endgame"`, etc.).
    pub themes: Vec<String>,
    /// Concise study takeaway.
    pub summary: String,
    /// Initial board FEN (standard start or endgame `SetUp` FEN).
    pub start_fen: String,
    /// Canonical PGN loadable directly into `GameSessionController.loadPgn`.
    pub pgn: String,
    /// Chronological mainline move steps compiled by `chess_core`.
    pub moves: Vec<MasterGameMoveStep>,
}

/// Top candidate theoretical move reported by an authentic Syzygy Tablebase query.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct TablebaseMoveCandidate {
    /// Legal FIDE SAN move validated by `chess_core`.
    pub san: String,
    /// Legal UCI move string.
    pub uci: String,
    /// Mover outcome after playing this move (`"win" | "loss" | "draw" | ...`).
    pub category: String,
    /// Optional Distance To Zeroing (half-moves).
    pub dtz: Option<i32>,
    /// Optional Distance To Mate (half-moves).
    pub dtm: Option<i32>,
}

/// Authoritative endgame inspection & optional tablebase evaluation report.
///
/// Honors `ENGINE_INTEGRATION.md` §1: never fabricates theoretical draws/wins;
/// offline queries resolve strictly FIDE-proven outcomes (`Checkmate`, `Stalemate`,
/// `InsufficientMaterial`) or tag unverified positions `"tablebase_unavailable"`.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct EndgameTablebaseReport {
    /// Canonical FEN validated by `chess_core`.
    pub fen: String,
    /// Strict honesty provenance: `"fide_rules_proven"` | `"syzygy_tablebase_verified"` | `"tablebase_unavailable"`.
    pub provenance_tag: String,
    /// Total pieces currently on the board (`2..=32`).
    pub total_pieces: usize,
    /// True iff `total_pieces <= 7` and castling rights are `"-"`.
    pub eligible_7man_syzygy: bool,
    /// True iff `chess_core` itself already proves `Checkmate`, `Stalemate`, or FIDE `InsufficientMaterial`.
    pub fide_proven_terminal: bool,
    /// Normalized theoretical verdict (`"win"`, `"loss"`, `"draw"`, `"cursed-win"`, `"blessed-loss"`, or `None` offline).
    pub category: Option<String>,
    /// Optional Distance To Zeroing from verified Syzygy response.
    pub dtz: Option<i32>,
    /// Optional Distance To Mate from verified Syzygy response.
    pub dtm: Option<i32>,
    /// Grounded headline summary.
    pub summary: String,
    /// Theoretical moves validated FIDE-legal against `fen`.
    pub top_moves: Vec<TablebaseMoveCandidate>,
}

#[derive(Debug, Deserialize)]
struct RawLichessTablebaseMove {
    uci: String,
    #[serde(default)]
    san: Option<String>,
    category: String,
    #[serde(default)]
    dtz: Option<i32>,
    #[serde(default)]
    dtm: Option<i32>,
}

#[derive(Debug, Deserialize)]
struct RawLichessTablebaseResponse {
    category: String,
    #[serde(default)]
    dtz: Option<i32>,
    #[serde(default)]
    dtm: Option<i32>,
    #[serde(default)]
    moves: Vec<RawLichessTablebaseMove>,
}

/// Compiles and verifies all built-in annotated classics strictly via `chess_core::parse_pgn`.
pub fn builtin_master_games() -> Result<Vec<MasterGameEntry>, String> {
    let specs = [
        (
            "morphy_opera_1858",
            "The Opera Game — Rapid Development & Back-Rank Deflection",
            "Paul Morphy",
            "Duke Karl / Count Isouard",
            "Paris Opera",
            1858u16,
            "Philidor Defense (C41)",
            vec!["development", "open_files", "sacrifice", "back_rank"],
            "Morphy sacrifices material on every turn to keep Black's king uncastled, culminating in 16. Qb8+!! Nxb8 17. Rd8#.",
            r#"[Event "Paris Opera"]
[Site "Paris FRA"]
[Date "1858.11.02"]
[Round "?"]
[White "Morphy, Paul"]
[Black "Duke Karl / Count Isouard"]
[Result "1-0"]

1. e4 e5 2. Nf3 d6 3. d4 Bg4 {Pinning Nf3 prematurely weakens the dark squares and b7.} 4. dxe5 Bxf3 5. Qxf3 dxe5 6. Bc4 Nf6 7. Qb3 {Double attack hitting f7 and b7 simultaneously.} Qe7 8. Nc3 c6 9. Bg5 b5 10. Nxb5 {Textbook piece sacrifice opening the central files against the uncastled king.} cxb5 11. Bxb5+ Nbd7 12. O-O-O Rd8 13. Rxd7 Rxd7 14. Rd1 Qe6 15. Bxd7+ Nxd7 16. Qb8+ {Decoy deflection removing the last d8 defender!} Nxb8 17. Rd8# 1-0
"#,
        ),
        (
            "lasker_bauer_1889",
            "Lasker vs Bauer — Classical Double Bishop Sacrifice",
            "Emanuel Lasker",
            "Johann Hermann Bauer",
            "Amsterdam",
            1889u16,
            "Bird's Opening (A03)",
            vec!["bishop_pair", "king_safety", "sacrifice", "attack"],
            "Lasker unleashes the archetypal double bishop sacrifice (15. Bxh7+ & 17. Bxg7) to strip Black's kingside pawn shield.",
            r#"[Event "Amsterdam"]
[Site "Amsterdam NED"]
[Date "1889.08.26"]
[Round "1"]
[White "Lasker, Emanuel"]
[Black "Bauer, Johann Hermann"]
[Result "1-0"]

1. f4 d5 2. e3 Nf6 3. b3 e6 4. Bb2 Be7 5. Bd3 b6 6. Nc3 Bb7 7. Nf3 Nbd7 8. O-O O-O 9. Ne2 c5 10. Ng3 Qc7 11. Ne5 Nxe5 12. Bxe5 Qc6 13. Qe2 a6 14. Nh5 Nxh5 15. Bxh7+ {First bishop sacrifice opening the h-file toward the Black king.} Kxh7 16. Qxh5+ Kg8 17. Bxg7 {Second bishop sacrifice destroying all remaining king shelter.} Kxg7 18. Qg4+ Kh7 19. Rf3 e5 20. Rh3+ Qh6 21. Rxh6+ Kxh6 22. Qd7 1-0
"#,
        ),
        (
            "lucena_rook_masterpiece",
            "Classical Lucena Bridge Technique (Theoretical Study)",
            "White Technique",
            "Black Defense",
            "Endgame Classics",
            1924u16,
            "Lucena Rook Endgame",
            vec!["endgame", "rook_activity", "bridge", "promotion"],
            "Canonical Lucena technique: White drives Black's king away, lifts the rook to the 4th rank, steps out with the king, and shields checks via 7. Rd4!.",
            r#"[Event "Classical Rook Endgame"]
[Site "Endgame Archive"]
[Date "1924.??.??"]
[Round "?"]
[White "White Technique"]
[Black "Black Defense"]
[Result "1-0"]
[SetUp "1"]
[FEN "3K4/3P4/5k2/8/8/8/1R6/3r4 w - - 0 1"]

1. Rf2+ Kg7 2. Rf4 {Building the 4th-rank Lucena Bridge before exposing the king.} Rd2 3. Kc7 Rc2+ 4. Kd6 Rd2+ 5. Ke6 Re2+ 6. Kd5 Rd2+ 7. Rd4 {Shielding the final check cleanly so d8=Q cannot be stopped.} 1-0
"#,
        ),
    ];

    let mut out = Vec::with_capacity(specs.len());
    for (id, title, white, black, event, year, opening, themes, summary, pgn) in specs {
        let game =
            parse_pgn(pgn).map_err(|e| format!("failed to compile master game '{id}': {e:?}"))?;
        let nodes = game.session.nodes();
        let root_fen = nodes
            .first()
            .ok_or_else(|| format!("missing root node in '{id}'"))?
            .board
            .to_snapshot(0)
            .fen;

        let mut moves = Vec::new();
        let mut cursor = Some(0usize);
        let mut ply = 0usize;
        while let Some(idx) = cursor {
            let node = &nodes[idx];
            if idx > 0 {
                ply += 1;
                let snap = node.board.to_snapshot(0);
                // Side that played this move is opposite of current `snap.side_to_move`.
                let mover = match snap.side_to_move {
                    chess_core::Color::White => "black",
                    chess_core::Color::Black => "white",
                };
                moves.push(MasterGameMoveStep {
                    ply,
                    move_san: node.san.clone().unwrap_or_else(|| "?".to_owned()),
                    move_uci: node.uci.clone().unwrap_or_default(),
                    side_to_move: mover.to_owned(),
                    fen_after: snap.fen,
                    comment: node.comment.clone(),
                });
            }
            cursor = node.children.first().map(|n| n.0);
        }

        out.push(MasterGameEntry {
            id: id.to_owned(),
            title: title.to_owned(),
            white: white.to_owned(),
            black: black.to_owned(),
            event: event.to_owned(),
            year,
            result: game.result.as_str().to_owned(),
            opening: opening.to_owned(),
            themes: themes.into_iter().map(ToOwned::to_owned).collect(),
            summary: summary.to_owned(),
            start_fen: root_fen,
            pgn: pgn.to_owned(),
            moves,
        });
    }
    Ok(out)
}

/// Filters built-in master games by free-text `query` and/or exact `theme` tag.
pub fn search_master_games(
    query: Option<&str>,
    theme: Option<&str>,
) -> Result<Vec<MasterGameEntry>, String> {
    let all = builtin_master_games()?;
    let q = query
        .map(|s| s.trim().to_ascii_lowercase())
        .filter(|s| !s.is_empty());
    let t = theme
        .map(|s| s.trim().to_ascii_lowercase())
        .filter(|s| !s.is_empty());

    Ok(all
        .into_iter()
        .filter(|g| {
            let matches_theme = t.as_ref().is_none_or(|needle| {
                g.themes
                    .iter()
                    .any(|tag| tag.to_ascii_lowercase() == *needle)
            });
            let matches_query = q.as_ref().is_none_or(|needle| {
                g.title.to_ascii_lowercase().contains(needle)
                    || g.white.to_ascii_lowercase().contains(needle)
                    || g.black.to_ascii_lowercase().contains(needle)
                    || g.opening.to_ascii_lowercase().contains(needle)
                    || g.themes
                        .iter()
                        .any(|tag| tag.to_ascii_lowercase().contains(needle))
            });
            matches_theme && matches_query
        })
        .collect())
}

/// Inspects an endgame position offline via `chess_core` for FIDE-proven termination
/// (`Checkmate`, `Stalemate`, `InsufficientMaterial`) and 7-man Syzygy eligibility.
///
/// Never fabricates tablebase verdicts offline.
pub fn inspect_endgame_tablebase_offline(fen: &str) -> Result<EndgameTablebaseReport, String> {
    let board = parse_fen(fen).map_err(|e| format!("invalid FEN for tablebase check: {e:?}"))?;
    let session =
        GameSession::from_fen(fen).map_err(|e| format!("failed to open FEN session: {e:?}"))?;
    let snap = session
        .snapshot()
        .map_err(|e| format!("failed to snapshot FEN: {e:?}"))?;

    let total_pieces = snap.pieces.len();
    let eligible_7man_syzygy = total_pieces <= 7 && board.castling_rights().bits() == 0;

    match snap.game_status {
        GameStatus::Checkmate { .. } => Ok(EndgameTablebaseReport {
            fen: snap.fen,
            provenance_tag: "fide_rules_proven".to_owned(),
            total_pieces,
            eligible_7man_syzygy,
            fide_proven_terminal: true,
            category: Some("loss".to_owned()),
            dtm: Some(0),
            dtz: Some(0),
            summary: "FIDE-proven checkmate (DTM 0).".to_owned(),
            top_moves: Vec::new(),
        }),
        GameStatus::Stalemate | GameStatus::Draw(_) => Ok(EndgameTablebaseReport {
            fen: snap.fen,
            provenance_tag: "fide_rules_proven".to_owned(),
            total_pieces,
            eligible_7man_syzygy,
            fide_proven_terminal: true,
            category: Some("draw".to_owned()),
            dtm: None,
            dtz: Some(0),
            summary: format!("FIDE-proven theoretical draw ({:?}).", snap.game_status),
            top_moves: Vec::new(),
        }),
        GameStatus::Ongoing => {
            let summary = if eligible_7man_syzygy {
                format!(
                    "{total_pieces} pieces on board (eligible for 7-man Syzygy lookup). Tablebase Offline — enable opt-in Syzygy probe or connect Stockfish."
                )
            } else {
                format!(
                    "{total_pieces} pieces / castling active (Syzygy lookup requires <= 7 pieces and no castling)."
                )
            };
            Ok(EndgameTablebaseReport {
                fen: snap.fen,
                provenance_tag: "tablebase_unavailable".to_owned(),
                total_pieces,
                eligible_7man_syzygy,
                fide_proven_terminal: false,
                category: None,
                dtz: None,
                dtm: None,
                summary,
                top_moves: Vec::new(),
            })
        }
    }
}

/// Validates and parses an authentic online Syzygy JSON payload (`tablebase.lichess.ovh/standard`)
/// against FIDE legal moves from `fen`, returning `"syzygy_tablebase_verified"`.
pub fn parse_verified_syzygy_tablebase_response(
    fen: &str,
    raw_json: &str,
) -> Result<EndgameTablebaseReport, String> {
    let mut base = inspect_endgame_tablebase_offline(fen)?;
    if !base.eligible_7man_syzygy {
        return Err("position is not <= 7-man Syzygy eligible".to_owned());
    }

    let parsed: RawLichessTablebaseResponse = serde_json::from_str(raw_json.trim())
        .map_err(|e| format!("invalid Syzygy JSON payload: {e}"))?;

    let board = parse_fen(&base.fen).map_err(|e| format!("re-parse FEN error: {e:?}"))?;
    let legal =
        generate_legal_moves(&board).map_err(|e| format!("legal move check error: {e:?}"))?;

    let mut verified_moves = Vec::new();
    for raw_move in parsed.moves.into_iter().take(6) {
        if let Some(matched) = legal
            .iter()
            .find(|m| m.to_uci().eq_ignore_ascii_case(raw_move.uci.trim()))
        {
            let san = raw_move
                .san
                .filter(|s| !s.trim().is_empty())
                .unwrap_or_else(|| matched.to_uci());
            verified_moves.push(TablebaseMoveCandidate {
                san,
                uci: matched.to_uci(),
                category: raw_move.category,
                dtz: raw_move.dtz,
                dtm: raw_move.dtm,
            });
        }
    }

    base.provenance_tag = "syzygy_tablebase_verified".to_owned();
    base.category = Some(parsed.category.clone());
    base.dtz = parsed.dtz;
    base.dtm = parsed.dtm;
    base.top_moves = verified_moves;
    base.summary = format!(
        "Syzygy Tablebase ({}-man): {}{}{}",
        base.total_pieces,
        parsed.category,
        parsed
            .dtz
            .map_or_else(String::new, |d| format!(" · DTZ {d}")),
        parsed
            .dtm
            .map_or_else(String::new, |m| format!(" · DTM {m}")),
    );
    Ok(base)
}
