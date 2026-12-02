//! Bounded PGN (Portable Game Notation) parser and serializer (`CHESS_RULES.md` §4.3, `SECURITY.md`).

use crate::fen::to_fen;
use crate::san::parse_san;
use crate::session::{GameSession, MoveIntent, NodeId};
use crate::types::{Color, StudioError};

/// Maximum allowed byte size of a single PGN game (`2 MB`).
pub const MAX_PGN_BYTES: usize = 2 * 1024 * 1024;
/// Maximum allowed RAV `( ... )` variation nesting depth (`32` levels).
pub const MAX_RAV_DEPTH: usize = 32;
/// Maximum allowed plies along any single branch (`2,000` plies).
pub const MAX_BRANCH_PLIES: usize = 2_000;

const STANDARD_START_FEN: &str = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1";
const SEVEN_TAG_ROSTER: [&str; 7] = ["Event", "Site", "Date", "Round", "White", "Black", "Result"];

/// PGN game termination marker.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum PgnResult {
    /// White won (`1-0`).
    WhiteWin,
    /// Black won (`0-1`).
    BlackWin,
    /// Draw (`1/2-1/2`).
    Draw,
    /// Ongoing / unknown (`*`).
    Ongoing,
}

impl PgnResult {
    /// Parses a PGN termination marker token.
    pub fn from_token(token: &str) -> Option<Self> {
        match token {
            "1-0" => Some(Self::WhiteWin),
            "0-1" => Some(Self::BlackWin),
            "1/2-1/2" => Some(Self::Draw),
            "*" => Some(Self::Ongoing),
            _ => None,
        }
    }

    /// Formats as canonical PGN result string.
    pub const fn as_str(self) -> &'static str {
        match self {
            Self::WhiteWin => "1-0",
            Self::BlackWin => "0-1",
            Self::Draw => "1/2-1/2",
            Self::Ongoing => "*",
        }
    }
}

/// Parsed PGN game holding ordered headers, variation-tree [`GameSession`], and result.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PgnGame {
    /// Ordered `(tag_name, tag_value)` pairs.
    pub headers: Vec<(String, String)>,
    /// Authoritative game session with mainline + RAV variations + comments + NAGs.
    pub session: GameSession,
    /// Game termination result.
    pub result: PgnResult,
}

impl PgnGame {
    /// Returns the value for header `key`, if present.
    pub fn header(&self, key: &str) -> Option<&str> {
        self.headers
            .iter()
            .find(|(k, _)| k == key)
            .map(|(_, v)| v.as_str())
    }

    /// Serializes this [`PgnGame`] to canonical PGN text.
    pub fn to_pgn(&self) -> Result<String, StudioError> {
        serialize_pgn(self)
    }
}

struct RavFrame {
    return_node: NodeId,
    prev_parent: NodeId,
    branch_plies: usize,
    can_branch: bool,
}

#[derive(Debug, Clone, PartialEq, Eq)]
enum Token {
    Comment(String),
    LParen,
    RParen,
    Nag(u8),
    Result(PgnResult),
    MoveNumber,
    Word(String),
}

struct SpannedToken {
    token: Token,
    line: usize,
    col: usize,
}

