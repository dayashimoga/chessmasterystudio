//! FEN (Forsyth-Edwards Notation) parsing and serialization (`CHESS_RULES.md` §4.1).

use crate::attacks::is_king_in_check;
use crate::board::BoardState;
use crate::types::{CastlingRights, Color, PieceKind, Square, StudioError};

/// Maximum allowed byte length of a single FEN string (`1,024` bytes).
pub const MAX_FEN_BYTES: usize = 1024;

/// Parses a 6-field FEN string into a validated [`BoardState`].
pub fn parse_fen(fen: &str) -> Result<BoardState, StudioError> {
    if fen.len() > MAX_FEN_BYTES {
        return Err(StudioError::InvalidFen(
            "FEN exceeds maximum allowed length of 1,024 bytes".to_owned(),
        ));
    }
    let fields: Vec<&str> = fen.split_whitespace().collect();
    if fields.len() != 6 {
        return Err(StudioError::InvalidFen(format!(
            "expected 6 space-delimited fields, found {}",
            fields.len()
        )));
    }

    let mut board = BoardState::empty();

    // 1. Piece placement (rank 8 down to rank 1)
    let ranks: Vec<&str> = fields[0].split('/').collect();
    if ranks.len() != 8 {
        return Err(StudioError::InvalidFen(format!(
            "expected 8 rank groups, found {}",
            ranks.len()
        )));
    }

    for (r_idx, rank_str) in ranks.iter().enumerate() {
        let rank = 7u8 - (r_idx as u8);
        let mut file = 0u8;
        for ch in rank_str.chars() {
            if let Some(skip) = ch.to_digit(10) {
                let skip_u8 = skip as u8;
                if !(1..=8).contains(&skip_u8) || file + skip_u8 > 8 {
                    return Err(StudioError::InvalidFen(format!(
                        "invalid empty count '{ch}' in rank '{rank_str}'"
                    )));
                }
                file += skip_u8;
            } else {
                if file >= 8 {
                    return Err(StudioError::InvalidFen(format!(
                        "too many files in rank '{rank_str}'"
                    )));
                }
                let (color, kind) = parse_piece_char(ch)?;
                let sq = Square::from_coords(file, rank)?;
                board.place_new_piece(sq, color, kind)?;
                file += 1;
            }
        }
        if file != 8 {
            return Err(StudioError::InvalidFen(format!(
                "rank '{rank_str}' sums to {file} files instead of 8"
            )));
        }
    }

    // 2. Side to move
    let side = match fields[1] {
        "w" => Color::White,
        "b" => Color::Black,
        other => {
            return Err(StudioError::InvalidFen(format!(
                "invalid active color '{other}'"
            )));
        }
    };
    board.set_side_to_move(side);

    // 3. Castling rights
    let castling = if fields[2] == "-" {
        CastlingRights::NONE
    } else {
        let mut rights = CastlingRights::NONE;
        for ch in fields[2].chars() {
            let flag = match ch {
                'K' => CastlingRights::WHITE_KINGSIDE,
                'Q' => CastlingRights::WHITE_QUEENSIDE,
                'k' => CastlingRights::BLACK_KINGSIDE,
                'q' => CastlingRights::BLACK_QUEENSIDE,
                _ => {
                    return Err(StudioError::InvalidFen(format!(
                        "invalid castling char '{ch}'"
                    )));
                }
            };
            if rights.has(flag) {
                return Err(StudioError::InvalidFen(format!(
                    "duplicate castling char '{ch}'"
                )));
            }
            rights = rights.with(flag);
        }
        rights
    };
    board.set_castling_rights(castling);

    // 4. En passant target square
    let ep = if fields[3] == "-" {
        None
    } else {
        let sq = Square::from_algebraic(fields[3])
            .map_err(|_| StudioError::InvalidFen(format!("invalid EP square '{}'", fields[3])))?;
        if sq.rank() != 2 && sq.rank() != 5 {
            return Err(StudioError::InvalidFen(format!(
                "EP target '{}' must be on rank 3 or rank 6",
                fields[3]
            )));
        }
        Some(sq)
    };
    board.set_en_passant_target(ep);

    // 5. Halfmove clock & 6. Fullmove number
    let halfmove: u16 = fields[4]
        .parse()
        .map_err(|_| StudioError::InvalidFen(format!("invalid halfmove clock '{}'", fields[4])))?;
    let fullmove: u32 = fields[5]
        .parse()
        .map_err(|_| StudioError::InvalidFen(format!("invalid fullmove number '{}'", fields[5])))?;
    if fullmove == 0 {
        return Err(StudioError::InvalidFen(
            "fullmove number must be >= 1".to_owned(),
        ));
    }

    board.set_counters(halfmove, fullmove);
    board.verify_invariants()?;

    validate_castling_geometry(&board, castling)?;
    if let Some(ep_sq) = ep {
        validate_ep_geometry(&board, side, ep_sq)?;
    }
    if is_king_in_check(&board, side.opponent()) {
        return Err(StudioError::InvalidFen(
            "non-moving side king cannot already be in check".to_owned(),
        ));
    }

    Ok(board)
}

