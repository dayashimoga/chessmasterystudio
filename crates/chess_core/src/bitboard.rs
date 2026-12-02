//! 64-bit bitboard representation, square masks, and precomputed attack/ray tables.

use core::ops::{BitAnd, BitAndAssign, BitOr, BitOrAssign, BitXor, BitXorAssign, Not};

use crate::types::Square;

/// 64-bit board mask (`bit 0 = a1`, `bit 63 = h8`).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Default)]
pub struct Bitboard(pub u64);

impl Bitboard {
    /// Empty board mask.
    pub const EMPTY: Self = Self(0);
    /// All 64 squares set.
    pub const ALL: Self = Self(u64::MAX);

    /// File A mask (`a1..a8`).
    pub const FILE_A: Self = Self(0x0101_0101_0101_0101);
    /// File B mask (`b1..b8`).
    pub const FILE_B: Self = Self(0x0202_0202_0202_0202);
    /// File G mask (`g1..g8`).
    pub const FILE_G: Self = Self(0x4040_4040_4040_4040);
    /// File H mask (`h1..h8`).
    pub const FILE_H: Self = Self(0x8080_8080_8080_8080);

    /// Rank 1 mask (`a1..h1`).
    pub const RANK_1: Self = Self(0x0000_0000_0000_00FF);
    /// Rank 2 mask (`a2..h2`).
    pub const RANK_2: Self = Self(0x0000_0000_0000_FF00);
    /// Rank 4 mask (`a4..h4`).
    pub const RANK_4: Self = Self(0x0000_0000_FF00_0000);
    /// Rank 5 mask (`a5..h5`).
    pub const RANK_5: Self = Self(0x0000_00FF_0000_0000);
    /// Rank 7 mask (`a7..h7`).
    pub const RANK_7: Self = Self(0x00FF_0000_0000_0000);
    /// Rank 8 mask (`a8..h8`).
    pub const RANK_8: Self = Self(0xFF00_0000_0000_0000);

    /// Light-square mask (`h1` is light, `a1` is dark).
    pub const LIGHT_SQUARES: Self = Self(0x55AA_55AA_55AA_55AA);
    /// Dark-square mask.
    pub const DARK_SQUARES: Self = Self(0xAA55_AA55_AA55_AA55);

    const NOT_FILE_A: u64 = !Self::FILE_A.0;
    const NOT_FILE_H: u64 = !Self::FILE_H.0;
    const NOT_FILE_AB: u64 = !(Self::FILE_A.0 | Self::FILE_B.0);
    const NOT_FILE_GH: u64 = !(Self::FILE_G.0 | Self::FILE_H.0);

    /// Returns a bitboard with only `sq` set.
    #[inline]
    pub const fn from_square(sq: Square) -> Self {
        Self(1u64 << sq.index())
    }

    /// Returns the file mask for `file` (`0..=7`).
    #[inline]
    pub const fn file_mask(file: u8) -> Self {
        Self(Self::FILE_A.0 << (file & 7))
    }

    /// Returns the rank mask for `rank` (`0..=7`).
    #[inline]
    pub const fn rank_mask(rank: u8) -> Self {
        Self(Self::RANK_1.0 << ((rank & 7) * 8))
    }

    /// Returns the underlying `u64` value.
    #[inline]
    pub const fn raw(self) -> u64 {
        self.0
    }

    /// Returns true if no bits are set.
    #[inline]
    pub const fn is_empty(self) -> bool {
        self.0 == 0
    }

    /// Returns the population count (number of set bits).
    #[inline]
    pub const fn count(self) -> u32 {
        self.0.count_ones()
    }

    /// Returns true if `sq` is set in this bitboard.
    #[inline]
    pub const fn contains(self, sq: Square) -> bool {
        (self.0 & (1u64 << sq.index())) != 0
    }

    /// Returns a new bitboard with `sq` set.
    #[inline]
    pub const fn with(self, sq: Square) -> Self {
        Self(self.0 | (1u64 << sq.index()))
    }

    /// Returns a new bitboard with `sq` cleared.
    #[inline]
    pub const fn without(self, sq: Square) -> Self {
        Self(self.0 & !(1u64 << sq.index()))
    }