/// Parses a single PGN game string with strict byte, RAV depth, and branch-ply bounds.
pub fn parse_pgn(input: &str) -> Result<PgnGame, StudioError> {
    if input.len() > MAX_PGN_BYTES {
        return Err(StudioError::PgnLimitExceeded(
            "PGN input exceeds 2 MB single-game limit",
        ));
    }

    let (headers, rest_offset, start_line, start_col) = parse_headers(input)?;
    let fen_header = headers
        .iter()
        .find(|(k, _)| k == "FEN")
        .map(|(_, v)| v.as_str());

    let mut session = match fen_header {
        Some(fen) => GameSession::from_fen(fen)?,
        None => GameSession::new()?,
    };

    let header_result = headers
        .iter()
        .find(|(k, _)| k == "Result")
        .and_then(|(_, v)| PgnResult::from_token(v.trim()));

    let tokens = tokenize_movetext(&input[rest_offset..], start_line, start_col)?;

    let mut rav_stack: Vec<RavFrame> = Vec::new();
    let mut last_move_parent = NodeId(0);
    let mut branch_plies = 0usize;
    let mut can_branch = false;
    let mut movetext_result: Option<PgnResult> = None;

    for spanned in tokens {
        let line = spanned.line;
        let col = spanned.col;
        match spanned.token {
            Token::MoveNumber => {}
            Token::Comment(text) => {
                let target = session.current_node_id();
                session.append_comment(session.epoch(), target, &text)?;
            }
            Token::Nag(nag) => {
                let target = session.current_node_id();
                session.add_nag(session.epoch(), target, nag)?;
            }
            Token::LParen => {
                if rav_stack.len() >= MAX_RAV_DEPTH {
                    return Err(StudioError::PgnLimitExceeded(
                        "PGN variation nesting exceeds maximum depth of 32",
                    ));
                }
                let cur = session.current_node_id();
                if !can_branch || cur == NodeId(0) || session.node(cur)?.parent.is_none() {
                    return Err(StudioError::InvalidPgn {
                        line,
                        col,
                        message: "unexpected '(' with no preceding move to branch from".to_owned(),
                    });
                }
                rav_stack.push(RavFrame {
                    return_node: cur,
                    prev_parent: last_move_parent,
                    branch_plies,
                    can_branch,
                });
                session.jump_to_node(session.epoch(), last_move_parent)?;
                branch_plies = branch_plies.saturating_sub(1);
                can_branch = false;
            }
            Token::RParen => {
                let Some(frame) = rav_stack.pop() else {
                    return Err(StudioError::InvalidPgn {
                        line,
                        col,
                        message: "unmatched ')' in PGN movetext".to_owned(),
                    });
                };
                session.jump_to_node(session.epoch(), frame.return_node)?;
                last_move_parent = frame.prev_parent;
                branch_plies = frame.branch_plies;
                can_branch = frame.can_branch;
            }
            Token::Result(res) => {
                if !rav_stack.is_empty() {
                    return Err(StudioError::InvalidPgn {
                        line,
                        col,
                        message: "game result marker inside unclosed variation".to_owned(),
                    });
                }
                movetext_result = Some(res);
                break;
            }
            Token::Word(word) => {
                if branch_plies >= MAX_BRANCH_PLIES {
                    return Err(StudioError::PgnLimitExceeded(
                        "PGN branch exceeds maximum of 2,000 plies",
                    ));
                }
                // Split optional trailing symbolic annotations (!, ?, !!, ??, !?, ?!)
                let (san_part, suffix_nag) = split_symbolic_nag(&word);
                let mv =
                    parse_san(session.board(), san_part).map_err(|e| StudioError::InvalidPgn {
                        line,
                        col,
                        message: format!("invalid move '{word}': {e:?}"),
                    })?;
                let prev = session.current_node_id();
                session.apply_move(MoveIntent {
                    expected_epoch: session.epoch(),
                    from: mv.from,
                    to: mv.to,
                    promotion: mv.promotion,
                })?;
                last_move_parent = prev;
                branch_plies += 1;
                can_branch = true;
                if let Some(nag) = suffix_nag {
                    let target = session.current_node_id();
                    session.add_nag(session.epoch(), target, nag)?;
                }
            }
        }
    }

    if !rav_stack.is_empty() {
        return Err(StudioError::InvalidPgn {
            line: start_line,
            col: start_col,
            message: "unclosed '(' variation at end of PGN".to_owned(),
        });
    }

    // Rewind current node cleanly to root after parsing
    if session.current_node_id() != NodeId(0) {
        session.jump_to_node(session.epoch(), NodeId(0))?;
    }

    let result = movetext_result
        .or(header_result)
        .unwrap_or(PgnResult::Ongoing);

    Ok(PgnGame {
        headers,
        session,
        result,
    })
}