fn validate_castling_geometry(
    board: &BoardState,
    castling: CastlingRights,
) -> Result<(), StudioError> {
    let checks = [
        (CastlingRights::WHITE_KINGSIDE, Color::White, 4u8, 7u8, "K"),
        (CastlingRights::WHITE_QUEENSIDE, Color::White, 4u8, 0u8, "Q"),
        (
            CastlingRights::BLACK_KINGSIDE,
            Color::Black,
            60u8,
            63u8,
            "k",
        ),
        (
            CastlingRights::BLACK_QUEENSIDE,
            Color::Black,
            60u8,
            56u8,
            "q",
        ),
    ];

    for (flag, color, king_idx, rook_idx, label) in checks {
        if castling.has(flag) {
            let king_ok = matches!(
                board.piece_at(Square::from_index(king_idx)?),
                Some(p) if p.color == color && p.kind == PieceKind::King
            );
            let rook_ok = matches!(
                board.piece_at(Square::from_index(rook_idx)?),
                Some(p) if p.color == color && p.kind == PieceKind::Rook
            );
            if !king_ok || !rook_ok {
                return Err(StudioError::InvalidFen(format!(
                    "castling right '{label}' inconsistent with king/rook placement"
                )));
            }
        }
    }
    Ok(())
}

fn validate_ep_geometry(
    board: &BoardState,
    side_to_move: Color,
    ep_sq: Square,
) -> Result<(), StudioError> {
    let (expected_ep_rank, origin_rank, pushed_pawn_rank, pushed_color) = match side_to_move {
        Color::White => (5u8, 6u8, 4u8, Color::Black),
        Color::Black => (2u8, 1u8, 3u8, Color::White),
    };
    if ep_sq.rank() != expected_ep_rank {
        return Err(StudioError::InvalidFen(format!(
            "EP square '{ep_sq}' does not match active side to move"
        )));
    }
    let origin_sq = Square::from_coords(ep_sq.file(), origin_rank)?;
    if board.piece_at(ep_sq).is_some() || board.piece_at(origin_sq).is_some() {
        return Err(StudioError::InvalidFen(format!(
            "EP square '{ep_sq}' and origin '{origin_sq}' must be empty"
        )));
    }
    let pushed_sq = Square::from_coords(ep_sq.file(), pushed_pawn_rank)?;
    let has_pushed_pawn = matches!(
        board.piece_at(pushed_sq),
        Some(p) if p.color == pushed_color && p.kind == PieceKind::Pawn
    );
    if !has_pushed_pawn {
        return Err(StudioError::InvalidFen(format!(
            "EP target '{ep_sq}' requires opposing pawn on '{pushed_sq}'"
        )));
    }
    Ok(())
}

/// Serializes `board` to a canonical 6-field FEN string.
pub fn to_fen(board: &BoardState) -> String {
    let mut placement = String::with_capacity(64);
    for r_rev in 0..8u8 {
        let rank = 7 - r_rev;
        let mut empty_run = 0u8;
        for file in 0..8u8 {
            let sq = match Square::from_coords(file, rank) {
                Ok(s) => s,
                Err(_) => continue,
            };
            if let Some(piece) = board.piece_at(sq) {
                if empty_run > 0 {
                    placement.push(char::from(b'0' + empty_run));
                    empty_run = 0;
                }
                placement.push(piece.kind.fen_char(piece.color));
            } else {
                empty_run += 1;
            }
        }
        if empty_run > 0 {
            placement.push(char::from(b'0' + empty_run));
        }
        if rank > 0 {
            placement.push('/');
        }
    }

    let side = match board.side_to_move() {
        Color::White => 'w',
        Color::Black => 'b',
    };
    let castling = board.castling_rights().to_fen_str();
    let ep = board
        .en_passant_target()
        .map_or_else(|| "-".to_owned(), Square::to_algebraic);

    format!(
        "{placement} {side} {castling} {ep} {} {}",
        board.halfmove_clock(),
        board.fullmove_number()
    )
}

fn parse_piece_char(ch: char) -> Result<(Color, PieceKind), StudioError> {
    let color = if ch.is_ascii_uppercase() {
        Color::White
    } else {
        Color::Black
    };
    let kind = match ch.to_ascii_uppercase() {
        'P' => PieceKind::Pawn,
        'N' => PieceKind::Knight,
        'B' => PieceKind::Bishop,
        'R' => PieceKind::Rook,
        'Q' => PieceKind::Queen,
        'K' => PieceKind::King,
        _ => {
            return Err(StudioError::InvalidFen(format!(
                "invalid piece character '{ch}'"
            )));
        }
    };
    Ok((color, kind))
}
