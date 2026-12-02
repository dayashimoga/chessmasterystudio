//! Concept Dependency Graph (DAG) builder/validator, Visual Notation Explorer,
//! and offline Chess Encyclopedia grounded directly in `chess_core` (`CURRICULUM.md`).

use std::collections::{BTreeMap, BTreeSet};

use chess_core::{
    parse_fen, BoardSnapshot, CommittedTransition, GameSession, MoveIntent, PieceKind, Square,
};
use serde::{Deserialize, Serialize};

use crate::curriculum::{
    builtin_curriculum_modules, CompiledCurriculumModule, CurriculumError, GuidedArrowSpec,
};

/// Verified interactive notation symbol lesson paired with a `chess_core` move transition.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct NotationSymbolEntry {
    /// Unique identifier (e.g., `"checkmate"`, `"en_passant"`).
    pub id: String,
    /// Notation token shown in SAN/PGN (`"#"`, `"+"`, `"O-O-O"`, `"=Q"`, `"e.p."`, etc.).
    pub symbol: String,
    /// Human-readable symbol title.
    pub title: String,
    /// Concise notation rule summary.
    pub summary: String,
    /// Explicit provenance tag (`"instructional_illustration"`).
    pub annotation_source: String,
    /// Highlighted algebraic squares illustrating the notation rule.
    pub highlights: Vec<String>,
    /// Curated instructional arrows.
    pub arrows: Vec<GuidedArrowSpec>,
    /// Authoritative initial board state before the demonstrated move.
    pub snapshot_before: BoardSnapshot,
    /// Verified transition executing the example move (e.g., `Ra8#`, `O-O`, `exd6`).
    pub transition: CommittedTransition,
}

/// Encyclopedia topic categories aligned with the 10-tier curriculum.
#[derive(Debug, Clone, Copy, Serialize, Deserialize, PartialEq, Eq)]
#[serde(rename_all = "snake_case")]
pub enum EncyclopediaCategory {
    /// Fundamental FIDE rules & special moves.
    Rules,
    /// Tactical motifs & combinations.
    Tactics,
    /// Positional structure & strategy.
    Strategy,
    /// Endgame conversion & defense.
    Endgames,
}

/// Offline verified Chess Encyclopedia reference article.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct EncyclopediaEntry {
    /// Unique article slug.
    pub id: String,
    /// Article title.
    pub title: String,
    /// Classification category.
    pub category: EncyclopediaCategory,
    /// Searchable concept tags.
    pub tags: Vec<String>,
    /// Concise educational summary.
    pub summary: String,
    /// Practical key takeaway / rule of thumb.
    pub key_takeaway: String,
    /// Optional linked curriculum module ID.
    pub related_module_id: Option<String>,
    /// Strict `"instructional_illustration"` provenance tag.
    pub annotation_source: String,
    /// Validated highlight squares on the example position.
    pub highlights: Vec<String>,
    /// Validated instructional arrows on the example position.
    pub arrows: Vec<GuidedArrowSpec>,
    /// Authoritative FIDE position snapshot.
    pub example_snapshot: BoardSnapshot,
}

/// Single module node inside the verified Concept Dependency Graph (DAG).
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct ConceptDagNode {
    /// Curriculum module ID.
    pub module_id: String,
    /// Display title.
    pub title: String,
    /// Mastery tier (`1..=10`).
    pub tier: u8,
    /// Topological depth from root modules (`0` if no prerequisites).
    pub depth: usize,
    /// Concepts introduced by this module.
    pub concepts: Vec<String>,
    /// Upstream prerequisite module IDs.
    pub prerequisites: Vec<String>,
    /// Downstream modules depending on this module.
    pub unlocks: Vec<String>,
    /// True if all upstream prerequisites are in `completed_module_ids` (or empty).
    pub unlocked: bool,
    /// True if `module_id` is in `completed_module_ids`.
    pub completed: bool,
}

/// Directed edge (`prerequisite_id -> dependent_id`) in the Concept Dependency Graph.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct ConceptDagEdge {
    /// Prerequisite module ID.
    pub from_module_id: String,
    /// Dependent module ID unlocked by `from_module_id`.
    pub to_module_id: String,
}