    /// Returns the least-significant set square without mutating `self`.
    #[inline]
    pub const fn lsb(self) -> Option<Square> {
        if self.0 == 0 {
            None
        } else {
            Square::from_index_opt(self.0.trailing_zeros() as u8)
        }
    }

    /// Pops and returns the least-significant set square.
    #[inline]
    pub fn pop_lsb(&mut self) -> Option<Square> {
        let sq = self.lsb()?;
        self.0 &= self.0 - 1;
        Some(sq)
    }

    /// Shifts all bits one rank north (`+8`).
    #[inline]
    pub const fn north(self) -> Self {
        Self(self.0 << 8)
    }

    /// Shifts all bits one rank south (`-8`).
    #[inline]
    pub const fn south(self) -> Self {
        Self(self.0 >> 8)
    }

    /// Shifts all bits one file east (`+1`), masking out file H wrap-around.
    #[inline]
    pub const fn east(self) -> Self {
        Self((self.0 & Self::NOT_FILE_H) << 1)
    }

    /// Shifts all bits one file west (`-1`), masking out file A wrap-around.
    #[inline]
    pub const fn west(self) -> Self {
        Self((self.0 & Self::NOT_FILE_A) >> 1)
    }

    /// Shifts north-east (`+9`) without wrap-around.
    #[inline]
    pub const fn north_east(self) -> Self {
        Self((self.0 & Self::NOT_FILE_H) << 9)
    }

    /// Shifts north-west (`+7`) without wrap-around.
    #[inline]
    pub const fn north_west(self) -> Self {
        Self((self.0 & Self::NOT_FILE_A) << 7)
    }

    /// Shifts south-east (`-7`) without wrap-around.
    #[inline]
    pub const fn south_east(self) -> Self {
        Self((self.0 & Self::NOT_FILE_H) >> 7)
    }

    /// Shifts south-west (`-9`) without wrap-around.
    #[inline]
    pub const fn south_west(self) -> Self {
        Self((self.0 & Self::NOT_FILE_A) >> 9)
    }

    /// Iterates over all set squares in ascending index order.
    #[inline]
    pub const fn iter(self) -> BitboardIter {
        BitboardIter(self)
    }
}

/// Iterator yielding set [`Square`] values in ascending index order.
pub struct BitboardIter(Bitboard);

impl Iterator for BitboardIter {
    type Item = Square;

    #[inline]
    fn next(&mut self) -> Option<Self::Item> {
        self.0.pop_lsb()
    }
}

impl IntoIterator for Bitboard {
    type Item = Square;
    type IntoIter = BitboardIter;

    #[inline]
    fn into_iter(self) -> Self::IntoIter {
        self.iter()
    }
}

impl BitAnd for Bitboard {
    type Output = Self;
    #[inline]
    fn bitand(self, rhs: Self) -> Self::Output {
        Self(self.0 & rhs.0)
    }
}

impl BitAndAssign for Bitboard {
    #[inline]
    fn bitand_assign(&mut self, rhs: Self) {
        self.0 &= rhs.0;
    }
}

impl BitOr for Bitboard {
    type Output = Self;
    #[inline]
    fn bitor(self, rhs: Self) -> Self::Output {
        Self(self.0 | rhs.0)
    }
}

impl BitOrAssign for Bitboard {
    #[inline]
    fn bitor_assign(&mut self, rhs: Self) {
        self.0 |= rhs.0;
    }
}

impl BitXor for Bitboard {
    type Output = Self;
    #[inline]
    fn bitxor(self, rhs: Self) -> Self::Output {
        Self(self.0 ^ rhs.0)
    }
}

impl BitXorAssign for Bitboard {
    #[inline]
    fn bitxor_assign(&mut self, rhs: Self) {
        self.0 ^= rhs.0;
    }
}

impl Not for Bitboard {
    type Output = Self;
    #[inline]
    fn not(self) -> Self::Output {
        Self(!self.0)
    }
}

