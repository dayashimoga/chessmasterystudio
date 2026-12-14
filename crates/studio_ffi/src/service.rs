//! Safe session registry and JSON request handlers backing C-ABI and WASM exports.

#![forbid(unsafe_code)]

use std::collections::BTreeMap;
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::{Mutex, OnceLock};

use chess_core::{
    parse_pgn, preview_moves_from_fen, preview_moves_from_session, to_fen, GameSession, NodeId,
    PreviewMoveIntent, StudioError,
};
use serde::Serialize;

use crate::dto::{
    BoardSnapshotDto, BridgeEnvelope, BridgeErrorDto, CommittedTransitionDto, LegalMoveDto,
    MoveIntentDto, PgnSessionCreatedDto, PreviewFromFenRequestDto, PreviewMoveIntentDto,
    SessionCreatedDto, SessionTreeSnapshotDto, VariationNodeDto, VariationTreeDto,
};

static NEXT_SESSION_ID: AtomicU64 = AtomicU64::new(1);
static SESSIONS: OnceLock<Mutex<BTreeMap<u64, GameSession>>> = OnceLock::new();

fn session_map() -> &'static Mutex<BTreeMap<u64, GameSession>> {
    SESSIONS.get_or_init(|| Mutex::new(BTreeMap::new()))
}

fn serialize_envelope<T: Serialize>(env: BridgeEnvelope<T>) -> String {
    match serde_json::to_string(&env) {
        Ok(json) => json,
        Err(e) => format!(
            r#"{{"ok":false,"data":null,"error":{{"code":"SerializationError","message":"{}"}}}}"#,
            e.to_string().replace('"', "\\\"")
        ),
    }
}

fn err_json<T: Serialize>(code: &str, msg: impl Into<String>) -> String {
    serialize_envelope(BridgeEnvelope::<T>::err(BridgeErrorDto::bridge(code, msg)))
}

/// Creates a new `GameSession` (standard start when `fen` is `None`/empty).
pub fn handle_create_session(fen: Option<&str>) -> String {
    let sess_res = match fen.map(str::trim).filter(|s| !s.is_empty()) {
        Some(f) => GameSession::from_fen(f),
        None => GameSession::new(),
    };
    let sess = match sess_res {
        Ok(s) => s,
        Err(e) => {
            return serialize_envelope(BridgeEnvelope::<SessionCreatedDto>::err(
                BridgeErrorDto::from_studio(&e),
            ))
        }
    };

    let snapshot = match sess.snapshot() {
        Ok(sn) => sn,
        Err(e) => {
            return serialize_envelope(BridgeEnvelope::<SessionCreatedDto>::err(
                BridgeErrorDto::from_studio(&e),
            ))
        }
    };
    let legal = match sess.legal_moves() {
        Ok(m) => m,
        Err(e) => {
            return serialize_envelope(BridgeEnvelope::<SessionCreatedDto>::err(
                BridgeErrorDto::from_studio(&e),
            ))
        }
    };

    let id = NEXT_SESSION_ID.fetch_add(1, Ordering::Relaxed);
    let mut guard = match session_map().lock() {
        Ok(g) => g,
        Err(_) => {
            return err_json::<SessionCreatedDto>("MutexPoisoned", "session registry poisoned")
        }
    };
    let board = sess.board().clone();
    guard.insert(id, sess);

    serialize_envelope(BridgeEnvelope::success(SessionCreatedDto {
        session_id: id,
        snapshot: BoardSnapshotDto::from(&snapshot),
        legal_moves: LegalMoveDto::vec_from_board(&board, &legal),
    }))
}

/// Destroys a previously created session handle.
pub fn handle_destroy_session(session_id: u64) -> String {
    let mut guard = match session_map().lock() {
        Ok(g) => g,
        Err(_) => return err_json::<bool>("MutexPoisoned", "session registry poisoned"),
    };
    let removed = guard.remove(&session_id).is_some();
    if removed {
        serialize_envelope(BridgeEnvelope::success(true))
    } else {
        err_json::<bool>("UnknownSession", format!("unknown session_id {session_id}"))
    }
}