/// Complete validated Concept Dependency Graph (guaranteed acyclic).
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct ConceptDagReport {
    /// Modules ordered topologically by depth then tier/ID.
    pub nodes: Vec<ConceptDagNode>,
    /// Directed dependency edges.
    pub edges: Vec<ConceptDagEdge>,
}

/// Complete offline study reference bundle returned to Flutter (`Subphase 4.3`).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct StudyAtlas {
    /// Verified Concept Dependency Graph over curriculum modules.
    pub concept_dag: ConceptDagReport,
    /// Interactive Visual Notation Explorer entries.
    pub notation_symbols: Vec<NotationSymbolEntry>,
    /// Offline Chess Encyclopedia articles.
    pub encyclopedia: Vec<EncyclopediaEntry>,
}

fn parse_uci_parts(expected_epoch: u64, uci: &str) -> Result<MoveIntent, CurriculumError> {
    let trimmed = uci.trim();
    if trimmed.len() != 4 && trimmed.len() != 5 {
        return Err(CurriculumError::InvalidField(format!(
            "invalid notation UCI '{uci}'"
        )));
    }
    let from = Square::from_algebraic(&trimmed[0..2])
        .map_err(|_| CurriculumError::InvalidSquare(trimmed[0..2].to_owned()))?;
    let to = Square::from_algebraic(&trimmed[2..4])
        .map_err(|_| CurriculumError::InvalidSquare(trimmed[2..4].to_owned()))?;
    let promotion = if trimmed.len() == 5 {
        Some(match (trimmed.as_bytes()[4] as char).to_ascii_lowercase() {
            'q' => PieceKind::Queen,
            'r' => PieceKind::Rook,
            'b' => PieceKind::Bishop,
            'n' => PieceKind::Knight,
            other => {
                return Err(CurriculumError::InvalidField(format!(
                    "invalid promotion '{other}'"
                )))
            }
        })
    } else {
        None
    };
    Ok(MoveIntent {
        expected_epoch,
        from,
        to,
        promotion,
    })
}

struct NotationSpec<'a> {
    id: &'a str,
    symbol: &'a str,
    title: &'a str,
    summary: &'a str,
    fen: &'a str,
    uci: &'a str,
    highlights: &'a [&'a str],
    arrows: &'a [(&'a str, &'a str)],
}

struct EncyclopediaSpec<'a> {
    id: &'a str,
    title: &'a str,
    category: EncyclopediaCategory,
    tags: &'a [&'a str],
    summary: &'a str,
    key_takeaway: &'a str,
    related_module_id: Option<&'a str>,
    fen: &'a str,
    highlights: &'a [&'a str],
    arrows: &'a [(&'a str, &'a str)],
}

fn compile_board_annotations(
    highlights: &[&str],
    arrows: &[(&str, &str)],
) -> Result<(Vec<String>, Vec<GuidedArrowSpec>), CurriculumError> {
    let mut clean_highlights = Vec::with_capacity(highlights.len());
    for sq in highlights {
        clean_highlights.push(
            Square::from_algebraic(sq)
                .map_err(|_| CurriculumError::InvalidSquare((*sq).to_owned()))?
                .to_algebraic(),
        );
    }

    let mut clean_arrows = Vec::with_capacity(arrows.len());
    for (f, t) in arrows {
        clean_arrows.push(GuidedArrowSpec {
            from: Square::from_algebraic(f)
                .map_err(|_| CurriculumError::InvalidSquare((*f).to_owned()))?
                .to_algebraic(),
            to: Square::from_algebraic(t)
                .map_err(|_| CurriculumError::InvalidSquare((*t).to_owned()))?
                .to_algebraic(),
            style: "instructional".to_owned(),
        });
    }
    Ok((clean_highlights, clean_arrows))
}

fn compile_notation_entry(spec: NotationSpec<'_>) -> Result<NotationSymbolEntry, CurriculumError> {
    let mut sess = GameSession::from_fen(spec.fen).map_err(CurriculumError::ChessCore)?;
    let snapshot_before = sess.snapshot().map_err(CurriculumError::ChessCore)?;
    let intent = parse_uci_parts(sess.epoch(), spec.uci)?;
    let transition = sess
        .apply_move(intent)
        .map_err(|e| CurriculumError::IllegalMoveSequence {
            item_id: spec.id.to_owned(),
            uci: spec.uci.to_owned(),
            reason: format!("{e:?}"),
        })?;

    let (clean_highlights, clean_arrows) = compile_board_annotations(spec.highlights, spec.arrows)?;

    Ok(NotationSymbolEntry {
        id: spec.id.to_owned(),
        symbol: spec.symbol.to_owned(),
        title: spec.title.to_owned(),
        summary: spec.summary.to_owned(),
        annotation_source: "instructional_illustration".to_owned(),
        highlights: clean_highlights,
        arrows: clean_arrows,
        snapshot_before,
        transition,
    })
}