const fn compute_knight_attacks(idx: usize) -> u64 {
    let bb = 1u64 << idx;
    let nne = (bb & Bitboard::NOT_FILE_H) << 17;
    let nnw = (bb & Bitboard::NOT_FILE_A) << 15;
    let nee = (bb & Bitboard::NOT_FILE_GH) << 10;
    let nww = (bb & Bitboard::NOT_FILE_AB) << 6;
    let sse = (bb & Bitboard::NOT_FILE_H) >> 15;
    let ssw = (bb & Bitboard::NOT_FILE_A) >> 17;
    let see = (bb & Bitboard::NOT_FILE_GH) >> 6;
    let sww = (bb & Bitboard::NOT_FILE_AB) >> 10;
    nne | nnw | nee | nww | sse | ssw | see | sww
}

const fn compute_king_attacks(idx: usize) -> u64 {
    let bb = Bitboard(1u64 << idx);
    let horiz = bb.east().0 | bb.west().0;
    let band = bb.0 | horiz;
    horiz | (band << 8) | (band >> 8)
}

const fn build_knight_table() -> [u64; 64] {
    let mut table = [0u64; 64];
    let mut i = 0;
    while i < 64 {
        table[i] = compute_knight_attacks(i);
        i += 1;
    }
    table
}

const fn build_king_table() -> [u64; 64] {
    let mut table = [0u64; 64];
    let mut i = 0;
    while i < 64 {
        table[i] = compute_king_attacks(i);
        i += 1;
    }
    table
}

const fn compute_between_mask(a: usize, b: usize) -> u64 {
    let af = (a & 7) as i8;
    let ar = (a >> 3) as i8;
    let bf = (b & 7) as i8;
    let br = (b >> 3) as i8;
    let df = bf - af;
    let dr = br - ar;

    if a == b {
        return 0;
    }
    let aligned = df == 0 || dr == 0 || df.abs() == dr.abs();
    if !aligned {
        return 0;
    }

    let step_f = df.signum();
    let step_r = dr.signum();
    let mut f = af + step_f;
    let mut r = ar + step_r;
    let mut mask = 0u64;
    while f != bf || r != br {
        let sq = ((r as u8) << 3) | (f as u8);
        mask |= 1u64 << sq;
        f += step_f;
        r += step_r;
    }
    mask
}

const fn build_between_table() -> [[u64; 64]; 64] {
    let mut table = [[0u64; 64]; 64];
    let mut a = 0;
    while a < 64 {
        let mut b = 0;
        while b < 64 {
            table[a][b] = compute_between_mask(a, b);
            b += 1;
        }
        a += 1;
    }
    table
}

static KNIGHT_ATTACKS: [u64; 64] = build_knight_table();
static KING_ATTACKS: [u64; 64] = build_king_table();
static BETWEEN_SQUARES: [[u64; 64]; 64] = build_between_table();

/// Returns precomputed pseudo-legal knight attack mask from `sq`.
#[inline]
pub fn knight_attacks(sq: Square) -> Bitboard {
    Bitboard(KNIGHT_ATTACKS[sq.index() as usize])
}

/// Returns precomputed pseudo-legal king attack mask from `sq`.
#[inline]
pub fn king_attacks(sq: Square) -> Bitboard {
    Bitboard(KING_ATTACKS[sq.index() as usize])
}

/// Returns the mask of squares strictly between `a` and `b` if they share a
/// rank, file, or diagonal, or `Bitboard::EMPTY` otherwise.
#[inline]
pub fn between_squares(a: Square, b: Square) -> Bitboard {
    Bitboard(BETWEEN_SQUARES[a.index() as usize][b.index() as usize])
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn bitboard_operators_and_const_table_builders_match_runtime() {
        let mut a = Bitboard(0b1010);
        let b = Bitboard(0b1100);
        assert_eq!((a ^ b).0, 0b0110);
        a ^= b;
        assert_eq!(a.0, 0b0110);
        assert_eq!((!Bitboard::EMPTY).0, u64::MAX);

        let knights = build_knight_table();
        let kings = build_king_table();
        let between = build_between_table();
        assert_eq!(knights, KNIGHT_ATTACKS);
        assert_eq!(kings, KING_ATTACKS);
        assert_eq!(between, BETWEEN_SQUARES);
    }
}