/// Fetches the current authoritative [`BoardSnapshotDto`].
pub fn handle_snapshot(session_id: u64) -> String {
    let guard = match session_map().lock() {
        Ok(g) => g,
        Err(_) => {
            return err_json::<BoardSnapshotDto>("MutexPoisoned", "session registry poisoned")
        }
    };
    let Some(sess) = guard.get(&session_id) else {
        return err_json::<BoardSnapshotDto>(
            "UnknownSession",
            format!("unknown session_id {session_id}"),
        );
    };
    match sess.snapshot() {
        Ok(snap) => serialize_envelope(BridgeEnvelope::success(BoardSnapshotDto::from(&snap))),
        Err(e) => serialize_envelope(BridgeEnvelope::<BoardSnapshotDto>::err(
            BridgeErrorDto::from_studio(&e),
        )),
    }
}

/// Fetches all legal moves at the session's active position.
pub fn handle_legal_moves(session_id: u64) -> String {
    let guard = match session_map().lock() {
        Ok(g) => g,
        Err(_) => {
            return err_json::<Vec<LegalMoveDto>>("MutexPoisoned", "session registry poisoned")
        }
    };
    let Some(sess) = guard.get(&session_id) else {
        return err_json::<Vec<LegalMoveDto>>(
            "UnknownSession",
            format!("unknown session_id {session_id}"),
        );
    };
    match sess.legal_moves() {
        Ok(moves) => {
            let dtos = LegalMoveDto::vec_from_board(sess.board(), &moves);
            serialize_envelope(BridgeEnvelope::success(dtos))
        }
        Err(e) => serialize_envelope(BridgeEnvelope::<Vec<LegalMoveDto>>::err(
            BridgeErrorDto::from_studio(&e),
        )),
    }
}

/// Applies a [`MoveIntentDto`] JSON payload to `session_id`.
pub fn handle_apply_move(session_id: u64, intent_json: &str) -> String {
    let intent_dto: MoveIntentDto = match serde_json::from_str(intent_json) {
        Ok(d) => d,
        Err(e) => {
            return err_json::<CommittedTransitionDto>(
                "InvalidPayload",
                format!("failed to parse MoveIntentDto: {e}"),
            );
        }
    };
    let intent = match intent_dto.try_into_core() {
        Ok(i) => i,
        Err(e) => {
            return serialize_envelope(BridgeEnvelope::<CommittedTransitionDto>::err(
                BridgeErrorDto::from_studio(&e),
            ));
        }
    };

    let mut guard = match session_map().lock() {
        Ok(g) => g,
        Err(_) => {
            return err_json::<CommittedTransitionDto>(
                "MutexPoisoned",
                "session registry poisoned",
            );
        }
    };
    let Some(sess) = guard.get_mut(&session_id) else {
        return err_json::<CommittedTransitionDto>(
            "UnknownSession",
            format!("unknown session_id {session_id}"),
        );
    };

    let transition = match sess.apply_move(intent) {
        Ok(t) => t,
        Err(e) => {
            return serialize_envelope(BridgeEnvelope::<CommittedTransitionDto>::err(
                BridgeErrorDto::from_studio(&e),
            ));
        }
    };
    let legal = match sess.legal_moves() {
        Ok(m) => m,
        Err(e) => {
            return serialize_envelope(BridgeEnvelope::<CommittedTransitionDto>::err(
                BridgeErrorDto::from_studio(&e),
            ));
        }
    };

    serialize_envelope(BridgeEnvelope::success(CommittedTransitionDto::from_core(
        &transition,
        &legal,
    )))
}

/// Undoes the last move in `session_id` guarded by `expected_epoch`.
pub fn handle_undo(session_id: u64, expected_epoch: u64) -> String {
    let mut guard = match session_map().lock() {
        Ok(g) => g,
        Err(_) => {
            return err_json::<CommittedTransitionDto>(
                "MutexPoisoned",
                "session registry poisoned",
            );
        }
    };
    let Some(sess) = guard.get_mut(&session_id) else {
        return err_json::<CommittedTransitionDto>(
            "UnknownSession",
            format!("unknown session_id {session_id}"),
        );
    };
    let transition = match sess.undo(expected_epoch) {
        Ok(t) => t,
        Err(e) => {
            return serialize_envelope(BridgeEnvelope::<CommittedTransitionDto>::err(
                BridgeErrorDto::from_studio(&e),
            ));
        }
    };
    let legal = match sess.legal_moves() {
        Ok(m) => m,
        Err(e) => {
            return serialize_envelope(BridgeEnvelope::<CommittedTransitionDto>::err(
                BridgeErrorDto::from_studio(&e),
            ));
        }
    };
    serialize_envelope(BridgeEnvelope::success(CommittedTransitionDto::from_core(
        &transition,
        &legal,
    )))
}

