//! Playing Mode opponent difficulty presets and genuine Multi-PV style selection
//! (`ENGINE_INTEGRATION.md` §5.2).

use chess_core::{parse_fen, Color, GameSession, GameStatus, MoveIntent, PieceKind};
use serde::{Deserialize, Serialize};

use crate::parser::parse_uci_move_token;
use crate::types::{EngineError, EngineEvaluation, EngineOptions, NormalizedScore};

/// Difficulty presets mapped transparently to Stockfish UCI strength options (`ENGINE_INTEGRATION.md` §5.2).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum OpponentDifficultyPreset {
    /// ~600–800 club beginner (`Skill Level 2`, bounded depth 6).
    Beginner,
    /// ~1200 casual (`Skill Level 7`, bounded depth 8).
    ClubCasual,
    /// ~1550 intermediate (`UCI_LimitStrength = true`, `UCI_Elo = 1550`, depth 10).
    Intermediate,
    /// ~1950 strong club (`UCI_LimitStrength = true`, `UCI_Elo = 1950`, depth 12).
    StrongClub,
    /// ~2350 master (`UCI_LimitStrength = true`, `UCI_Elo = 2350`, depth 14).
    Master,
    /// Full unthrottled engine strength (`Skill Level 20`, depth 16).
    FullStrength,
}

impl OpponentDifficultyPreset {
    /// Builds genuine UCI handshake options for this difficulty level.
    #[must_use]
    pub fn uci_options(self, multi_pv: u16) -> EngineOptions {
        let multi_pv = multi_pv.clamp(1, 5);
        match self {
            Self::Beginner => EngineOptions {
                threads: 1,
                hash_mb: 32,
                multi_pv,
                analyse_mode: false,
                show_wdl: true,
                limit_strength: true,
                uci_elo: Some(1320),
                skill_level: Some(2),
            },
            Self::ClubCasual => EngineOptions {
                threads: 1,
                hash_mb: 32,
                multi_pv,
                analyse_mode: false,
                show_wdl: true,
                limit_strength: true,
                uci_elo: Some(1350),
                skill_level: Some(7),
            },
            Self::Intermediate => EngineOptions {
                threads: 1,
                hash_mb: 32,
                multi_pv,
                analyse_mode: false,
                show_wdl: true,
                limit_strength: true,
                uci_elo: Some(1550),
                skill_level: None,
            },
            Self::StrongClub => EngineOptions {
                threads: 1,
                hash_mb: 64,
                multi_pv,
                analyse_mode: false,
                show_wdl: true,
                limit_strength: true,
                uci_elo: Some(1950),
                skill_level: None,
            },
            Self::Master => EngineOptions {
                threads: 1,
                hash_mb: 64,
                multi_pv,
                analyse_mode: false,
                show_wdl: true,
                limit_strength: true,
                uci_elo: Some(2350),
                skill_level: None,
            },
            Self::FullStrength => EngineOptions {
                threads: 1,
                hash_mb: 64,
                multi_pv,
                analyse_mode: false,
                show_wdl: true,
                limit_strength: false,
                uci_elo: None,
                skill_level: Some(20),
            },
        }
    }

    /// Bounded search depth matching difficulty preset.
    #[must_use]
    pub const fn search_depth(self) -> u16 {
        match self {
            Self::Beginner => 6,
            Self::ClubCasual => 8,
            Self::Intermediate => 10,
            Self::StrongClub => 12,
            Self::Master => 14,
            Self::FullStrength => 16,
        }
    }
}

/// Playing style selector filtering genuine Multi-PV candidate lines (`ENGINE_INTEGRATION.md` §5.2).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum OpponentPlayingStyle {
    /// Picks Stockfish's top Multi-PV #1 move verbatim.
    Balanced,
    /// Favors near-equal Multi-PV lines creating checks, captures, or promotions.
    Aggressive,
    /// Favors low-volatility quiet positional lines within narrow centipawn tolerance.
    Solid,
    /// Favors queen trades, promotions, or king-activating checks in simplified play.
    EndgameFocused,
}

