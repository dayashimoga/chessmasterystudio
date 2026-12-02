//! Authoritative Opening Repertoire Manager, Multi-Branch Opening Tree,
//! Zobrist Transposition Detector, and Deviation Trainer (`REQUIREMENTS.md` §FR-05,
//! `CURRICULUM.md` Tier 8).

use std::collections::BTreeMap;

use chess_core::{parse_fen, parse_pgn, Color, GameSession, MoveIntent, PieceKind, Square};
use serde::{Deserialize, Serialize};

/// Repertoire orientation (learner plays White or Black lines).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum RepertoireSide {
    /// White repertoire lines.
    White,
    /// Black repertoire lines.
    Black,
}

/// Single move node in a branching [`OpeningRepertoire`] tree.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct RepertoireMoveNode {
    /// Stable node identifier inside `OpeningRepertoire::nodes`.
    pub node_id: usize,
    /// Parent node identifier (`None` for root position).
    pub parent_id: Option<usize>,
    /// Ordered child node identifiers (`children_ids[0]` is primary repertoire line).
    pub children_ids: Vec<usize>,
    /// 0-based ply depth (`0` for root).
    pub ply: usize,
    /// Authoritative FIDE SAN move (`None` at root).
    pub move_san: Option<String>,
    /// Authoritative UCI move (`None` at root).
    pub move_uci: Option<String>,
    /// Active side to move *at* this node (`"white"` or `"black"`).
    pub side_to_move: String,
    /// Canonical FEN of this node via `chess_core`.
    pub fen: String,
    /// Hex-encoded 64-bit Zobrist hash (`chess_core`) for transposition detection.
    pub zobrist_hash: String,
    /// IDs of *other* nodes in this repertoire that reach the same Zobrist position.
    pub transposition_node_ids: Vec<usize>,
    /// Study commentary / plan explanation attached to this move.
    pub comment: Option<String>,
    /// Line priority (`1` = Critical Mainline, `2` = Secondary, `3` = Sideline).
    pub priority: u8,
}

/// Complete multi-branch Opening Repertoire backed by `chess_core` PGN & Zobrist hashes.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct OpeningRepertoire {
    /// Stable identifier.
    pub id: String,
    /// Display title.
    pub name: String,
    /// Learner side (`White` or `Black`).
    pub side: RepertoireSide,
    /// Root node ID.
    pub root_id: usize,
    /// Indexed repertoire nodes.
    pub nodes: Vec<RepertoireMoveNode>,
    /// Leaf line count.
    pub line_count: usize,
    /// Number of nodes participating in cross-branch transpositions.
    pub transposition_count: usize,
}

/// Outcome of submitting a learner move or querying an opponent deviation in Drill Mode.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct RepertoireDrillStepResult {
    /// True when the submitted move (or node) is inside repertoire theory.
    pub in_book: bool,
    /// True when `submitted_uci` matched a repertoire line (or opponent deviation handling).
    pub expected_move: bool,
    /// True when the learner went off-book or entered an opponent deviation.
    pub deviation_detected: bool,
    /// Matched child `node_id` when `expected_move == true`.
    pub matched_node_id: Option<usize>,
    /// Expected repertoire SAN options at `current_node_id`.
    pub expected_moves_san: Vec<String>,
    /// Expected repertoire UCI options at `current_node_id`.
    pub expected_moves_uci: Vec<String>,
    /// Auto-played repertoire opponent reply UCI after a correct learner move, if in tree.
    pub auto_reply_uci: Option<String>,
    /// Auto-played repertoire opponent reply SAN, if in tree.
    pub auto_reply_san: Option<String>,
    /// Next active repertoire `node_id` after move (+ optional auto-reply).
    pub next_node_id: Option<usize>,
    /// Resulting canonical FEN after move (+ optional auto-reply).
    pub next_fen: String,
    /// True when the landed node transposes to another branch (`!transposition_node_ids.is_empty()`).
    pub transposition_detected: bool,
    /// Concise grounded feedback message.
    pub feedback: String,
}