/// Redoes move along `child_index` in `session_id` guarded by `expected_epoch`.
pub fn handle_redo(session_id: u64, expected_epoch: u64, child_index: usize) -> String {
    let mut guard = match session_map().lock() {
        Ok(g) => g,
        Err(_) => {
            return err_json::<CommittedTransitionDto>(
                "MutexPoisoned",
                "session registry poisoned",
            );
        }
    };
    let Some(sess) = guard.get_mut(&session_id) else {
        return err_json::<CommittedTransitionDto>(
            "UnknownSession",
            format!("unknown session_id {session_id}"),
        );
    };
    let transition = match sess.redo(expected_epoch, child_index) {
        Ok(t) => t,
        Err(e) => {
            return serialize_envelope(BridgeEnvelope::<CommittedTransitionDto>::err(
                BridgeErrorDto::from_studio(&e),
            ));
        }
    };
    let legal = match sess.legal_moves() {
        Ok(m) => m,
        Err(e) => {
            return serialize_envelope(BridgeEnvelope::<CommittedTransitionDto>::err(
                BridgeErrorDto::from_studio(&e),
            ));
        }
    };
    serialize_envelope(BridgeEnvelope::success(CommittedTransitionDto::from_core(
        &transition,
        &legal,
    )))
}

/// Jumps directly to `node_id` in `session_id` guarded by `expected_epoch`.
pub fn handle_jump_to_node(session_id: u64, expected_epoch: u64, node_id: usize) -> String {
    let mut guard = match session_map().lock() {
        Ok(g) => g,
        Err(_) => {
            return err_json::<BoardSnapshotDto>("MutexPoisoned", "session registry poisoned")
        }
    };
    let Some(sess) = guard.get_mut(&session_id) else {
        return err_json::<BoardSnapshotDto>(
            "UnknownSession",
            format!("unknown session_id {session_id}"),
        );
    };
    match sess.jump_to_node(expected_epoch, NodeId(node_id)) {
        Ok(snap) => serialize_envelope(BridgeEnvelope::success(BoardSnapshotDto::from(&snap))),
        Err(e) => serialize_envelope(BridgeEnvelope::<BoardSnapshotDto>::err(
            BridgeErrorDto::from_studio(&e),
        )),
    }
}

/// Runs isolated read-only preview moves from `session_id` without mutating it.
pub fn handle_preview_from_session(session_id: u64, moves_json: &str) -> String {
    let dtos: Vec<PreviewMoveIntentDto> = match serde_json::from_str(moves_json) {
        Ok(d) => d,
        Err(e) => {
            return err_json::<Vec<CommittedTransitionDto>>(
                "InvalidPayload",
                format!("failed to parse preview moves: {e}"),
            );
        }
    };
    let mut intents = Vec::with_capacity(dtos.len());
    for dto in &dtos {
        match dto.try_into_core() {
            Ok(i) => intents.push(i),
            Err(e) => {
                return serialize_envelope(BridgeEnvelope::<Vec<CommittedTransitionDto>>::err(
                    BridgeErrorDto::from_studio(&e),
                ));
            }
        }
    }

    let guard = match session_map().lock() {
        Ok(g) => g,
        Err(_) => {
            return err_json::<Vec<CommittedTransitionDto>>(
                "MutexPoisoned",
                "session registry poisoned",
            );
        }
    };
    let Some(sess) = guard.get(&session_id) else {
        return err_json::<Vec<CommittedTransitionDto>>(
            "UnknownSession",
            format!("unknown session_id {session_id}"),
        );
    };

    match preview_moves_from_session(sess, &intents) {
        Ok(transitions) => {
            let out: Vec<CommittedTransitionDto> = transitions
                .iter()
                .map(|t| CommittedTransitionDto::from_core(t, &[]))
                .collect();
            serialize_envelope(BridgeEnvelope::success(out))
        }
        Err(e) => serialize_envelope(BridgeEnvelope::<Vec<CommittedTransitionDto>>::err(
            BridgeErrorDto::from_studio(&e),
        )),
    }
}

