//! Authoritative Master Game Explorer, Annotated Classics, FIDE Endgame Proof,
//! and Genuine Syzygy Endgame Tablebase Probe (`REQUIREMENTS.md` §FR-05,
//! `ENGINE_INTEGRATION.md` §1, `CURRICULUM.md` Tier 9).

use chess_core::{generate_legal_moves, parse_fen, parse_pgn, parse_san, GameSession, GameStatus};
use serde::{Deserialize, Serialize};

use crate::master_games_catalog::curated_master_game_seeds;

/// Historical chess era classification for curated Grandmaster classics.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize, Default)]
#[serde(rename_all = "snake_case")]
pub enum MasterGameEra {
    /// 19th-century dynamic initiative and sacrificial play (Morphy, Anderssen).
    Romantic,
    /// Positional principles, center control, and classical calculation (Steinitz, Lasker, Capablanca, Rubinstein).
    #[default]
    Classical,
    /// Indirect wing/fianchetto pressure and blockade strategy (Nimzowitsch, Reti, Alekhine).
    Hypermodern,
    /// Deep dynamic-structural preparation and imbalance play (Botvinnik, Petrosian, Spassky, Fischer).
    SovietSchool,
    /// High-calculation dynamic complexity and modern engine-era accuracy (Karpov, Kasparov, Wei Yi).
    ModernComputational,
}

impl MasterGameEra {
    /// Canonical snake_case identifier for wire transport and database storage.
    pub fn as_str(&self) -> &'static str {
        match self {
            Self::Romantic => "romantic",
            Self::Classical => "classical",
            Self::Hypermodern => "hypermodern",
            Self::SovietSchool => "soviet_school",
            Self::ModernComputational => "modern_computational",
        }
    }

    /// Parses a wire/filter string case-insensitively into [`MasterGameEra`].
    pub fn parse_filter(raw: &str) -> Option<Self> {
        match raw.trim().to_ascii_lowercase().as_str() {
            "romantic" => Some(Self::Romantic),
            "classical" => Some(Self::Classical),
            "hypermodern" => Some(Self::Hypermodern),
            "soviet_school" | "sovietschool" | "soviet" => Some(Self::SovietSchool),
            "modern_computational" | "moderncomputational" | "modern" => {
                Some(Self::ModernComputational)
            }
            _ => None,
        }
    }
}

/// Interactive "Guess the Move" training checkpoint inside a master game.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct MasterGamePredictionPoint {
    /// 1-based mainline ply index that the learner is asked to predict.
    pub ply: usize,
    /// Canonical board FEN immediately before this ply (`chess_core`).
    pub fen_before: String,
    /// Side prompted to find the move (`"white"` or `"black"`).
    pub side_to_move: String,
    /// Master's actual FIDE SAN move (`moves[ply - 1].move_san`).
    pub target_san: String,
    /// Master's actual UCI move (`moves[ply - 1].move_uci`).
    pub target_uci: String,
    /// Prompt shown to the student at this critical decision.
    pub prompt: String,
    /// Optional strong alternative FIDE SAN moves validated by `chess_core::parse_san`.
    #[serde(default)]
    pub alt_sans: Vec<String>,
    /// Optional strong alternative UCI moves matching `alt_sans`.
    #[serde(default)]
    pub alt_ucis: Vec<String>,
    /// Three progressive hint tiers (strategic cue -> tactical motif -> direct clue).
    pub hints: Vec<String>,
    /// Grounded instructional rationale (`"instructional_illustration"`).
    pub rationale: String,
    /// Explicit honesty provenance (`"instructional_illustration"`).
    pub annotation_source: String,
}

/// Annotated side variation (RAV branch) parsed directly from PGN via `chess_core`.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct MasterGameVariationLine {
    /// Stable identifier within the game (`"var_1"`, ...).
    pub id: String,
    /// Concise variation title derived from branch anchor and comment.
    pub title: String,
    /// Mainline ply after which this variation branches (`0` = before 1st ply).
    pub branch_at_ply: usize,
    /// Canonical FEN of the mainline position where the branch diverges.
    pub anchor_fen: String,
    /// Explicit honesty provenance (`"instructional_illustration"`).
    pub annotation_source: String,
    /// Chronological move steps inside this side variation.
    pub steps: Vec<MasterGameMoveStep>,
}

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
    /// Historical era bucket.
    #[serde(default)]
    pub era: MasterGameEra,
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
    /// ECO opening code (`"C41"`, `"D63"`, ...).
    #[serde(default)]
    pub eco: String,
    /// Pedagogical difficulty tier (`"Beginner"`, `"Intermediate"`, `"Advanced"`, `"Master"`).
    #[serde(default)]
    pub difficulty_tier: String,
    /// Canonical PGN termination result (`"1-0"`, `"0-1"`, `"1/2-1/2"`, `"*"`).
    pub result: String,
    /// Opening name / motif label.
    pub opening: String,
    /// Searchable theme tags (`"development"`, `"bishop_pair"`, `"endgame"`, etc.).
    pub themes: Vec<String>,
    /// Strategic/tactical concept tags (`"pin"`, `"minority_attack"`, `"zugzwang"`, etc.).
    #[serde(default)]
    pub concepts: Vec<String>,
    /// Explicit score provenance and editorial annotation attribution.
    #[serde(default)]
    pub source_attribution: String,
    /// Public-domain score & project commentary license notice.
    #[serde(default)]
    pub copyright_notice: String,
    /// Concise study takeaway.
    pub summary: String,
    /// Initial board FEN (standard start or endgame `SetUp` FEN).
    pub start_fen: String,
    /// Canonical PGN loadable directly into `GameSessionController.loadPgn`.
    pub pgn: String,
    /// Chronological mainline move steps compiled by `chess_core`.
    pub moves: Vec<MasterGameMoveStep>,
    /// Critical "Guess the Move" training checkpoints validated against `chess_core`.
    #[serde(default)]
    pub prediction_points: Vec<MasterGamePredictionPoint>,
    /// PGN RAV side variations branching from mainline plies.
    #[serde(default)]
    pub side_lines: Vec<MasterGameVariationLine>,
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