/// Serializes a [`PgnGame`] into canonical PGN with 7-tag roster, variations, comments, and NAGs.
pub fn serialize_pgn(game: &PgnGame) -> Result<String, StudioError> {
    let mut out = String::new();

    // 1. Emit 7-tag roster in canonical order (defaulting missing tags to "?" or result)
    for &tag in &SEVEN_TAG_ROSTER {
        let val = game.header(tag).unwrap_or(if tag == "Result" {
            game.result.as_str()
        } else {
            "?"
        });
        out.push_str(&format!("[{tag} \"{}\"]\n", escape_tag_value(val)));
    }

    // Emit SetUp/FEN automatically if root position differs from standard starting position
    let root_fen = to_fen(&game.session.node(NodeId(0))?.board);
    let non_standard_start = root_fen != STANDARD_START_FEN;
    if non_standard_start {
        let setup_val = game.header("SetUp").unwrap_or("1");
        let fen_val = game.header("FEN").unwrap_or(&root_fen);
        out.push_str(&format!("[SetUp \"{}\"]\n", escape_tag_value(setup_val)));
        out.push_str(&format!("[FEN \"{}\"]\n", escape_tag_value(fen_val)));
    }

    // Emit remaining custom headers (excluding 7TR + SetUp/FEN already emitted)
    for (k, v) in &game.headers {
        if SEVEN_TAG_ROSTER.contains(&k.as_str())
            || (non_standard_start && (k == "SetUp" || k == "FEN"))
        {
            continue;
        }
        out.push_str(&format!("[{k} \"{}\"]\n", escape_tag_value(v)));
    }
    out.push('\n');

    // 2. Emit movetext traversing mainline iteratively (variations bounded by MAX_RAV_DEPTH)
    let mut tokens = Vec::new();
    let root = game.session.node(NodeId(0))?;
    if let Some(comment) = &root.comment {
        tokens.push(format!("{{{}}}", sanitize_comment(comment)));
    }
    emit_branch_tokens(&game.session, NodeId(0), true, &mut tokens)?;
    tokens.push(game.result.as_str().to_owned());

    out.push_str(&tokens.join(" "));
    out.push('\n');
    Ok(out)
}

fn emit_branch_tokens(
    session: &GameSession,
    parent_id: NodeId,
    force_move_number: bool,
    out: &mut Vec<String>,
) -> Result<(), StudioError> {
    let mut cursor = parent_id;
    let mut need_num = force_move_number;

    loop {
        let parent_node = session.node(cursor)?;
        let Some(&main_child_id) = parent_node.children.first() else {
            break;
        };
        let child = session.node(main_child_id)?;
        let side_moved = parent_node.board.side_to_move();
        let fullmove = parent_node.board.fullmove_number();
        let san = child.san.as_deref().unwrap_or("");

        if side_moved == Color::White {
            out.push(format!("{fullmove}. {san}"));
            need_num = false;
        } else if need_num {
            out.push(format!("{fullmove}... {san}"));
            need_num = false;
        } else {
            out.push(san.to_owned());
        }

        for &nag in &child.nags {
            out.push(format!("${nag}"));
        }
        if let Some(comment) = &child.comment {
            out.push(format!("{{{}}}", sanitize_comment(comment)));
            need_num = true;
        }

        // Emit sibling variations branching off `parent_node` alongside `main_child_id`
        for &alt_child_id in parent_node.children.iter().skip(1) {
            let alt = session.node(alt_child_id)?;
            let alt_san = alt.san.as_deref().unwrap_or("");
            let mut var_tokens = Vec::new();
            if side_moved == Color::White {
                var_tokens.push(format!("{fullmove}. {alt_san}"));
            } else {
                var_tokens.push(format!("{fullmove}... {alt_san}"));
            }
            for &nag in &alt.nags {
                var_tokens.push(format!("${nag}"));
            }
            if let Some(comment) = &alt.comment {
                var_tokens.push(format!("{{{}}}", sanitize_comment(comment)));
            }
            emit_branch_tokens(session, alt_child_id, false, &mut var_tokens)?;
            out.push(format!("({})", var_tokens.join(" ")));
            need_num = true;
        }

        cursor = main_child_id;
    }

    Ok(())
}

fn escape_tag_value(val: &str) -> String {
    val.replace('\\', "\\\\").replace('"', "\\\"")
}

fn sanitize_comment(comment: &str) -> String {
    comment.replace('{', "(").replace('}', ")")
}

fn split_symbolic_nag(word: &str) -> (&str, Option<u8>) {
    let suffixes = [
        ("!!", 3u8),
        ("??", 4u8),
        ("!?", 5u8),
        ("?!", 6u8),
        ("!", 1u8),
        ("?", 2u8),
    ];
    for (sfx, nag) in suffixes {
        if let Some(stripped) = word.strip_suffix(sfx) {
            if !stripped.is_empty() {
                return (stripped, Some(nag));
            }
        }
    }
    (word, None)
}

