//! Deterministic tactical motif detectors: hanging pieces, pins, forks, skewers,
//! discovered attacks, and slider batteries.

use chess_core::attacks::{bishop_attacks, rook_attacks};
use chess_core::{
    king_attacks, knight_attacks, pawn_attacks_from, Bitboard, BoardState, Color, PieceKind, Square,
};

use crate::types::{
    piece_material_cp, AnalysisColor, AnalysisPieceKind, BatteryPair, DiscoveredAttackMotif,
    ExchangeBreakdown, ForkMotif, HangingPieceMotif, PinMotif, SkewerMotif,
};

const ORTHO_DIRS: [(i8, i8); 4] = [(1, 0), (-1, 0), (0, 1), (0, -1)];
const DIAG_DIRS: [(i8, i8); 4] = [(1, 1), (1, -1), (-1, 1), (-1, -1)];

/// Extracts hanging or under-defended enemy-attacked pieces directly from SEE exchanges.
pub fn detect_hanging_pieces(exchanges: &[ExchangeBreakdown]) -> Vec<HangingPieceMotif> {
    let mut out = Vec::new();
    for ex in exchanges {
        if ex.target_kind == AnalysisPieceKind::King {
            continue;
        }
        let attackers = ex.attackers.len() as u8;
        let defenders = ex.defenders.len() as u8;
        if attackers > 0 && (defenders == 0 || ex.net_capture_gain_cp > 0) {
            out.push(HangingPieceMotif {
                square: ex.target_square.clone(),
                color: ex.target_color,
                kind: ex.target_kind,
                attackers,
                defenders,
                best_capture_gain_cp: ex.net_capture_gain_cp,
            });
        }
    }
    out
}

/// Scans all sliding rays for pins, skewers, discovered attacks, and aligned batteries.
pub fn detect_ray_motifs(
    board: &BoardState,
) -> (
    Vec<PinMotif>,
    Vec<SkewerMotif>,
    Vec<DiscoveredAttackMotif>,
    Vec<BatteryPair>,
) {
    let mut pins = Vec::new();
    let mut skewers = Vec::new();
    let mut discovered = Vec::new();
    let mut batteries = Vec::new();

    for color in [Color::White, Color::Black] {
        let sliders = [
            (PieceKind::Rook, &ORTHO_DIRS[..]),
            (PieceKind::Bishop, &DIAG_DIRS[..]),
            (PieceKind::Queen, &ORTHO_DIRS[..]),
            (PieceKind::Queen, &DIAG_DIRS[..]),
        ];

        for (slider_kind, dirs) in sliders {
            let bb = board.pieces(color, slider_kind);
            for slider_sq in bb {
                for &(df, dr) in dirs {
                    let ray = scan_ray(board, slider_sq, df, dr);
                    if ray.is_empty() {
                        continue;
                    }
                    let (sq1, p1_color, p1_kind) = ray[0];

                    // Case 1: Friendly front piece -> Battery (with matching slider) &/or Discovered attack
                    if p1_color == color {
                        if matches_ray_slider(p1_kind, df, dr) && slider_sq.index() < sq1.index() {
                            batteries.push(BatteryPair {
                                first_square: slider_sq.to_algebraic(),
                                second_square: sq1.to_algebraic(),
                                color: AnalysisColor::from(color),
                                ray_kind: ray_kind_label(df, dr).to_owned(),
                            });
                        }
                        if ray.len() >= 2 {
                            let (sq2, p2_color, p2_kind) = ray[1];
                            if p2_color != color
                                && (p2_kind == PieceKind::King || piece_material_cp(p2_kind) >= 300)
                            {
                                discovered.push(DiscoveredAttackMotif {
                                    blocker_square: sq1.to_algebraic(),
                                    blocker_kind: AnalysisPieceKind::from(p1_kind),
                                    blocker_color: AnalysisColor::from(color),
                                    battery_square: slider_sq.to_algebraic(),
                                    battery_kind: AnalysisPieceKind::from(slider_kind),
                                    target_square: sq2.to_algebraic(),
                                    target_kind: AnalysisPieceKind::from(p2_kind),
                                    is_discovered_check: p2_kind == PieceKind::King,
                                });
                            }
                        }
                        continue;
                    }

                    if ray.len() < 2 {
                        continue;
                    }
                    let (sq2, p2_color, p2_kind) = ray[1];

                    // Case 2: Both pieces belong to enemy -> Pin or Skewer
                    if p1_color != color && p2_color != color {
                        let v1 = piece_material_cp(p1_kind);
                        let v2 = piece_material_cp(p2_kind);
                        let v_slider = piece_material_cp(slider_kind);

                        if p2_kind == PieceKind::King || (v2 > v1 && v2 >= v_slider) {
                            pins.push(PinMotif {
                                pinner_square: slider_sq.to_algebraic(),
                                pinner_kind: AnalysisPieceKind::from(slider_kind),
                                pinner_color: AnalysisColor::from(color),
                                pinned_square: sq1.to_algebraic(),
                                pinned_kind: AnalysisPieceKind::from(p1_kind),
                                pinned_to_square: sq2.to_algebraic(),
                                pinned_to_kind: AnalysisPieceKind::from(p2_kind),
                                is_absolute: p2_kind == PieceKind::King,
                            });
                        } else if (p1_kind == PieceKind::King || p1_kind == PieceKind::Queen)
                            && v1 > v2
                        {
                            skewers.push(SkewerMotif {
                                attacker_square: slider_sq.to_algebraic(),
                                attacker_color: AnalysisColor::from(color),
                                attacker_kind: AnalysisPieceKind::from(slider_kind),
                                front_square: sq1.to_algebraic(),
                                front_kind: AnalysisPieceKind::from(p1_kind),
                                behind_square: sq2.to_algebraic(),
                                behind_kind: AnalysisPieceKind::from(p2_kind),
                            });
                        }
                    }
                }
            }
        }
    }

    (pins, skewers, discovered, batteries)
}