/// Runs isolated read-only preview moves from a FEN payload.
pub fn handle_preview_from_fen(req_json: &str) -> String {
    let req: PreviewFromFenRequestDto = match serde_json::from_str(req_json) {
        Ok(r) => r,
        Err(e) => {
            return err_json::<Vec<CommittedTransitionDto>>(
                "InvalidPayload",
                format!("failed to parse PreviewFromFenRequestDto: {e}"),
            );
        }
    };
    let mut intents: Vec<PreviewMoveIntent> = Vec::with_capacity(req.moves.len());
    for dto in &req.moves {
        match dto.try_into_core() {
            Ok(i) => intents.push(i),
            Err(e) => {
                return serialize_envelope(BridgeEnvelope::<Vec<CommittedTransitionDto>>::err(
                    BridgeErrorDto::from_studio(&e),
                ));
            }
        }
    }

    match preview_moves_from_fen(&req.base_fen, &intents) {
        Ok(transitions) => {
            let out: Vec<CommittedTransitionDto> = transitions
                .iter()
                .map(|t| CommittedTransitionDto::from_core(t, &[]))
                .collect();
            serialize_envelope(BridgeEnvelope::success(out))
        }
        Err(e) => serialize_envelope(BridgeEnvelope::<Vec<CommittedTransitionDto>>::err(
            BridgeErrorDto::from_studio(&e),
        )),
    }
}

/// Parses a PGN string and stores the resulting session in the registry.
pub fn handle_parse_pgn(pgn: &str) -> String {
    let parsed = match parse_pgn(pgn) {
        Ok(g) => g,
        Err(e) => {
            return serialize_envelope(BridgeEnvelope::<PgnSessionCreatedDto>::err(
                BridgeErrorDto::from_studio(&e),
            ));
        }
    };

    let mainline_san = parsed.session.mainline_san();
    let snapshot = match parsed.session.snapshot() {
        Ok(sn) => sn,
        Err(e) => {
            return serialize_envelope(BridgeEnvelope::<PgnSessionCreatedDto>::err(
                BridgeErrorDto::from_studio(&e),
            ));
        }
    };
    let legal = match parsed.session.legal_moves() {
        Ok(m) => m,
        Err(e) => {
            return serialize_envelope(BridgeEnvelope::<PgnSessionCreatedDto>::err(
                BridgeErrorDto::from_studio(&e),
            ));
        }
    };

    let id = NEXT_SESSION_ID.fetch_add(1, Ordering::Relaxed);
    let mut guard = match session_map().lock() {
        Ok(g) => g,
        Err(_) => {
            return err_json::<PgnSessionCreatedDto>("MutexPoisoned", "session registry poisoned");
        }
    };
    let board = parsed.session.board().clone();
    guard.insert(id, parsed.session);

    serialize_envelope(BridgeEnvelope::success(PgnSessionCreatedDto {
        session_id: id,
        result: parsed.result.as_str().to_owned(),
        headers: parsed.headers,
        mainline_san,
        snapshot: BoardSnapshotDto::from(&snapshot),
        legal_moves: LegalMoveDto::vec_from_board(&board, &legal),
    }))
}

fn build_variation_tree_dto(sess: &GameSession) -> Result<VariationTreeDto, StudioError> {
    let raw_nodes = sess.nodes();
    let mut nodes_out = Vec::new();
    let mut stack: Vec<(usize, usize)> = vec![(0, 0)];

    while let Some((nid, ply)) = stack.pop() {
        let Some(node) = raw_nodes.get(nid).filter(|n| n.active) else {
            continue;
        };
        let active_children: Vec<usize> = node
            .children
            .iter()
            .copied()
            .map(|c| c.0)
            .filter(|&cid| raw_nodes.get(cid).is_some_and(|cn| cn.active))
            .collect();

        for &cid in active_children.iter().rev() {
            stack.push((cid, ply + 1));
        }

        nodes_out.push(VariationNodeDto {
            id: node.id.0,
            parent_id: node.parent.map(|p| p.0),
            children_ids: active_children,
            ply,
            san: node.san.clone(),
            uci: node.uci.clone(),
            fen: to_fen(&node.board),
            side_to_move: color_name(node.board.side_to_move()),
            comment: node.comment.clone(),
            nags: node.nags.clone(),
        });
    }

    Ok(VariationTreeDto {
        epoch: sess.epoch(),
        root_id: 0,
        current_node_id: sess.current_node_id().0,
        active_path_ids: sess.path_to_current().into_iter().map(|id| id.0).collect(),
        nodes: nodes_out,
    })
}

fn color_name(c: chess_core::Color) -> String {
    match c {
        chess_core::Color::White => "white".to_owned(),
        chess_core::Color::Black => "black".to_owned(),
    }
}

