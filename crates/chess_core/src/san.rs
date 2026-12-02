//! SAN (Standard Algebraic Notation) formatting and parsing (`CHESS_RULES.md` §4.2).

use crate::attacks::is_king_in_check;
use crate::board::BoardState;
use crate::movegen::{generate_legal_moves, CastleSide, LegalMove};
use crate::types::{PieceKind, StudioError};

/// Parses a SAN token (e.g. `"e4"`, `"Nf3"`, `"Rad1"`, `"exd8=Q#"`, `"O-O"`)
/// into a validated [`LegalMove`] on `board`.
pub fn parse_san(board: &BoardState, raw_san: &str) -> Result<LegalMove, StudioError> {
    let trimmed = raw_san.trim();
    if trimmed.is_empty() {
        return Err(StudioError::InvalidSan(raw_san.to_owned()));
    }

    // Strip optional trailing check/mate/annotation glyphs (`+`, `#`, `!`, `?`).
    let core = trimmed.trim_end_matches(['+', '#', '!', '?']);
    if core.is_empty() {
        return Err(StudioError::InvalidSan(raw_san.to_owned()));
    }

    let legal = generate_legal_moves(board)?;

    // 1. Castling
    if core == "O-O" || core == "0-0" {
        return legal
            .into_iter()
            .find(|m| m.castle == Some(CastleSide::Kingside))
            .ok_or_else(|| StudioError::InvalidSan(raw_san.to_owned()));
    }
    if core == "O-O-O" || core == "0-0-0" {
        return legal
            .into_iter()
            .find(|m| m.castle == Some(CastleSide::Queenside))
            .ok_or_else(|| StudioError::InvalidSan(raw_san.to_owned()));
    }

    // 2. Optional promotion suffix (`=Q` or trailing `Q` on pawn move)
    let (body, promotion) = parse_promotion_suffix(core, raw_san)?;

    // 3. Piece kind prefix
    let mut chars = body.chars();
    let first = chars
        .next()
        .ok_or_else(|| StudioError::InvalidSan(raw_san.to_owned()))?;
    let (piece_kind, rest) = match first {
        'N' => (PieceKind::Knight, chars.as_str()),
        'B' => (PieceKind::Bishop, chars.as_str()),
        'R' => (PieceKind::Rook, chars.as_str()),
        'Q' => (PieceKind::Queen, chars.as_str()),
        'K' => (PieceKind::King, chars.as_str()),
        'a'..='h' => (PieceKind::Pawn, body),
        _ => return Err(StudioError::InvalidSan(raw_san.to_owned())),
    };

    // 4. Destination square is always the final 2 characters of `rest`
    if rest.len() < 2 {
        return Err(StudioError::InvalidSan(raw_san.to_owned()));
    }
    let split_idx = rest.len() - 2;
    if !rest.is_char_boundary(split_idx) {
        return Err(StudioError::InvalidSan(raw_san.to_owned()));
    }
    let prefix = &rest[..split_idx];
    let dest_str = &rest[split_idx..];
    let dest_sq = crate::types::Square::from_algebraic(dest_str)
        .map_err(|_| StudioError::InvalidSan(raw_san.to_owned()))?;

    // 5. Parse optional capture marker `'x'` and origin disambiguation from `prefix`
    let has_capture_marker = prefix.ends_with('x');
    let disambig = if has_capture_marker {
        &prefix[..prefix.len() - 1]
    } else {
        prefix
    };

    if piece_kind == PieceKind::Pawn {
        // Pawns: quiet move has empty disambig and NO 'x'; capture has 1-char file and 'x'.
        let matches: Vec<LegalMove> = if has_capture_marker {
            if disambig.len() != 1 {
                return Err(StudioError::InvalidSan(raw_san.to_owned()));
            }
            let file_byte = disambig.as_bytes()[0];
            if !(b'a'..=b'h').contains(&file_byte) {
                return Err(StudioError::InvalidSan(raw_san.to_owned()));
            }
            let origin_file = file_byte - b'a';
            legal
                .into_iter()
                .filter(|m| {
                    m.piece == PieceKind::Pawn
                        && m.to == dest_sq
                        && m.from.file() == origin_file
                        && m.capture_square.is_some()
                        && m.promotion == promotion
                })
                .collect()
        } else {
            if !disambig.is_empty() {
                return Err(StudioError::InvalidSan(raw_san.to_owned()));
            }
            legal
                .into_iter()
                .filter(|m| {
                    m.piece == PieceKind::Pawn
                        && m.to == dest_sq
                        && m.capture_square.is_none()
                        && m.promotion == promotion
                })
                .collect()
        };

        return match matches.len() {
            1 => Ok(matches[0]),
            0 => Err(StudioError::InvalidSan(raw_san.to_owned())),
            _ => Err(StudioError::AmbiguousSan(raw_san.to_owned())),
        };
    }

    // Non-pawn piece cannot carry a pawn promotion suffix
    if promotion.is_some() {
        return Err(StudioError::InvalidSan(raw_san.to_owned()));
    }

    let (req_file, req_rank) = parse_disambiguation(disambig, raw_san)?;
    let matches: Vec<LegalMove> = legal
        .into_iter()
        .filter(|m| {
            m.piece == piece_kind
                && m.castle.is_none()
                && m.to == dest_sq
                && req_file.is_none_or(|f| m.from.file() == f)
                && req_rank.is_none_or(|r| m.from.rank() == r)
                && (m.capture_square.is_some() == has_capture_marker)
        })
        .collect();

    match matches.len() {
        1 => Ok(matches[0]),
        0 => Err(StudioError::InvalidSan(raw_san.to_owned())),
        _ => Err(StudioError::AmbiguousSan(raw_san.to_owned())),
    }
}