fn build_move_step(ply: usize, node: &chess_core::VariationNode) -> MasterGameMoveStep {
    let snap = node.board.to_snapshot(0);
    // Side that played this move is the opposite of current `snap.side_to_move`.
    let mover = match snap.side_to_move {
        chess_core::Color::White => "black",
        chess_core::Color::Black => "white",
    };
    MasterGameMoveStep {
        ply,
        move_san: node.san.clone().unwrap_or_else(|| "?".to_owned()),
        move_uci: node.uci.clone().unwrap_or_default(),
        side_to_move: mover.to_owned(),
        fen_after: snap.fen,
        comment: node.comment.clone(),
    }
}

fn collect_side_lines(
    nodes: &[chess_core::VariationNode],
    mainline_node_indices: &[usize],
) -> Vec<MasterGameVariationLine> {
    let mut side_lines = Vec::new();
    for (branch_at_ply, &parent_idx) in mainline_node_indices.iter().enumerate() {
        let Some(parent_node) = nodes.get(parent_idx) else {
            continue;
        };
        let anchor_fen = parent_node.board.to_snapshot(0).fen;
        for branch_root in parent_node.children.iter().skip(1) {
            let mut steps = Vec::new();
            let mut cursor = Some(branch_root.0);
            let mut var_ply = branch_at_ply;
            while let Some(idx) = cursor {
                let Some(node) = nodes.get(idx) else {
                    break;
                };
                var_ply += 1;
                steps.push(build_move_step(var_ply, node));
                cursor = node.children.first().map(|n| n.0);
            }
            if steps.is_empty() {
                continue;
            }
            let var_num = side_lines.len() + 1;
            let first_step = &steps[0];
            let move_num = branch_at_ply / 2 + 1;
            let prefix = if first_step.side_to_move == "white" {
                format!("{move_num}.")
            } else {
                format!("{move_num}...")
            };
            let title = format!(
                "Variation after ply {branch_at_ply}: {prefix} {}",
                first_step.move_san
            );
            side_lines.push(MasterGameVariationLine {
                id: format!("var_{var_num}"),
                title,
                branch_at_ply,
                anchor_fen: anchor_fen.clone(),
                annotation_source: "instructional_illustration".to_owned(),
                steps,
            });
        }
    }
    side_lines
}