fn serialize_session_tree(sess: &GameSession) -> String {
    let snapshot = match sess.snapshot() {
        Ok(sn) => sn,
        Err(e) => {
            return serialize_envelope(BridgeEnvelope::<SessionTreeSnapshotDto>::err(
                BridgeErrorDto::from_studio(&e),
            ));
        }
    };
    let legal = match sess.legal_moves() {
        Ok(m) => m,
        Err(e) => {
            return serialize_envelope(BridgeEnvelope::<SessionTreeSnapshotDto>::err(
                BridgeErrorDto::from_studio(&e),
            ));
        }
    };
    let tree = match build_variation_tree_dto(sess) {
        Ok(t) => t,
        Err(e) => {
            return serialize_envelope(BridgeEnvelope::<SessionTreeSnapshotDto>::err(
                BridgeErrorDto::from_studio(&e),
            ));
        }
    };

    serialize_envelope(BridgeEnvelope::success(SessionTreeSnapshotDto {
        snapshot: BoardSnapshotDto::from(&snapshot),
        legal_moves: LegalMoveDto::vec_from_board(sess.board(), &legal),
        tree,
    }))
}

fn with_session_tree_mutation<F>(session_id: u64, mutate: F) -> String
where
    F: FnOnce(&mut GameSession) -> Result<(), StudioError>,
{
    let mut guard = match session_map().lock() {
        Ok(g) => g,
        Err(_) => {
            return err_json::<SessionTreeSnapshotDto>(
                "MutexPoisoned",
                "session registry poisoned",
            );
        }
    };
    let Some(sess) = guard.get_mut(&session_id) else {
        return err_json::<SessionTreeSnapshotDto>(
            "InvalidSession",
            format!("unknown session id {session_id}"),
        );
    };
    if let Err(e) = mutate(sess) {
        return serialize_envelope(BridgeEnvelope::<SessionTreeSnapshotDto>::err(
            BridgeErrorDto::from_studio(&e),
        ));
    }
    serialize_session_tree(sess)
}

/// Returns the complete active variation tree snapshot for `session_id`.
pub fn handle_get_variation_tree(session_id: u64) -> String {
    with_session_tree_mutation(session_id, |_| Ok(()))
}

/// Promotes `node_id` to mainline branch of its parent in the variation tree.
pub fn handle_promote_variation(session_id: u64, expected_epoch: u64, node_id: usize) -> String {
    with_session_tree_mutation(session_id, |sess| {
        sess.promote_variation(expected_epoch, NodeId(node_id))
            .map(|_| ())
    })
}

/// Deletes the variation subtree rooted at `node_id`.
pub fn handle_delete_variation(session_id: u64, expected_epoch: u64, node_id: usize) -> String {
    with_session_tree_mutation(session_id, |sess| {
        sess.delete_variation(expected_epoch, NodeId(node_id))
            .map(|_| ())
    })
}

/// Sets or clears (`null`/empty JSON string) the study comment on `node_id`.
pub fn handle_set_node_comment(
    session_id: u64,
    expected_epoch: u64,
    node_id: usize,
    comment_json: &str,
) -> String {
    let parsed: Option<String> = match serde_json::from_str(comment_json) {
        Ok(c) => c,
        Err(e) => {
            return err_json::<SessionTreeSnapshotDto>(
                "InvalidPayload",
                format!("failed to parse comment JSON: {e}"),
            );
        }
    };
    let normalized = parsed.and_then(|s| {
        let trimmed = s.trim();
        if trimmed.is_empty() {
            None
        } else {
            Some(trimmed.to_owned())
        }
    });
    with_session_tree_mutation(session_id, |sess| {
        sess.set_comment(expected_epoch, NodeId(node_id), normalized)
            .map(|_| ())
    })
}

/// Replaces Numeric Annotation Glyphs (`Vec<u8>`) on `node_id`.
pub fn handle_set_node_nags(
    session_id: u64,
    expected_epoch: u64,
    node_id: usize,
    nags_json: &str,
) -> String {
    let nags: Vec<u8> = match serde_json::from_str(nags_json) {
        Ok(v) => v,
        Err(e) => {
            return err_json::<SessionTreeSnapshotDto>(
                "InvalidPayload",
                format!("failed to parse NAG list JSON: {e}"),
            );
        }
    };
    with_session_tree_mutation(session_id, |sess| {
        sess.set_nags(expected_epoch, NodeId(node_id), nags)
            .map(|_| ())
    })
}