fn color_str(c: Color) -> String {
    match c {
        Color::White => "white".to_owned(),
        Color::Black => "black".to_owned(),
    }
}

fn parse_uci_intent(epoch: u64, uci: &str) -> Result<MoveIntent, String> {
    let trimmed = uci.trim();
    if trimmed.len() != 4 && trimmed.len() != 5 {
        return Err(format!("invalid UCI move length '{uci}'"));
    }
    if !trimmed.is_ascii() {
        return Err(format!("non-ASCII UCI move '{uci}'"));
    }
    let from = Square::from_algebraic(&trimmed[0..2])
        .map_err(|e| format!("bad origin square in '{uci}': {e:?}"))?;
    let to = Square::from_algebraic(&trimmed[2..4])
        .map_err(|e| format!("bad dest square in '{uci}': {e:?}"))?;
    let promotion = if trimmed.len() == 5 {
        Some(match &trimmed[4..5] {
            "q" | "Q" => PieceKind::Queen,
            "r" | "R" => PieceKind::Rook,
            "b" | "B" => PieceKind::Bishop,
            "n" | "N" => PieceKind::Knight,
            other => return Err(format!("bad promotion char '{other}'")),
        })
    } else {
        None
    };
    Ok(MoveIntent {
        expected_epoch: epoch,
        from,
        to,
        promotion,
    })
}

fn recompute_repertoire_metadata(repertoire: &mut OpeningRepertoire) {
    let mut hash_groups: BTreeMap<String, Vec<usize>> = BTreeMap::new();
    for node in &repertoire.nodes {
        hash_groups
            .entry(node.zobrist_hash.clone())
            .or_default()
            .push(node.node_id);
    }

    let mut leaf_count = 0usize;
    let mut trans_count = 0usize;
    for node in &mut repertoire.nodes {
        if node.children_ids.is_empty() {
            leaf_count += 1;
        }
        let mut trans = Vec::new();
        if let Some(group) = hash_groups.get(&node.zobrist_hash) {
            for &other_id in group {
                if other_id != node.node_id {
                    trans.push(other_id);
                }
            }
        }
        if !trans.is_empty() {
            trans_count += 1;
        }
        node.transposition_node_ids = trans;
    }
    repertoire.line_count = leaf_count.max(1);
    repertoire.transposition_count = trans_count;
}

/// Parses a multi-branch PGN into an authoritative [`OpeningRepertoire`] with
/// Zobrist transposition links across variations.
pub fn build_repertoire_from_pgn(
    id: &str,
    name: &str,
    side: RepertoireSide,
    pgn: &str,
) -> Result<OpeningRepertoire, String> {
    let trimmed_id = id.trim();
    let trimmed_name = name.trim();
    if trimmed_id.is_empty() || trimmed_name.is_empty() {
        return Err("repertoire id and name must be non-empty".to_owned());
    }

    let game = parse_pgn(pgn).map_err(|e| format!("failed to parse repertoire PGN: {e:?}"))?;
    let session_nodes = game.session.nodes();
    if session_nodes.is_empty() {
        return Err("parsed repertoire session has no root node".to_owned());
    }

    // Re-index active variation nodes densely into `0..len`.
    let mut old_to_new: BTreeMap<usize, usize> = BTreeMap::new();
    for (idx, vnode) in session_nodes.iter().enumerate() {
        if vnode.active {
            let new_idx = old_to_new.len();
            old_to_new.insert(idx, new_idx);
        }
    }

    let mut nodes: Vec<RepertoireMoveNode> = Vec::with_capacity(old_to_new.len());
    for (idx, vnode) in session_nodes.iter().enumerate() {
        if !vnode.active {
            continue;
        }
        let new_id = *old_to_new
            .get(&idx)
            .ok_or_else(|| "internal repertoire node map missing".to_owned())?;
        let parent_id = vnode.parent.and_then(|p| old_to_new.get(&p.0).copied());
        let ply = match parent_id {
            None => 0,
            Some(pid) => nodes.get(pid).map_or(1, |p| p.ply + 1),
        };
        let children_ids: Vec<usize> = vnode
            .children
            .iter()
            .filter_map(|c| old_to_new.get(&c.0).copied())
            .collect();
        let snap = vnode.board.to_snapshot(0);
        let priority = if ply == 0 {
            1
        } else if let Some(pid) = parent_id {
            let is_primary_child =
                nodes.get(pid).and_then(|p| p.children_ids.first().copied()) == Some(new_id);
            if is_primary_child {
                1
            } else {
                2
            }
        } else {
            2
        };

        nodes.push(RepertoireMoveNode {
            node_id: new_id,
            parent_id,
            children_ids,
            ply,
            move_san: vnode.san.clone(),
            move_uci: vnode.uci.clone(),
            side_to_move: color_str(snap.side_to_move),
            fen: snap.fen,
            zobrist_hash: format!("{:016x}", snap.zobrist_hash),
            transposition_node_ids: Vec::new(),
            comment: vnode.comment.clone(),
            priority,
        });
    }

    let mut repertoire = OpeningRepertoire {
        id: trimmed_id.to_owned(),
        name: trimmed_name.to_owned(),
        side,
        root_id: 0,
        nodes,
        line_count: 1,
        transposition_count: 0,
    };
    recompute_repertoire_metadata(&mut repertoire);
    Ok(repertoire)
}

