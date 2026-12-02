//! Deterministic compile-time Zobrist hashing keys and incremental XOR helpers.

use crate::types::{CastlingRights, Color, PieceKind, Square};

const fn splitmix64(mut x: u64) -> u64 {
    x = x.wrapping_add(0x9E37_79B9_7F4A_7C15);
    let mut z = x;
    z = (z ^ (z >> 30)).wrapping_mul(0xBF58_476D_1CE4_E5B9);
    z = (z ^ (z >> 27)).wrapping_mul(0x94D0_49BB_1331_11EB);
    z ^ (z >> 31)
}

struct ZobristTables {
    pieces: [[[u64; 64]; 6]; 2],
    side_to_move: u64,
    castling: [u64; 16],
    ep_file: [u64; 8],
}

const fn build_zobrist_tables() -> ZobristTables {
    let mut seed = 0x5A17_C4E5_5B0A_2D19u64;
    let mut pieces = [[[0u64; 64]; 6]; 2];
    let mut color = 0;
    while color < 2 {
        let mut kind = 0;
        while kind < 6 {
            let mut sq = 0;
            while sq < 64 {
                seed = seed.wrapping_add(1);
                pieces[color][kind][sq] = splitmix64(seed);
                sq += 1;
            }
            kind += 1;
        }
        color += 1;
    }

    seed = seed.wrapping_add(1);
    let side_to_move = splitmix64(seed);

    let mut castling = [0u64; 16];
    let mut c = 0;
    while c < 16 {
        seed = seed.wrapping_add(1);
        castling[c] = splitmix64(seed);
        c += 1;
    }

    let mut ep_file = [0u64; 8];
    let mut f = 0;
    while f < 8 {
        seed = seed.wrapping_add(1);
        ep_file[f] = splitmix64(seed);
        f += 1;
    }

    ZobristTables {
        pieces,
        side_to_move,
        castling,
        ep_file,
    }
}

static TABLES: ZobristTables = build_zobrist_tables();

/// Returns the Zobrist key for a piece on `square`.
#[inline]
pub fn piece_key(color: Color, kind: PieceKind, square: Square) -> u64 {
    TABLES.pieces[color.index()][kind.index()][square.index() as usize]
}

/// Returns the Zobrist key toggled when Black is to move.
#[inline]
pub fn side_to_move_key() -> u64 {
    TABLES.side_to_move
}

/// Returns the Zobrist key for the 4-bit castling rights state.
#[inline]
pub fn castling_key(rights: CastlingRights) -> u64 {
    TABLES.castling[rights.bits() as usize]
}

/// Returns the Zobrist key for an active en passant file (`0..=7`).
#[inline]
pub fn ep_file_key(file: u8) -> u64 {
    TABLES.ep_file[(file & 7) as usize]
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn zobrist_runtime_table_generation_matches_static_tables() {
        let built = build_zobrist_tables();
        assert_eq!(built.side_to_move, side_to_move_key());
        assert_ne!(built.side_to_move, 0);
        for color in [Color::White, Color::Black] {
            for kind in [
                PieceKind::Pawn,
                PieceKind::Knight,
                PieceKind::Bishop,
                PieceKind::Rook,
                PieceKind::Queen,
                PieceKind::King,
            ] {
                for (idx, &built_key) in
                    built.pieces[color.index()][kind.index()].iter().enumerate()
                {
                    if let Ok(sq) = Square::from_index(idx as u8) {
                        assert_eq!(built_key, piece_key(color, kind, sq));
                    }
                }
            }
        }
        for (c, &built_key) in built.castling.iter().enumerate() {
            let rights = CastlingRights::from_bits(c as u8);
            assert_eq!(built_key, castling_key(rights));
        }
        for (f, &built_key) in built.ep_file.iter().enumerate() {
            assert_eq!(built_key, ep_file_key(f as u8));
        }
    }
}