fn parse_promotion_suffix<'a>(
    core: &'a str,
    raw_san: &str,
) -> Result<(&'a str, Option<PieceKind>), StudioError> {
    if let Some(eq_idx) = core.find('=') {
        let promo_str = &core[eq_idx + 1..];
        if promo_str.len() != 1 {
            return Err(StudioError::InvalidSan(raw_san.to_owned()));
        }
        let kind = parse_promo_char(promo_str.as_bytes()[0], raw_san)?;
        return Ok((&core[..eq_idx], Some(kind)));
    }
    // Support compact PGN forms without '=' such as "e8Q"
    let bytes = core.as_bytes();
    if let Some(&last) = bytes.last() {
        if matches!(last, b'Q' | b'R' | b'B' | b'N') && core.len() >= 3 {
            let kind = parse_promo_char(last, raw_san)?;
            return Ok((&core[..core.len() - 1], Some(kind)));
        }
    }
    Ok((core, None))
}

fn parse_promo_char(b: u8, raw_san: &str) -> Result<PieceKind, StudioError> {
    match b {
        b'Q' => Ok(PieceKind::Queen),
        b'R' => Ok(PieceKind::Rook),
        b'B' => Ok(PieceKind::Bishop),
        b'N' => Ok(PieceKind::Knight),
        _ => Err(StudioError::InvalidSan(raw_san.to_owned())),
    }
}

fn parse_disambiguation(
    disambig: &str,
    raw_san: &str,
) -> Result<(Option<u8>, Option<u8>), StudioError> {
    let bytes = disambig.as_bytes();
    match bytes.len() {
        0 => Ok((None, None)),
        1 => {
            let b = bytes[0];
            if (b'a'..=b'h').contains(&b) {
                Ok((Some(b - b'a'), None))
            } else if (b'1'..=b'8').contains(&b) {
                Ok((None, Some(b - b'1')))
            } else {
                Err(StudioError::InvalidSan(raw_san.to_owned()))
            }
        }
        2 => {
            let f = bytes[0];
            let r = bytes[1];
            if (b'a'..=b'h').contains(&f) && (b'1'..=b'8').contains(&r) {
                Ok((Some(f - b'a'), Some(r - b'1')))
            } else {
                Err(StudioError::InvalidSan(raw_san.to_owned()))
            }
        }
        _ => Err(StudioError::InvalidSan(raw_san.to_owned())),
    }
}

/// Formats `mv` in canonical FIDE Standard Algebraic Notation (SAN),
/// using minimal file/rank disambiguation and `+` / `#` check/mate suffixes.
pub fn format_san(
    board_before: &BoardState,
    mv: LegalMove,
    board_after: &BoardState,
    legal_moves_before: &[LegalMove],
) -> Result<String, StudioError> {
    let mut san = String::with_capacity(8);

    match mv.castle {
        Some(CastleSide::Kingside) => san.push_str("O-O"),
        Some(CastleSide::Queenside) => san.push_str("O-O-O"),
        None => {
            if mv.piece == PieceKind::Pawn {
                if mv.capture_square.is_some() {
                    san.push(char::from(b'a' + mv.from.file()));
                    san.push('x');
                }
                san.push_str(&mv.to.to_algebraic());
                if let Some(promo) = mv.promotion {
                    san.push('=');
                    san.push(piece_letter(promo));
                }
            } else {
                san.push(piece_letter(mv.piece));

                // Minimal disambiguation among other legal moves of the same piece kind to `mv.to`
                let ambiguous: Vec<&LegalMove> = legal_moves_before
                    .iter()
                    .filter(|other| {
                        other.piece == mv.piece && other.to == mv.to && other.from != mv.from
                    })
                    .collect();

                if !ambiguous.is_empty() {
                    let same_file = ambiguous.iter().any(|o| o.from.file() == mv.from.file());
                    let same_rank = ambiguous.iter().any(|o| o.from.rank() == mv.from.rank());
                    if !same_file {
                        san.push(char::from(b'a' + mv.from.file()));
                    } else if !same_rank {
                        san.push(char::from(b'1' + mv.from.rank()));
                    } else {
                        san.push(char::from(b'a' + mv.from.file()));
                        san.push(char::from(b'1' + mv.from.rank()));
                    }
                }

                if mv.capture_square.is_some() {
                    san.push('x');
                }
                san.push_str(&mv.to.to_algebraic());
            }
        }
    }

    if is_king_in_check(board_after, board_after.side_to_move()) {
        if generate_legal_moves(board_after)?.is_empty() {
            san.push('#');
        } else {
            san.push('+');
        }
    }

    let _ = board_before;
    Ok(san)
}

#[inline]
const fn piece_letter(kind: PieceKind) -> char {
    match kind {
        PieceKind::Pawn => 'P',
        PieceKind::Knight => 'N',
        PieceKind::Bishop => 'B',
        PieceKind::Rook => 'R',
        PieceKind::Queen => 'Q',
        PieceKind::King => 'K',
    }
}