/// Extends an [`OpeningRepertoire`] at `parent_node_id` with legal `move_uci`,
/// deduplicating matching child lines and updating Zobrist transpositions.
pub fn add_repertoire_move(
    repertoire: &mut OpeningRepertoire,
    parent_node_id: usize,
    move_uci: &str,
    comment: Option<&str>,
) -> Result<usize, String> {
    if parent_node_id >= repertoire.nodes.len() {
        return Err(format!("parent_node_id {parent_node_id} out of range"));
    }

    let parent_fen = repertoire.nodes[parent_node_id].fen.clone();
    let parent_ply = repertoire.nodes[parent_node_id].ply;
    let trimmed_uci = move_uci.trim().to_ascii_lowercase();

    // Check if an existing child already matches `trimmed_uci`.
    for &cid in &repertoire.nodes[parent_node_id].children_ids {
        if repertoire
            .nodes
            .get(cid)
            .and_then(|n| n.move_uci.as_deref())
            .is_some_and(|u| u.eq_ignore_ascii_case(&trimmed_uci))
        {
            if let Some(c) = comment.map(str::trim).filter(|s| !s.is_empty()) {
                repertoire.nodes[cid].comment = Some(c.to_owned());
            }
            return Ok(cid);
        }
    }

    let mut session =
        GameSession::from_fen(&parent_fen).map_err(|e| format!("bad parent fen: {e:?}"))?;
    let intent = parse_uci_intent(session.epoch(), &trimmed_uci)?;
    let tr = session
        .apply_move(intent)
        .map_err(|e| format!("illegal repertoire move '{trimmed_uci}': {e:?}"))?;

    let new_id = repertoire.nodes.len();
    let priority = if repertoire.nodes[parent_node_id].children_ids.is_empty() {
        1
    } else {
        2
    };
    let clean_comment = comment
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .map(ToOwned::to_owned);

    repertoire.nodes.push(RepertoireMoveNode {
        node_id: new_id,
        parent_id: Some(parent_node_id),
        children_ids: Vec::new(),
        ply: parent_ply + 1,
        move_san: Some(tr.san),
        move_uci: Some(tr.uci),
        side_to_move: color_str(tr.snapshot.side_to_move),
        fen: tr.snapshot.fen,
        zobrist_hash: format!("{:016x}", tr.snapshot.zobrist_hash),
        transposition_node_ids: Vec::new(),
        comment: clean_comment,
        priority,
    });
    repertoire.nodes[parent_node_id].children_ids.push(new_id);
    recompute_repertoire_metadata(repertoire);
    Ok(new_id)
}