/// Compiles and verifies all built-in annotated classics strictly via `chess_core::parse_pgn`.
pub fn builtin_master_games() -> Result<Vec<MasterGameEntry>, String> {
    let seeds = curated_master_game_seeds();
    let mut out = Vec::with_capacity(seeds.len());
    for seed in seeds {
        let id = seed.id;
        let game = parse_pgn(seed.pgn)
            .map_err(|e| format!("failed to compile master game '{id}': {e:?}"))?;
        let nodes = game.session.nodes();
        let root_fen = nodes
            .first()
            .ok_or_else(|| format!("missing root node in '{id}'"))?
            .board
            .to_snapshot(0)
            .fen;

        let mut moves = Vec::new();
        let mut mainline_node_indices = Vec::new();
        let mut cursor = Some(0usize);
        let mut ply = 0usize;
        while let Some(idx) = cursor {
            let node = nodes
                .get(idx)
                .ok_or_else(|| format!("dangling node index {idx} in '{id}'"))?;
            mainline_node_indices.push(idx);
            if idx > 0 {
                ply += 1;
                moves.push(build_move_step(ply, node));
            }
            cursor = node.children.first().map(|n| n.0);
        }

        let side_lines = collect_side_lines(nodes, &mainline_node_indices);
        let mut prediction_points = Vec::with_capacity(seed.predictions.len());
        for pred in seed.predictions {
            if pred.ply == 0 || pred.ply > moves.len() {
                return Err(format!(
                    "prediction ply {} out of range (1..={}) in '{id}'",
                    pred.ply,
                    moves.len()
                ));
            }
            let target_step = &moves[pred.ply - 1];
            let parent_idx = *mainline_node_indices.get(pred.ply - 1).ok_or_else(|| {
                format!(
                    "missing parent mainline node for ply {} in '{id}'",
                    pred.ply
                )
            })?;
            let parent_node = &nodes[parent_idx];
            let fen_before = parent_node.board.to_snapshot(0).fen;

            let mut alt_sans = Vec::with_capacity(pred.alt_sans.len());
            let mut alt_ucis = Vec::with_capacity(pred.alt_sans.len());
            for alt_san in pred.alt_sans {
                let legal = parse_san(&parent_node.board, alt_san).map_err(|e| {
                    format!(
                        "invalid alt SAN '{alt_san}' at ply {} in '{id}': {e:?}",
                        pred.ply
                    )
                })?;
                alt_sans.push((*alt_san).to_owned());
                alt_ucis.push(legal.to_uci());
            }

            prediction_points.push(MasterGamePredictionPoint {
                ply: pred.ply,
                fen_before,
                side_to_move: target_step.side_to_move.clone(),
                target_san: target_step.move_san.clone(),
                target_uci: target_step.move_uci.clone(),
                prompt: pred.prompt.to_owned(),
                alt_sans,
                alt_ucis,
                hints: pred.hints.iter().map(|h| (*h).to_owned()).collect(),
                rationale: pred.rationale.to_owned(),
                annotation_source: "instructional_illustration".to_owned(),
            });
        }

        out.push(MasterGameEntry {
            id: id.to_owned(),
            era: seed.era,
            title: seed.title.to_owned(),
            white: seed.white.to_owned(),
            black: seed.black.to_owned(),
            event: seed.event.to_owned(),
            year: seed.year,
            eco: seed.eco.to_owned(),
            difficulty_tier: seed.difficulty_tier.to_owned(),
            result: game.result.as_str().to_owned(),
            opening: seed.opening.to_owned(),
            themes: seed.themes.iter().map(|t| (*t).to_owned()).collect(),
            concepts: seed.concepts.iter().map(|c| (*c).to_owned()).collect(),
            source_attribution: seed.source_attribution.to_owned(),
            copyright_notice: seed.copyright_notice.to_owned(),
            summary: seed.summary.to_owned(),
            start_fen: root_fen,
            pgn: seed.pgn.to_owned(),
            moves,
            prediction_points,
            side_lines,
        });
    }
    Ok(out)
}

/// Filters built-in master games by free-text `query` and/or exact `theme` tag.
pub fn search_master_games(
    query: Option<&str>,
    theme: Option<&str>,
) -> Result<Vec<MasterGameEntry>, String> {
    search_master_games_filtered(query, theme, None, None, None, None)
}

/// Filters built-in master games by optional `query`, `theme`, `era`, `concept`,
/// `player`, and `opening`/`ECO`.
pub fn search_master_games_filtered(
    query: Option<&str>,
    theme: Option<&str>,
    era: Option<MasterGameEra>,
    concept: Option<&str>,
    player: Option<&str>,
    opening: Option<&str>,
) -> Result<Vec<MasterGameEntry>, String> {
    let all = builtin_master_games()?;
    let norm = |opt: Option<&str>| {
        opt.map(|s| s.trim().to_ascii_lowercase())
            .filter(|s| !s.is_empty())
    };
    let q = norm(query);
    let t = norm(theme);
    let c = norm(concept);
    let p = norm(player);
    let o = norm(opening);

    Ok(all
        .into_iter()
        .filter(|g| {
            let matches_era = era.is_none_or(|target| g.era == target);
            let matches_theme = t.as_ref().is_none_or(|needle| {
                g.themes
                    .iter()
                    .any(|tag| tag.to_ascii_lowercase() == *needle)
            });
            let matches_concept = c.as_ref().is_none_or(|needle| {
                g.concepts
                    .iter()
                    .any(|tag| tag.to_ascii_lowercase() == *needle)
                    || g.themes
                        .iter()
                        .any(|tag| tag.to_ascii_lowercase() == *needle)
            });
            let matches_player = p.as_ref().is_none_or(|needle| {
                g.white.to_ascii_lowercase().contains(needle)
                    || g.black.to_ascii_lowercase().contains(needle)
            });
            let matches_opening = o.as_ref().is_none_or(|needle| {
                g.opening.to_ascii_lowercase().contains(needle)
                    || g.eco.to_ascii_lowercase().contains(needle)
            });
            let matches_query = q.as_ref().is_none_or(|needle| {
                g.title.to_ascii_lowercase().contains(needle)
                    || g.white.to_ascii_lowercase().contains(needle)
                    || g.black.to_ascii_lowercase().contains(needle)
                    || g.opening.to_ascii_lowercase().contains(needle)
                    || g.eco.to_ascii_lowercase().contains(needle)
                    || g.event.to_ascii_lowercase().contains(needle)
                    || g.summary.to_ascii_lowercase().contains(needle)
                    || g.themes
                        .iter()
                        .any(|tag| tag.to_ascii_lowercase().contains(needle))
                    || g.concepts
                        .iter()
                        .any(|tag| tag.to_ascii_lowercase().contains(needle))
            });
            matches_era
                && matches_theme
                && matches_concept
                && matches_player
                && matches_opening
                && matches_query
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