/// Detects piece forks (attacking >= 2 valuable or higher-value enemy targets).
pub fn detect_forks(board: &BoardState) -> Vec<ForkMotif> {
    let mut forks = Vec::new();
    let occ = board.all_occupancy();

    for idx in 0..64u8 {
        let Ok(sq) = Square::from_index(idx) else {
            continue;
        };
        let Some(piece) = board.piece_at(sq) else {
            continue;
        };
        if piece.kind == PieceKind::King {
            continue;
        }

        let attacks = piece_attacks_from(piece.color, piece.kind, sq, occ);
        let enemy_occ = board.occupancy_of(piece.color.opponent());
        let enemy_hits = attacks & enemy_occ;
        if enemy_hits.count() < 2 {
            continue;
        }

        let attacker_val = piece_material_cp(piece.kind);
        let mut valuable_targets = Vec::new();
        for target_sq in enemy_hits {
            let Some(target) = board.piece_at(target_sq) else {
                continue;
            };
            let target_val = piece_material_cp(target.kind);
            if target.kind == PieceKind::King || target_val > attacker_val || target_val >= 300 {
                valuable_targets.push(target_sq.to_algebraic());
            }
        }

        if valuable_targets.len() >= 2 {
            forks.push(ForkMotif {
                attacker_square: sq.to_algebraic(),
                attacker_color: AnalysisColor::from(piece.color),
                attacker_kind: AnalysisPieceKind::from(piece.kind),
                target_squares: valuable_targets,
            });
        }
    }

    forks
}

fn piece_attacks_from(color: Color, kind: PieceKind, sq: Square, occ: Bitboard) -> Bitboard {
    match kind {
        PieceKind::Pawn => pawn_attacks_from(color, sq),
        PieceKind::Knight => knight_attacks(sq),
        PieceKind::Bishop => bishop_attacks(sq, occ),
        PieceKind::Rook => rook_attacks(sq, occ),
        PieceKind::Queen => rook_attacks(sq, occ) | bishop_attacks(sq, occ),
        PieceKind::King => king_attacks(sq),
    }
}

fn scan_ray(board: &BoardState, origin: Square, df: i8, dr: i8) -> Vec<(Square, Color, PieceKind)> {
    let mut hits = Vec::new();
    let mut f = origin.file() as i8 + df;
    let mut r = origin.rank() as i8 + dr;
    while (0..8).contains(&f) && (0..8).contains(&r) {
        if let Ok(sq) = Square::from_coords(f as u8, r as u8) {
            if let Some(p) = board.piece_at(sq) {
                hits.push((sq, p.color, p.kind));
                if hits.len() == 3 {
                    break;
                }
            }
        }
        f += df;
        r += dr;
    }
    hits
}

fn matches_ray_slider(kind: PieceKind, df: i8, dr: i8) -> bool {
    let is_ortho = df == 0 || dr == 0;
    match kind {
        PieceKind::Queen => true,
        PieceKind::Rook => is_ortho,
        PieceKind::Bishop => !is_ortho,
        _ => false,
    }
}

fn ray_kind_label(df: i8, dr: i8) -> &'static str {
    if df == 0 {
        "file"
    } else if dr == 0 {
        "rank"
    } else {
        "diagonal"
    }
}