/// Evaluates a learner drill move against `current_node_id` in [`OpeningRepertoire`].
///
/// When valid and inside theory, advances to the matched node and auto-plays the
/// opponent's mainline response (if present in the tree) so drills flow continuously.
pub fn evaluate_repertoire_drill_move(
    repertoire: &OpeningRepertoire,
    current_node_id: usize,
    submitted_uci: &str,
) -> Result<RepertoireDrillStepResult, String> {
    let current = repertoire
        .nodes
        .get(current_node_id)
        .ok_or_else(|| format!("node_id {current_node_id} out of range"))?;

    // Verify submitted move is FIDE-legal from `current.fen`.
    let mut session = GameSession::from_fen(&current.fen)
        .map_err(|e| format!("invalid repertoire node fen: {e:?}"))?;
    let intent = parse_uci_intent(session.epoch(), submitted_uci)?;
    let tr = session
        .apply_move(intent)
        .map_err(|e| format!("illegal chess move '{submitted_uci}': {e:?}"))?;

    let expected_moves_san: Vec<String> = current
        .children_ids
        .iter()
        .filter_map(|&cid| repertoire.nodes.get(cid).and_then(|n| n.move_san.clone()))
        .collect();
    let expected_moves_uci: Vec<String> = current
        .children_ids
        .iter()
        .filter_map(|&cid| repertoire.nodes.get(cid).and_then(|n| n.move_uci.clone()))
        .collect();

    if current.children_ids.is_empty() {
        return Ok(RepertoireDrillStepResult {
            in_book: false,
            expected_move: false,
            deviation_detected: true,
            matched_node_id: None,
            expected_moves_san,
            expected_moves_uci,
            auto_reply_uci: None,
            auto_reply_san: None,
            next_node_id: Some(current_node_id),
            next_fen: tr.snapshot.fen,
            transposition_detected: false,
            feedback: format!(
                "Reached end of repertoire theory; {} leaves prepared lines (novelty / deviation).",
                tr.san
            ),
        });
    }

    let matched = current.children_ids.iter().copied().find(|&cid| {
        repertoire
            .nodes
            .get(cid)
            .and_then(|n| n.move_uci.as_deref())
            .is_some_and(|u| u.eq_ignore_ascii_case(&tr.uci))
    });

    if let Some(matched_id) = matched {
        let matched_node = &repertoire.nodes[matched_id];
        let transposition_detected = !matched_node.transposition_node_ids.is_empty();

        // Check whether the opponent's turn follows and has a repertoire line to auto-play.
        let learner_turn_after = matches!(
            (repertoire.side, matched_node.side_to_move.as_str()),
            (RepertoireSide::White, "white") | (RepertoireSide::Black, "black")
        );

        if !learner_turn_after && !matched_node.children_ids.is_empty() {
            let reply_id = matched_node.children_ids[0];
            if let Some(reply_node) = repertoire.nodes.get(reply_id) {
                let reply_trans = !reply_node.transposition_node_ids.is_empty();
                let mut feedback = format!(
                    "In book! Played {} — opponent replies {}.",
                    tr.san,
                    reply_node.move_san.as_deref().unwrap_or("?")
                );
                if transposition_detected || reply_trans {
                    feedback.push_str(" [Transposition detected]");
                }
                return Ok(RepertoireDrillStepResult {
                    in_book: true,
                    expected_move: true,
                    deviation_detected: false,
                    matched_node_id: Some(matched_id),
                    expected_moves_san,
                    expected_moves_uci,
                    auto_reply_uci: reply_node.move_uci.clone(),
                    auto_reply_san: reply_node.move_san.clone(),
                    next_node_id: Some(reply_id),
                    next_fen: reply_node.fen.clone(),
                    transposition_detected: transposition_detected || reply_trans,
                    feedback,
                });
            }
        }

        let mut feedback = format!("In book! Played {}.", tr.san);
        if let Some(c) = &matched_node.comment {
            feedback.push(' ');
            feedback.push_str(c);
        }
        if transposition_detected {
            feedback.push_str(" [Transposition detected]");
        }
        return Ok(RepertoireDrillStepResult {
            in_book: true,
            expected_move: true,
            deviation_detected: false,
            matched_node_id: Some(matched_id),
            expected_moves_san,
            expected_moves_uci,
            auto_reply_uci: None,
            auto_reply_san: None,
            next_node_id: Some(matched_id),
            next_fen: matched_node.fen.clone(),
            transposition_detected,
            feedback,
        });
    }

    // Valid legal chess move, but not in prepared repertoire children -> Deviation!
    let expected_list = expected_moves_san.join(" / ");
    Ok(RepertoireDrillStepResult {
        in_book: false,
        expected_move: false,
        deviation_detected: true,
        matched_node_id: None,
        expected_moves_san,
        expected_moves_uci,
        auto_reply_uci: None,
        auto_reply_san: None,
        next_node_id: Some(current_node_id),
        next_fen: current.fen.clone(),
        transposition_detected: false,
        feedback: format!(
            "Deviation! {} is outside your repertoire here (expected: {}).",
            tr.san, expected_list
        ),
    })
}