fn compile_encyclopedia_entry(
    spec: EncyclopediaSpec<'_>,
) -> Result<EncyclopediaEntry, CurriculumError> {
    let _board = parse_fen(spec.fen).map_err(CurriculumError::ChessCore)?;
    let sess = GameSession::from_fen(spec.fen).map_err(CurriculumError::ChessCore)?;
    let example_snapshot = sess.snapshot().map_err(CurriculumError::ChessCore)?;

    let (clean_highlights, clean_arrows) = compile_board_annotations(spec.highlights, spec.arrows)?;

    Ok(EncyclopediaEntry {
        id: spec.id.to_owned(),
        title: spec.title.to_owned(),
        category: spec.category,
        tags: spec.tags.iter().map(|s| (*s).to_owned()).collect(),
        summary: spec.summary.to_owned(),
        key_takeaway: spec.key_takeaway.to_owned(),
        related_module_id: spec.related_module_id.map(ToOwned::to_owned),
        annotation_source: "instructional_illustration".to_owned(),
        highlights: clean_highlights,
        arrows: clean_arrows,
        example_snapshot,
    })
}

/// Validates acyclicity & prerequisite links across `modules` and builds the Concept DAG.
pub fn build_concept_dag(
    modules: &[CompiledCurriculumModule],
    completed_module_ids: &[String],
) -> Result<ConceptDagReport, CurriculumError> {
    let by_id: BTreeMap<&str, &CompiledCurriculumModule> =
        modules.iter().map(|m| (m.module_id.as_str(), m)).collect();
    if by_id.len() != modules.len() {
        return Err(CurriculumError::InvalidField(
            "duplicate module_id in Concept DAG".to_owned(),
        ));
    }

    let mut unlocks: BTreeMap<&str, Vec<String>> = BTreeMap::new();
    let mut in_degree: BTreeMap<&str, usize> = BTreeMap::new();
    let mut edges = Vec::new();

    for m in modules {
        in_degree.entry(m.module_id.as_str()).or_insert(0);
        unlocks.entry(m.module_id.as_str()).or_default();
        for prereq in &m.prerequisites {
            if !by_id.contains_key(prereq.as_str()) {
                return Err(CurriculumError::InvalidField(format!(
                    "module '{}' references missing prerequisite '{}'",
                    m.module_id, prereq
                )));
            }
            if prereq == &m.module_id {
                return Err(CurriculumError::InvalidField(format!(
                    "self-referential prerequisite on '{}'",
                    m.module_id
                )));
            }
            unlocks
                .entry(prereq.as_str())
                .or_default()
                .push(m.module_id.clone());
            *in_degree.entry(m.module_id.as_str()).or_insert(0) += 1;
            edges.push(ConceptDagEdge {
                from_module_id: prereq.clone(),
                to_module_id: m.module_id.clone(),
            });
        }
    }

    // Kahn's topological sort verifying strict DAG acyclicity + computing depths
    let mut queue: Vec<&str> = in_degree
        .iter()
        .filter(|(_, &deg)| deg == 0)
        .map(|(&id, _)| id)
        .collect();
    let mut depths: BTreeMap<&str, usize> = queue.iter().map(|&id| (id, 0usize)).collect();
    let mut visited = 0usize;

    let mut idx = 0usize;
    while idx < queue.len() {
        let cur = queue[idx];
        idx += 1;
        visited += 1;
        let cur_depth = depths.get(cur).copied().unwrap_or(0);
        if let Some(children) = unlocks.get(cur) {
            for child in children {
                let d_entry = depths.entry(child.as_str()).or_insert(0);
                if cur_depth + 1 > *d_entry {
                    *d_entry = cur_depth + 1;
                }
                if let Some(deg) = in_degree.get_mut(child.as_str()) {
                    *deg -= 1;
                    if *deg == 0 {
                        queue.push(child.as_str());
                    }
                }
            }
        }
    }

    if visited != modules.len() {
        return Err(CurriculumError::InvalidField(
            "cycle detected in curriculum prerequisite dependency graph".to_owned(),
        ));
    }

    let completed_set: BTreeSet<&str> = completed_module_ids.iter().map(String::as_str).collect();
    let mut nodes: Vec<ConceptDagNode> = modules
        .iter()
        .map(|m| {
            let id = m.module_id.as_str();
            let completed = completed_set.contains(id);
            let unlocked = m
                .prerequisites
                .iter()
                .all(|p| completed_set.contains(p.as_str()));
            ConceptDagNode {
                module_id: m.module_id.clone(),
                title: m.title.clone(),
                tier: m.tier,
                depth: depths.get(id).copied().unwrap_or(0),
                concepts: m.concepts.clone(),
                prerequisites: m.prerequisites.clone(),
                unlocks: unlocks.get(id).cloned().unwrap_or_default(),
                unlocked,
                completed,
            }
        })
        .collect();

    nodes.sort_by(|a, b| {
        a.depth
            .cmp(&b.depth)
            .then(a.tier.cmp(&b.tier))
            .then(a.module_id.cmp(&b.module_id))
    });

    Ok(ConceptDagReport { nodes, edges })
}