#[allow(clippy::type_complexity)]
fn parse_headers(input: &str) -> Result<(Vec<(String, String)>, usize, usize, usize), StudioError> {
    let bytes = input.as_bytes();
    let mut i = 0usize;
    let mut line = 1usize;
    let mut col = 1usize;
    let mut headers = Vec::new();

    let advance = |idx: &mut usize, l: &mut usize, c: &mut usize| {
        if bytes[*idx] == b'\n' {
            *l += 1;
            *c = 1;
        } else {
            *c += 1;
        }
        *idx += 1;
    };

    loop {
        while i < bytes.len() && bytes[i].is_ascii_whitespace() {
            advance(&mut i, &mut line, &mut col);
        }
        if i >= bytes.len() || bytes[i] != b'[' {
            break;
        }

        let tag_line = line;
        let tag_col = col;
        advance(&mut i, &mut line, &mut col); // skip '['

        while i < bytes.len() && bytes[i].is_ascii_whitespace() {
            advance(&mut i, &mut line, &mut col);
        }

        let key_start = i;
        while i < bytes.len()
            && !bytes[i].is_ascii_whitespace()
            && bytes[i] != b'"'
            && bytes[i] != b']'
        {
            advance(&mut i, &mut line, &mut col);
        }
        let key = input[key_start..i].to_owned();
        if key.is_empty() {
            return Err(StudioError::InvalidPgn {
                line: tag_line,
                col: tag_col,
                message: "empty tag name in PGN header".to_owned(),
            });
        }

        while i < bytes.len() && bytes[i].is_ascii_whitespace() {
            advance(&mut i, &mut line, &mut col);
        }
        if i >= bytes.len() || bytes[i] != b'"' {
            return Err(StudioError::InvalidPgn {
                line,
                col,
                message: format!("expected '\"' for tag '{key}'"),
            });
        }
        advance(&mut i, &mut line, &mut col); // skip opening '"'

        let mut val = String::new();
        let mut closed_quote = false;
        while i < bytes.len() {
            let b = bytes[i];
            if b == b'\\' && i + 1 < bytes.len() {
                advance(&mut i, &mut line, &mut col);
                let next_char = input[i..].chars().next().ok_or(StudioError::InvalidPgn {
                    line,
                    col,
                    message: "truncated escape in PGN tag".to_owned(),
                })?;
                val.push(next_char);
                for _ in 0..next_char.len_utf8() {
                    advance(&mut i, &mut line, &mut col);
                }
                continue;
            }
            if b == b'"' {
                advance(&mut i, &mut line, &mut col);
                closed_quote = true;
                break;
            }
            let ch = input[i..].chars().next().ok_or(StudioError::InvalidPgn {
                line,
                col,
                message: "invalid UTF-8 in PGN tag".to_owned(),
            })?;
            val.push(ch);
            for _ in 0..ch.len_utf8() {
                advance(&mut i, &mut line, &mut col);
            }
        }
        if !closed_quote {
            return Err(StudioError::InvalidPgn {
                line: tag_line,
                col: tag_col,
                message: format!("unclosed quote in tag '{key}'"),
            });
        }

        while i < bytes.len() && bytes[i].is_ascii_whitespace() {
            advance(&mut i, &mut line, &mut col);
        }
        if i >= bytes.len() || bytes[i] != b']' {
            return Err(StudioError::InvalidPgn {
                line,
                col,
                message: format!("expected ']' closing tag '{key}'"),
            });
        }
        advance(&mut i, &mut line, &mut col); // skip ']'
        headers.push((key, val));
    }

    Ok((headers, i, line, col))
}