/// Validates a canonical FEN for UI preview checks (`chess_core::parse_fen`).
pub fn is_valid_repertoire_fen(fen: &str) -> bool {
    parse_fen(fen).is_ok()
}

/// Built-in curated starter repertoires compiled strictly via `chess_core::parse_pgn`.
pub fn builtin_opening_repertoires() -> Result<Vec<OpeningRepertoire>, String> {
    let specs = [
        (
            "rep_white_e4_spanish",
            "White 1. e4 Ruy Lopez & Petroff",
            RepertoireSide::White,
            r#"[Event "White 1. e4 Repertoire"]
[Site "Chess Mastery Studio"]
[Result "*"]

1. e4 e5 2. Nf3 Nc6 (2... Nf6 {Petroff defense} 3. Nxe5 d6 4. Nf3 Nxe4) 3. Bb5 {Spanish Ruy Lopez targeting e5 defender} a6 (3... Nf6 {Berlin defense} 4. O-O Nxe4 5. d4) 4. Ba4 Nf6 5. O-O Be7 *
"#,
        ),
        (
            "rep_black_sicilian",
            "Black 1. e4 Sicilian Najdorf / Classical",
            RepertoireSide::Black,
            r#"[Event "Black Sicilian Repertoire"]
[Site "Chess Mastery Studio"]
[Result "*"]

1. e4 c5 {Asymmetric counterplay on the c-file} 2. Nf3 d6 (2... Nc6 3. d4 cxd4 4. Nxd4 Nf6 5. Nc3 d6 {Classical Sicilian transposition to Najdorf pawn skeleton}) 3. d4 cxd4 4. Nxd4 Nf6 5. Nc3 a6 *
"#,
        ),
        (
            "rep_white_d4_transposition",
            "White 1. d4 Queen's Gambit & Transposition Web",
            RepertoireSide::White,
            r#"[Event "White 1. d4 Transposition Repertoire"]
[Site "Chess Mastery Studio"]
[Result "*"]

1. d4 Nf6 (1... d5 {Direct QGD move order} 2. c4 e6 3. Nf3 Nf6 4. Nc3 Be7 {Exact Zobrist transposition with 1. d4 Nf6 order} 5. Bg5 O-O) 2. c4 e6 3. Nf3 d5 4. Nc3 Be7 {Transpose into QGD structure} *
"#,
        ),
    ];

    let mut out = Vec::with_capacity(specs.len());
    for (id, name, side, pgn) in specs {
        out.push(build_repertoire_from_pgn(id, name, side, pgn)?);
    }
    Ok(out)
}