/// Builds the complete offline verified Visual Notation catalog.
pub fn builtin_notation_symbols() -> Result<Vec<NotationSymbolEntry>, CurriculumError> {
    Ok(vec![
        compile_notation_entry(NotationSpec {
            id: "capture",
            symbol: "x",
            title: "Capture (exd5)",
            summary: "An 'x' denotes a capture. Pawn captures state the origin file first (e.g., exd5).",
            fen: "4k3/8/8/3p4/4P3/8/8/4K3 w - - 0 1",
            uci: "e4d5",
            highlights: &["e4", "d5"],
            arrows: &[("e4", "d5")],
        })?,
        compile_notation_entry(NotationSpec {
            id: "check",
            symbol: "+",
            title: "Check (Rh8+)",
            summary: "A trailing '+' marks any legal move placing the opponent king in check.",
            fen: "4k3/8/8/8/8/8/8/4K2R w K - 0 1",
            uci: "h1h8",
            highlights: &["h8", "e8"],
            arrows: &[("h1", "h8"), ("h8", "e8")],
        })?,
        compile_notation_entry(NotationSpec {
            id: "checkmate",
            symbol: "#",
            title: "Checkmate (Ra8#)",
            summary: "A trailing '#' indicates checkmate — an inescapable attack on the opponent king.",
            fen: "6k1/5ppp/8/8/8/8/8/R3K3 w - - 0 1",
            uci: "a1a8",
            highlights: &["a8", "g8"],
            arrows: &[("a1", "a8"), ("a8", "g8")],
        })?,
        compile_notation_entry(NotationSpec {
            id: "castle_kingside",
            symbol: "O-O",
            title: "Kingside Castling (O-O)",
            summary: "Written O-O: king moves two squares toward h1/h8 and the rook crosses onto f1/f8.",
            fen: "4k3/8/8/8/8/8/8/4K2R w K - 0 1",
            uci: "e1g1",
            highlights: &["e1", "g1", "h1", "f1"],
            arrows: &[("e1", "g1"), ("h1", "f1")],
        })?,
        compile_notation_entry(NotationSpec {
            id: "castle_queenside",
            symbol: "O-O-O",
            title: "Queenside Castling (O-O-O)",
            summary: "Written O-O-O: king moves two squares toward a1/a8 and the rook hops to d1/d8.",
            fen: "4k3/8/8/8/8/8/8/R3K3 w Q - 0 1",
            uci: "e1c1",
            highlights: &["e1", "c1", "a1", "d1"],
            arrows: &[("e1", "c1"), ("a1", "d1")],
        })?,
        compile_notation_entry(NotationSpec {
            id: "promotion",
            symbol: "=Q",
            title: "Pawn Promotion (a8=Q+)",
            summary: "'=' followed by Q/R/B/N shows the new piece chosen when a pawn reaches the last rank.",
            fen: "4k3/P7/8/8/8/8/8/4K3 w - - 0 1",
            uci: "a7a8q",
            highlights: &["a7", "a8", "e8"],
            arrows: &[("a7", "a8"), ("a8", "e8")],
        })?,
        compile_notation_entry(NotationSpec {
            id: "en_passant",
            symbol: "e.p.",
            title: "En Passant Capture (exd6)",
            summary: "Capturing a pawn that just double-stepped lands on the skipped square (annotated e.p. in prose).",
            fen: "4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1",
            uci: "e5d6",
            highlights: &["e5", "d5", "d6"],
            arrows: &[("e5", "d6")],
        })?,
        compile_notation_entry(NotationSpec {
            id: "disambiguation",
            symbol: "Rae1",
            title: "Disambiguation (Rae1)",
            summary: "When two identical pieces can legally reach the same destination, insert file (or rank) of origin.",
            fen: "6k1/8/8/8/8/8/6K1/R6R w - - 0 1",
            uci: "a1e1",
            highlights: &["a1", "e1", "h1"],
            arrows: &[("a1", "e1")],
        })?,
    ])
}