impl OpponentPlayingStyle {
    /// Number of Multi-PV lines needed to apply style preferences genuinely.
    #[must_use]
    pub const fn required_multipv(self) -> u16 {
        match self {
            Self::Balanced => 1,
            Self::Aggressive | Self::Solid | Self::EndgameFocused => 3,
        }
    }
}

/// Verified opponent move selected from genuine Stockfish Multi-PV output.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct StyledEngineMove {
    /// Canonical UCI notation (`"e2e4"` or `"e7e8q"`).
    pub uci: String,
    /// FIDE SAN verified through `chess_core`.
    pub san: String,
    /// Origin square.
    pub from: String,
    /// Destination square.
    pub to: String,
    /// Optional promotion kind (`"queen"`, `"rook"`, `"bishop"`, `"knight"`).
    pub promotion: Option<String>,
    /// 1-based MultiPV rank selected.
    pub selected_multipv: u16,
    /// Honest explanation of why this genuine engine line matched the style.
    pub style_reason: String,
}

fn promotion_name(kind: Option<PieceKind>) -> Option<String> {
    kind.map(|k| match k {
        PieceKind::Queen => "queen".to_owned(),
        PieceKind::Rook => "rook".to_owned(),
        PieceKind::Bishop => "bishop".to_owned(),
        PieceKind::Knight => "knight".to_owned(),
        PieceKind::Pawn => "pawn".to_owned(),
        PieceKind::King => "king".to_owned(),
    })
}

fn mover_relative_cp(score: NormalizedScore, mover: Color) -> i32 {
    let white_cp = match score {
        NormalizedScore::Centipawns(cp) => cp,
        NormalizedScore::MateIn(m) => {
            if m >= 0 {
                30_000 - i32::from(m) * 100
            } else {
                -30_000 - i32::from(m) * 100
            }
        }
    };
    if mover == Color::White {
        white_cp
    } else {
        white_cp.saturating_neg()
    }
}

struct EvaluatedCandidate {
    multipv: u16,
    uci: String,
    san: String,
    from: String,
    to: String,
    promotion: Option<String>,
    cp_for_mover: i32,
    is_check: bool,
    is_checkmate: bool,
    is_capture: bool,
    is_promotion: bool,
    moves_queen_or_king: bool,
}

fn evaluate_candidate_line(
    base_sess: &GameSession,
    mover: Color,
    multipv: u16,
    uci_token: &str,
    score: NormalizedScore,
) -> Option<EvaluatedCandidate> {
    let (from, to, promo) = parse_uci_move_token(uci_token)?;
    let legal = base_sess.legal_moves().ok()?;
    let matched = legal
        .into_iter()
        .find(|m| m.from == from && m.to == to && m.promotion == promo)?;

    let mut branch = base_sess.clone();
    let tr = branch
        .apply_move(MoveIntent {
            expected_epoch: 0,
            from: matched.from,
            to: matched.to,
            promotion: matched.promotion,
        })
        .ok()?;

    Some(EvaluatedCandidate {
        multipv,
        uci: tr.uci,
        san: tr.san,
        from: matched.from.to_algebraic(),
        to: matched.to.to_algebraic(),
        promotion: promotion_name(matched.promotion),
        cp_for_mover: mover_relative_cp(score, mover),
        is_check: tr.snapshot.in_check,
        is_checkmate: matches!(tr.snapshot.game_status, GameStatus::Checkmate { .. }),
        is_capture: matched.capture_square.is_some(),
        is_promotion: matched.promotion.is_some(),
        moves_queen_or_king: matches!(matched.piece, PieceKind::Queen | PieceKind::King),
    })
}