fn tokenize_movetext(
    input: &str,
    mut line: usize,
    mut col: usize,
) -> Result<Vec<SpannedToken>, StudioError> {
    let bytes = input.as_bytes();
    let mut i = 0usize;
    let mut tokens = Vec::new();

    let advance_ascii = |idx: &mut usize, l: &mut usize, c: &mut usize| {
        if bytes[*idx] == b'\n' {
            *l += 1;
            *c = 1;
        } else {
            *c += 1;
        }
        *idx += 1;
    };

    while i < bytes.len() {
        let b = bytes[i];
        if b.is_ascii_whitespace() {
            advance_ascii(&mut i, &mut line, &mut col);
            continue;
        }

        let tok_line = line;
        let tok_col = col;

        if b == b'{' {
            advance_ascii(&mut i, &mut line, &mut col);
            let start = i;
            let mut closed = false;
            while i < bytes.len() {
                if bytes[i] == b'}' {
                    let text = input[start..i].trim().to_owned();
                    advance_ascii(&mut i, &mut line, &mut col);
                    tokens.push(SpannedToken {
                        token: Token::Comment(text),
                        line: tok_line,
                        col: tok_col,
                    });
                    closed = true;
                    break;
                }
                advance_ascii(&mut i, &mut line, &mut col);
            }
            if !closed {
                return Err(StudioError::InvalidPgn {
                    line: tok_line,
                    col: tok_col,
                    message: "unclosed brace comment '{'".to_owned(),
                });
            }
            continue;
        }

        if b == b'}' {
            return Err(StudioError::InvalidPgn {
                line: tok_line,
                col: tok_col,
                message: "unexpected '}' outside comment in PGN movetext".to_owned(),
            });
        }

        if b == b';' {
            while i < bytes.len() && bytes[i] != b'\n' {
                advance_ascii(&mut i, &mut line, &mut col);
            }
            continue;
        }

        if b == b'(' {
            advance_ascii(&mut i, &mut line, &mut col);
            tokens.push(SpannedToken {
                token: Token::LParen,
                line: tok_line,
                col: tok_col,
            });
            continue;
        }

        if b == b')' {
            advance_ascii(&mut i, &mut line, &mut col);
            tokens.push(SpannedToken {
                token: Token::RParen,
                line: tok_line,
                col: tok_col,
            });
            continue;
        }

        if b == b'$' {
            advance_ascii(&mut i, &mut line, &mut col);
            let start = i;
            while i < bytes.len() && bytes[i].is_ascii_digit() {
                advance_ascii(&mut i, &mut line, &mut col);
            }
            let nag: u8 = input[start..i]
                .parse()
                .map_err(|_| StudioError::InvalidPgn {
                    line: tok_line,
                    col: tok_col,
                    message: format!("invalid NAG '${}'", &input[start..i]),
                })?;
            tokens.push(SpannedToken {
                token: Token::Nag(nag),
                line: tok_line,
                col: tok_col,
            });
            continue;
        }

        if b == b'*' {
            advance_ascii(&mut i, &mut line, &mut col);
            tokens.push(SpannedToken {
                token: Token::Result(PgnResult::Ongoing),
                line: tok_line,
                col: tok_col,
            });
            continue;
        }

        // Read contiguous word stopping on whitespace or structural delimiters
        let start = i;
        while i < bytes.len()
            && !bytes[i].is_ascii_whitespace()
            && !matches!(bytes[i], b'{' | b'}' | b'(' | b')' | b';' | b'$')
        {
            advance_ascii(&mut i, &mut line, &mut col);
        }
        if i == start {
            return Err(StudioError::InvalidPgn {
                line: tok_line,
                col: tok_col,
                message: "unexpected delimiter in PGN movetext".to_owned(),
            });
        }
        let word = &input[start..i];

        if let Some(res) = PgnResult::from_token(word) {
            tokens.push(SpannedToken {
                token: Token::Result(res),
                line: tok_line,
                col: tok_col,
            });
            continue;
        }

        // Check move number like `1.`, `12...`, or standalone integer before dots
        if is_move_number_token(word) {
            tokens.push(SpannedToken {
                token: Token::MoveNumber,
                line: tok_line,
                col: tok_col,
            });
            continue;
        }

        // Handle glued move number + SAN like `1.e4` or `1...c5`
        if let Some(dot_pos) = word.rfind('.') {
            let prefix = &word[..=dot_pos];
            let suffix = &word[dot_pos + 1..];
            if is_move_number_token(prefix) && !suffix.is_empty() {
                tokens.push(SpannedToken {
                    token: Token::MoveNumber,
                    line: tok_line,
                    col: tok_col,
                });
                if let Some(res) = PgnResult::from_token(suffix) {
                    tokens.push(SpannedToken {
                        token: Token::Result(res),
                        line: tok_line,
                        col: tok_col,
                    });
                } else {
                    tokens.push(SpannedToken {
                        token: Token::Word(suffix.to_owned()),
                        line: tok_line,
                        col: tok_col + dot_pos + 1,
                    });
                }
                continue;
            }
        }

        tokens.push(SpannedToken {
            token: Token::Word(word.to_owned()),
            line: tok_line,
            col: tok_col,
        });
    }

    Ok(tokens)
}

fn is_move_number_token(word: &str) -> bool {
    let trimmed = word.trim_end_matches('.');
    !trimmed.is_empty() && trimmed.bytes().all(|b| b.is_ascii_digit()) && word.ends_with('.')
}