/// Builds the verified offline Chess Encyclopedia article bundle.
pub fn builtin_encyclopedia_entries() -> Result<Vec<EncyclopediaEntry>, CurriculumError> {
    Ok(vec![
        compile_encyclopedia_entry(EncyclopediaSpec {
            id: "abs_pin",
            title: "Absolute Pin",
            category: EncyclopediaCategory::Tactics,
            tags: &["pin", "tactics", "legality"],
            summary: "An enemy piece shields its own king along a slider ray. Moving the pinned piece is strictly FIDE-illegal because it exposes the king to check.",
            key_takeaway: "Attack a pinned defender with another piece — it cannot recapture or step away.",
            related_module_id: Some("t4_pins_01"),
            fen: "4k3/3n4/8/1B6/8/3R4/8/4K3 w - - 0 1",
            highlights: &["b5", "d7", "e8"],
            arrows: &[("b5", "e8"), ("d3", "d7")],
        })?,
        compile_encyclopedia_entry(EncyclopediaSpec {
            id: "knight_fork",
            title: "Knight Fork",
            category: EncyclopediaCategory::Tactics,
            tags: &["fork", "double_attack", "knight"],
            summary: "A single knight leaps to attack two or more higher-value or undefended targets simultaneously, often giving check at the same time.",
            key_takeaway: "Check forcing jumps onto squares attacking both King and Rook/Queen.",
            related_module_id: Some("t1_movement_01"),
            fen: "r3k3/2N5/8/8/8/8/8/4K3 b - - 1 1",
            highlights: &["c7", "e8", "a8"],
            arrows: &[("c7", "e8"), ("c7", "a8")],
        })?,
        compile_encyclopedia_entry(EncyclopediaSpec {
            id: "en_passant_rule",
            title: "En Passant Special Capture",
            category: EncyclopediaCategory::Rules,
            tags: &["pawn", "en_passant", "fide_rules"],
            summary: "Only valid immediately on the next ply after an enemy pawn advances two squares adjacent to your 5th-rank (or 4th-rank for Black) pawn.",
            key_takeaway: "Remember the target square is behind the captured pawn, and a horizontal pin along the rank can forbid it.",
            related_module_id: None,
            fen: "4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1",
            highlights: &["e5", "d5", "d6"],
            arrows: &[("e5", "d6")],
        })?,
        compile_encyclopedia_entry(EncyclopediaSpec {
            id: "passed_pawn",
            title: "Passed Pawn & Promotion",
            category: EncyclopediaCategory::Endgames,
            tags: &["passed_pawn", "promotion", "endgame"],
            summary: "A pawn with no enemy pawns in front of it on its own file or adjacent files. Advancing it threatens promotion into a Queen.",
            key_takeaway: "Support passed pawns with your King or Rooks behind the pawn.",
            related_module_id: Some("t6_endgames_01"),
            fen: "4k3/P7/4K3/8/8/8/8/8 w - - 0 1",
            highlights: &["a7", "a8", "e6"],
            arrows: &[("a7", "a8")],
        })?,
        compile_encyclopedia_entry(EncyclopediaSpec {
            id: "isolated_pawn",
            title: "Isolated Pawn & Outpost",
            category: EncyclopediaCategory::Strategy,
            tags: &["pawn_structure", "outpost", "strategy"],
            summary: "An isolated pawn lacks friendly pawns on neighboring files. The square directly in front of it often serves as a stable enemy knight outpost.",
            key_takeaway: "Blockade isolated pawns cleanly; exchange pieces if defending against active piece play.",
            related_module_id: Some("t6_pawn_structures_01"),
            fen: "4k3/8/8/3n4/3P4/8/5PPP/4K3 w - - 0 1",
            highlights: &["d4", "d5"],
            arrows: &[("d5", "e3")],
        })?,
        compile_encyclopedia_entry(EncyclopediaSpec {
            id: "bishop_pair",
            title: "Bishop Pair & Open Imbalances",
            category: EncyclopediaCategory::Strategy,
            tags: &["bishop_pair", "imbalance", "endgame"],
            summary: "Two bishops complement each other across both color complexes in open positions with pawns on both wings.",
            key_takeaway: "Open the position with central pawn breaks when holding the Bishop Pair; close it if playing Knights.",
            related_module_id: Some("t8_imbalances_01"),
            fen: "2r3k1/pp3ppp/2n2n2/3p4/2PP4/3BB3/PP3PPP/2R3K1 w - - 0 1",
            highlights: &["d3", "e3", "c4", "d5"],
            arrows: &[("c4", "d5"), ("e3", "a7")],
        })?,
        compile_encyclopedia_entry(EncyclopediaSpec {
            id: "prophylaxis_rule",
            title: "Prophylactic Thinking",
            category: EncyclopediaCategory::Strategy,
            tags: &["prophylaxis", "prevention", "strategy"],
            summary: "Ask what the opponent intends to play before executing your own plan, and neutralize active breaks such as ...b5 or ...Bg4 first.",
            key_takeaway: "Restricting your opponent's best counterplay often strengthens your attack more than a premature pawn push.",
            related_module_id: Some("t8_prophylaxis_01"),
            fen: "r1bq1rk1/pp2bppp/2np1n2/4p3/2B1P3/2NP1N2/PPP2PPP/R1BQ1RK1 w - - 0 7",
            highlights: &["h2", "h3", "g4"],
            arrows: &[("h2", "h3"), ("h3", "g4")],
        })?,
        compile_encyclopedia_entry(EncyclopediaSpec {
            id: "lucena_bridge",
            title: "Lucena Bridge (Rook Endgame)",
            category: EncyclopediaCategory::Endgames,
            tags: &["lucena", "rook_endgame", "bridge"],
            summary: "When your rook-pawn reaches the 7th rank sheltered by your king, build a 4th-rank rook bridge to shield against checks from behind.",
            key_takeaway: "Always cut off the enemy king along the rank or file before walking your king out.",
            related_module_id: Some("t9_rook_endgames_01"),
            fen: "8/k2P4/8/3K4/2R5/8/8/4r3 b - - 0 1",
            highlights: &["c4", "d4", "d5", "d7"],
            arrows: &[("c4", "d4"), ("d7", "d8")],
        })?,
        compile_encyclopedia_entry(EncyclopediaSpec {
            id: "fortress_defense",
            title: "Stalemate & Fortress Resources",
            category: EncyclopediaCategory::Endgames,
            tags: &["defense", "stalemate", "perpetual", "fortress"],
            summary: "Lost positions can still be saved via desperado stalemate sacrifices, perpetual checks, wrong-color bishop corners, or Philidor 3rd-rank defenses.",
            key_takeaway: "Even when down heavy material, always scan for stalemate geometry and king-exposure checks before resigning.",
            related_module_id: Some("t9_defensive_resources_01"),
            fen: "8/8/8/8/5npp/6k1/5q1p/4R2K w - - 0 1",
            highlights: &["e1", "e3", "h1"],
            arrows: &[("e1", "e3")],
        })?,
    ])
}

/// Compiles the complete Subphase 4.3 [`StudyAtlas`] grounded in `study_core` & `chess_core`.
pub fn build_builtin_study_atlas(
    completed_module_ids: &[String],
) -> Result<StudyAtlas, CurriculumError> {
    let modules = builtin_curriculum_modules()?;
    Ok(StudyAtlas {
        concept_dag: build_concept_dag(&modules, completed_module_ids)?,
        notation_symbols: builtin_notation_symbols()?,
        encyclopedia: builtin_encyclopedia_entries()?,
    })
}