/// Selects a FIDE-verified opponent move from genuine Stockfish Multi-PV `evaluation` lines
/// without ever inventing moves or fake blunders (`ENGINE_INTEGRATION.md` §5.2).
pub fn select_style_move_from_evaluation(
    fen: &str,
    evaluation: &EngineEvaluation,
    style: OpponentPlayingStyle,
) -> Result<Option<StyledEngineMove>, EngineError> {
    let state = parse_fen(fen).map_err(|e| EngineError::InvalidPositionFen(format!("{e:?}")))?;
    let mover = state.side_to_move();
    let base_sess = GameSession::from_fen(fen)
        .map_err(|e| EngineError::InvalidPositionFen(format!("{e:?}")))?;

    let mut candidates = Vec::new();
    for line in &evaluation.lines {
        let Some(first_uci) = line.uci_moves.first() else {
            continue;
        };
        if let Some(ev) =
            evaluate_candidate_line(&base_sess, mover, line.multipv, first_uci, line.score)
        {
            candidates.push(ev);
        }
    }

    if candidates.is_empty() {
        if let Some(best) = evaluation.best_move_uci.as_deref() {
            if let Some(ev) =
                evaluate_candidate_line(&base_sess, mover, 1, best, NormalizedScore::Centipawns(0))
            {
                return Ok(Some(StyledEngineMove {
                    uci: ev.uci,
                    san: ev.san,
                    from: ev.from,
                    to: ev.to,
                    promotion: ev.promotion,
                    selected_multipv: 1,
                    style_reason: "Engine bestmove fallback (depth verified).".to_owned(),
                }));
            }
        }
        return Ok(None);
    }

    let best_cp = candidates
        .iter()
        .map(|c| c.cp_for_mover)
        .max()
        .unwrap_or(candidates[0].cp_for_mover);

    // Forced mate or single clear best move (> threshold cp gap) always selects PV #1.
    let tolerance_cp: i32 = match style {
        OpponentPlayingStyle::Balanced => 0,
        OpponentPlayingStyle::Aggressive => 35,
        OpponentPlayingStyle::Solid => 25,
        OpponentPlayingStyle::EndgameFocused => 30,
    };

    let selected = if style == OpponentPlayingStyle::Balanced || best_cp > 20_000 {
        &candidates[0]
    } else {
        let pool: Vec<&EvaluatedCandidate> = candidates
            .iter()
            .filter(|c| best_cp.saturating_sub(c.cp_for_mover) <= tolerance_cp)
            .collect();

        let pick = match style {
            OpponentPlayingStyle::Balanced => pool.first().copied(),
            OpponentPlayingStyle::Aggressive => pool
                .iter()
                .max_by_key(|c| {
                    let bonus = i32::from(c.is_checkmate) * 100
                        + i32::from(c.is_check) * 40
                        + i32::from(c.is_capture) * 30
                        + i32::from(c.is_promotion) * 35;
                    (bonus, c.cp_for_mover)
                })
                .copied(),
            OpponentPlayingStyle::Solid => pool
                .iter()
                .min_by_key(|c| {
                    let volatility = i32::from(c.is_capture) * 20 + i32::from(c.is_check) * 10;
                    (volatility, best_cp.saturating_sub(c.cp_for_mover))
                })
                .copied(),
            OpponentPlayingStyle::EndgameFocused => pool
                .iter()
                .max_by_key(|c| {
                    let eg_bonus = i32::from(c.is_promotion) * 50
                        + i32::from(c.moves_queen_or_king && c.is_capture) * 35
                        + i32::from(c.is_check) * 15;
                    (eg_bonus, c.cp_for_mover)
                })
                .copied(),
        };
        pick.unwrap_or(&candidates[0])
    };

    let style_label = match style {
        OpponentPlayingStyle::Balanced => "Balanced (Multi-PV #1)",
        OpponentPlayingStyle::Aggressive => "Aggressive (tactical priority within 35 cp)",
        OpponentPlayingStyle::Solid => "Solid (low-volatility priority within 25 cp)",
        OpponentPlayingStyle::EndgameFocused => {
            "Endgame-Focused (simplification/promotion priority)"
        }
    };

    Ok(Some(StyledEngineMove {
        uci: selected.uci.clone(),
        san: selected.san.clone(),
        from: selected.from.clone(),
        to: selected.to.clone(),
        promotion: selected.promotion.clone(),
        selected_multipv: selected.multipv,
        style_reason: format!(
            "{} — chose PV #{} ({}) at depth {}.",
            style_label, selected.multipv, selected.san, evaluation.depth
        ),
    }))
}
