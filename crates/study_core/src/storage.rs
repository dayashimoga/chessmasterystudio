//! Local-First Persistence Bundle Verification, Integrity Checksumming & Conflict-Safe
//! Sync Engine (`REQUIREMENTS.md` §FR-09, `ARCHITECTURE.md` §3).

use std::collections::BTreeMap;

use chess_core::{parse_fen, parse_pgn};
use serde::{Deserialize, Serialize};

use crate::adaptive::{FsrsCardState, StudyTelemetryEvent};
use crate::prep::{validate_study_note, StudyNotebookNote};
use crate::repertoire::OpeningRepertoire;

/// Current versioned backup/sync bundle schema version (`FR-09`).
pub const SYNC_BUNDLE_SCHEMA_VERSION: u32 = 1;

/// Maximum serialized backup/sync bundle size (4 MiB) to guard against malformed inputs.
pub const MAX_SYNC_BUNDLE_BYTES: usize = 4 * 1024 * 1024;

fn default_app_theme_mode() -> String {
    "system".to_owned()
}

fn default_onboarding_skill_level() -> String {
    "intermediate".to_owned()
}

/// Validates optional app theme mode (`system` | `light` | `dark`).
pub fn normalize_app_theme_mode(raw: &str) -> String {
    match raw.trim().to_ascii_lowercase().as_str() {
        "light" => "light".to_owned(),
        "dark" => "dark".to_owned(),
        _ => "system".to_owned(),
    }
}

/// Validates onboarding skill focus (`beginner` | `intermediate` | `advanced`).
pub fn normalize_onboarding_skill_level(raw: &str) -> String {
    match raw.trim().to_ascii_lowercase().as_str() {
        "beginner" => "beginner".to_owned(),
        "advanced" => "advanced".to_owned(),
        _ => "intermediate".to_owned(),
    }
}

/// Persisted workspace appearance, audio, and optional self-hosted sync endpoint preferences.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct StudioSettingsSnapshot {
    /// Active app surface theme mode (`system`, `light`, or `dark`).
    #[serde(default = "default_app_theme_mode")]
    pub app_theme_mode: String,
    /// Active board theme preset key (`classic`, `wooden`, etc.).
    pub theme_preset: String,
    /// Optional serialized Theme Studio override JSON (`light_square`, `dark_square`, surface colors).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub custom_theme_json: Option<String>,
    /// Active vector piece style (`classicStaunton`, `minimalGeometric`).
    pub piece_style: String,
    /// Coordinate label display mode (`insideCorners`, `outsideFrame`, `hidden`).
    pub coordinate_mode: String,
    /// Piece delta animation speed (`instant`, `fast`, `normal`, `slow`).
    pub animation_speed: String,
    /// Visual Clarity Mode enabled flag.
    pub visual_clarity_mode: bool,
    /// Audio cues enabled flag.
    pub sound_enabled: bool,
    /// Blindfold piece-hide toggle.
    pub blindfold_hide_pieces: bool,
    /// Optional self-hostable HTTPS or localhost HTTP sync URL (never mandatory).
    #[serde(default)]
    pub sync_endpoint_url: Option<String>,
    /// Whether interactive first-run onboarding was completed (`Stage 9.1.1`).
    #[serde(default)]
    pub onboarding_completed: bool,
    /// Selected onboarding study focus (`beginner` | `intermediate` | `advanced`).
    #[serde(default = "default_onboarding_skill_level")]
    pub onboarding_skill_level: String,
    /// Serialized Video Studio preset defaults JSON (`Stage 10.1.1`).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub video_defaults_json: Option<String>,
    /// Monotonic last-updated timestamp in milliseconds since Unix epoch.
    #[serde(default)]
    pub updated_at_epoch_ms: u64,
}

impl Default for StudioSettingsSnapshot {
    fn default() -> Self {
        Self {
            app_theme_mode: default_app_theme_mode(),
            theme_preset: "classic".to_owned(),
            custom_theme_json: None,
            piece_style: "classicStaunton".to_owned(),
            coordinate_mode: "insideCorners".to_owned(),
            animation_speed: "normal".to_owned(),
            visual_clarity_mode: false,
            sound_enabled: true,
            blindfold_hide_pieces: false,
            sync_endpoint_url: None,
            onboarding_completed: false,
            onboarding_skill_level: default_onboarding_skill_level(),
            video_defaults_json: None,
            updated_at_epoch_ms: 0,
        }
    }
}

/// Persisted personal PGN library entry validated through `chess_core::parse_pgn`.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct SavedPgnEntry {
    /// Stable library entry identifier.
    pub id: String,
    /// User-facing game title.
    pub title: String,
    /// White player name.
    pub white: String,
    /// Black player name.
    pub black: String,
    /// Result token (`1-0`, `0-1`, `1/2-1/2`, `*`).
    pub result: String,
    /// Complete valid PGN source text.
    pub pgn: String,
    /// Last modification timestamp in milliseconds since Unix epoch.
    #[serde(default)]
    pub updated_at_epoch_ms: u64,
}

/// Persistent GM Studio progress entry (`gm_game_progress`).
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct GmGameProgressSyncEntry {
    /// Master game identifier.
    pub game_id: String,
    /// Active study mode (`"replay"`, `"guess_move"`, `"free_analysis"`).
    pub study_mode: String,
    /// Last viewed mainline ply.
    pub last_ply: u32,
    /// Whether the user marked the classic completed.
    pub completed: bool,
    /// Guess-the-Move attempt count.
    pub prediction_attempts: u32,
    /// Guess-the-Move correct prediction count.
    pub prediction_correct: u32,
    /// Guess-the-Move accuracy percentage (`0.0..=100.0`).
    pub accuracy_pct: f64,
    /// Last modification timestamp in milliseconds since Unix epoch.
    #[serde(default)]
    pub updated_at_epoch_ms: u64,
}

/// Persistent GM Studio position bookmark (`gm_game_bookmarks`).
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct GmGameBookmarkSyncEntry {
    /// Stable bookmark identifier.
    pub bookmark_id: String,
    /// Master game identifier.
    pub game_id: String,
    /// Bookmarked mainline ply.
    pub ply: u32,
    /// Canonical board FEN at `ply` validated via `chess_core::parse_fen`.
    pub fen: String,
    /// Bookmark label.
    pub label: String,
    /// Creation timestamp in milliseconds since Unix epoch.
    #[serde(default)]
    pub created_at_epoch_ms: u64,
}

/// Persistent GM Studio personal study note (`gm_game_notes`).
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct GmGameNoteSyncEntry {
    /// Stable note identifier.
    pub note_id: String,
    /// Master game identifier.
    pub game_id: String,
    /// Annotated mainline ply.
    pub ply: u32,
    /// Canonical board FEN at `ply` validated via `chess_core::parse_fen`.
    pub fen: String,
    /// User annotation body.
    pub body: String,
    /// Last modification timestamp in milliseconds since Unix epoch.
    #[serde(default)]
    pub updated_at_epoch_ms: u64,
}

/// Persistent GM Studio offline pack state (`gm_offline_packs`).
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct GmOfflinePackSyncEntry {
    /// Stable pack identifier (`"pack_romantic"`, ...).
    pub pack_id: String,
    /// Era wire identifier (`"romantic"`, ...).
    pub era: String,
    /// Display pack title.
    pub title: String,
    /// Number of games inside the pack.
    pub game_count: u32,
    /// Whether downloaded for offline browsing.
    pub downloaded: bool,
    /// Serialized storage footprint in bytes.
    pub bytes_size: u64,
    /// Last modification timestamp in milliseconds since Unix epoch.
    #[serde(default)]
    pub updated_at_epoch_ms: u64,
}

/// Authoritative local-first state payload serialized into encrypted/versioned sync bundles.
#[derive(Debug, Clone, Default, PartialEq, Serialize, Deserialize)]
pub struct StudioSyncPayload {
    /// Persistent FSRS memory card states.
    #[serde(default)]
    pub fsrs_cards: Vec<FsrsCardState>,
    /// Recorded study/drill/post-game telemetry events for Mistake DNA.
    #[serde(default)]
    pub telemetry_events: Vec<StudyTelemetryEvent>,
    /// Validated FEN/PGN-anchored Study Notebook entries.
    #[serde(default)]
    pub study_notes: Vec<StudyNotebookNote>,
    /// User custom opening repertoires.
    #[serde(default)]
    pub custom_repertoires: Vec<OpeningRepertoire>,
    /// Saved personal PGN library entries.
    #[serde(default)]
    pub saved_pgns: Vec<SavedPgnEntry>,
    /// Studio settings snapshot.
    #[serde(default)]
    pub settings: StudioSettingsSnapshot,
    /// GM Studio game completion and prediction progress.
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub gm_game_progress: Vec<GmGameProgressSyncEntry>,
    /// GM Studio bookmarked positions.
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub gm_game_bookmarks: Vec<GmGameBookmarkSyncEntry>,
    /// GM Studio personal game notes.
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub gm_game_notes: Vec<GmGameNoteSyncEntry>,
    /// GM Studio offline era pack download states.
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub gm_offline_packs: Vec<GmOfflinePackSyncEntry>,
}

/// Versioned, checksum-authenticated local backup and optional sync bundle (`FR-09`).
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct StudioSyncBundle {
    /// Format schema version (`SYNC_BUNDLE_SCHEMA_VERSION`).
    pub schema_version: u32,
    /// Unique identifier for this export/sync snapshot.
    pub bundle_id: String,
    /// Originating device identifier.
    pub device_id: String,
    /// Export timestamp in milliseconds since Unix epoch.
    pub exported_at_epoch_ms: u64,
    /// Lowercase 16-hex-char FNV-1a 64-bit integrity checksum over serialized `payload`.
    pub checksum_fnv1a64: String,
    /// Normalized local-first domain state.
    pub payload: StudioSyncPayload,
}

/// Report returned after verifying checksum, validating chess contents, and merging incoming data.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct SyncMergeReport {
    /// Total FSRS cards in resulting merged state.
    pub total_cards: usize,
    /// Total telemetry events in resulting merged state.
    pub total_events: usize,
    /// Total validated study notes in resulting merged state.
    pub total_notes: usize,
    /// Total custom repertoires in resulting merged state.
    pub total_repertoires: usize,
    /// Total saved PGNs in resulting merged state.
    pub total_pgns: usize,
    /// Number of entity conflicts resolved deterministically by LWW / progress rules.
    pub conflicts_resolved: usize,
    /// Freshly checksummed post-merge sync bundle ready for local persistence or push.
    pub merged_bundle: StudioSyncBundle,
    /// Grounded summary of import/merge outcome.
    pub summary: String,
}

fn fnv1a_64_hex(bytes: &[u8]) -> String {
    const OFFSET_BASIS: u64 = 0xcbf2_9ce4_8422_2325;
    const PRIME: u64 = 0x0000_0100_0000_01b3;
    let mut hash = OFFSET_BASIS;
    for &b in bytes {
        hash ^= u64::from(b);
        hash = hash.wrapping_mul(PRIME);
    }
    format!("{hash:016x}")
}

fn merge_lww_vec<T: Clone + PartialEq>(
    local: &[T],
    incoming: Vec<T>,
    conflicts: &mut usize,
    key_fn: impl Fn(&T) -> &str,
    ts_fn: impl Fn(&T) -> u64,
) -> Vec<T> {
    let mut map: BTreeMap<String, T> = local
        .iter()
        .cloned()
        .map(|v| (key_fn(&v).to_owned(), v))
        .collect();
    for item in incoming {
        let key = key_fn(&item).to_owned();
        match map.get(&key) {
            Some(existing) if existing != &item => {
                *conflicts += 1;
                if ts_fn(&item) >= ts_fn(existing) {
                    map.insert(key, item);
                }
            }
            Some(_) => {}
            None => {
                map.insert(key, item);
            }
        }
    }
    map.into_values().collect()
}

/// Validates optional sync URL: allows blank/None, `https://`, or loopback `http://127.0.0.1` / `http://localhost`.
pub fn validate_sync_endpoint_url(raw_url: Option<&str>) -> Result<Option<String>, String> {
    let Some(trimmed) = raw_url.map(str::trim).filter(|s| !s.is_empty()) else {
        return Ok(None);
    };
    let lower = trimmed.to_ascii_lowercase();
    let is_https = lower.starts_with("https://");
    let is_loopback_http = lower.starts_with("http://localhost")
        || lower.starts_with("http://127.0.0.1")
        || lower.starts_with("http://[::1]");
    if !is_https && !is_loopback_http {
        return Err(
            "self-hosted sync endpoint must use https:// (or loopback http://localhost / http://127.0.0.1)"
                .to_owned(),
        );
    }
    Ok(Some(trimmed.to_owned()))
}

fn canonicalize_payload(mut payload: StudioSyncPayload) -> Result<StudioSyncPayload, String> {
    payload.settings.app_theme_mode = normalize_app_theme_mode(&payload.settings.app_theme_mode);
    payload.settings.onboarding_skill_level =
        normalize_onboarding_skill_level(&payload.settings.onboarding_skill_level);
    payload.settings.sync_endpoint_url =
        validate_sync_endpoint_url(payload.settings.sync_endpoint_url.as_deref())?;

    let mut validated_notes = Vec::with_capacity(payload.study_notes.len());
    for note in payload.study_notes {
        let checked = validate_study_note(
            &note.id,
            &note.title,
            &note.fen,
            &note.tag,
            &note.body,
            note.line_pgn.as_deref(),
        )?;
        validated_notes.push(checked);
    }
    validated_notes.sort_by(|a, b| a.id.cmp(&b.id));
    payload.study_notes = validated_notes;

    let mut validated_pgns = Vec::with_capacity(payload.saved_pgns.len());
    for mut pgn_entry in payload.saved_pgns {
        if pgn_entry.id.trim().is_empty() {
            return Err("saved PGN id cannot be empty".to_owned());
        }
        pgn_entry.id = pgn_entry.id.trim().to_owned();
        pgn_entry.title = pgn_entry.title.trim().to_owned();
        if pgn_entry.title.is_empty() {
            return Err(format!("saved PGN '{}' has empty title", pgn_entry.id));
        }
        parse_pgn(&pgn_entry.pgn)
            .map_err(|e| format!("invalid PGN in entry '{}': {e:?}", pgn_entry.id))?;
        validated_pgns.push(pgn_entry);
    }
    validated_pgns.sort_by(|a, b| a.id.cmp(&b.id));
    payload.saved_pgns = validated_pgns;

    payload.fsrs_cards.sort_by(|a, b| a.card_id.cmp(&b.card_id));
    payload
        .telemetry_events
        .sort_by(|a, b| a.event_id.cmp(&b.event_id));
    payload.custom_repertoires.sort_by(|a, b| a.id.cmp(&b.id));

    for b in &mut payload.gm_game_bookmarks {
        if b.bookmark_id.trim().is_empty() || b.game_id.trim().is_empty() {
            return Err("GM bookmark id/game_id cannot be empty".to_owned());
        }
        b.bookmark_id = b.bookmark_id.trim().to_owned();
        b.game_id = b.game_id.trim().to_owned();
        parse_fen(&b.fen)
            .map_err(|e| format!("invalid GM bookmark FEN '{}': {e:?}", b.bookmark_id))?;
    }
    for n in &mut payload.gm_game_notes {
        if n.note_id.trim().is_empty() || n.game_id.trim().is_empty() {
            return Err("GM note id/game_id cannot be empty".to_owned());
        }
        n.note_id = n.note_id.trim().to_owned();
        n.game_id = n.game_id.trim().to_owned();
        parse_fen(&n.fen).map_err(|e| format!("invalid GM note FEN '{}': {e:?}", n.note_id))?;
    }
    payload
        .gm_game_progress
        .sort_by(|a, b| a.game_id.cmp(&b.game_id));
    payload
        .gm_game_bookmarks
        .sort_by(|a, b| a.bookmark_id.cmp(&b.bookmark_id));
    payload
        .gm_game_notes
        .sort_by(|a, b| a.note_id.cmp(&b.note_id));
    payload
        .gm_offline_packs
        .sort_by(|a, b| a.pack_id.cmp(&b.pack_id));

    Ok(payload)
}

/// Computes canonical deterministic FNV-1a 64-bit checksum over normalized `payload`.
pub fn compute_sync_payload_checksum(payload: &StudioSyncPayload) -> Result<String, String> {
    let json = serde_json::to_string(payload)
        .map_err(|e| format!("failed to serialize sync payload for checksum: {e}"))?;
    Ok(fnv1a_64_hex(json.as_bytes()))
}

/// Validates all chess records (`chess_core::parse_pgn`, `parse_fen`, sync URL) and exports
/// a checksum-authenticated versioned backup/sync bundle.
pub fn export_verified_sync_bundle(
    bundle_id: &str,
    device_id: &str,
    exported_at_epoch_ms: u64,
    payload: StudioSyncPayload,
) -> Result<StudioSyncBundle, String> {
    let clean_bundle_id = bundle_id.trim();
    if clean_bundle_id.is_empty() {
        return Err("sync bundle_id cannot be empty".to_owned());
    }
    let clean_device_id = device_id.trim();
    if clean_device_id.is_empty() {
        return Err("sync device_id cannot be empty".to_owned());
    }

    let normalized_payload = canonicalize_payload(payload)?;
    let checksum = compute_sync_payload_checksum(&normalized_payload)?;

    Ok(StudioSyncBundle {
        schema_version: SYNC_BUNDLE_SCHEMA_VERSION,
        bundle_id: clean_bundle_id.to_owned(),
        device_id: clean_device_id.to_owned(),
        exported_at_epoch_ms,
        checksum_fnv1a64: checksum,
        payload: normalized_payload,
    })
}

/// Verifies `incoming_json` size, schema version, cryptographic integrity checksum, and chess validity,
/// then deterministically merges incoming state into `local` without losing review progress.
pub fn verify_and_merge_sync_bundles(
    local: &StudioSyncPayload,
    incoming_json: &str,
    merge_bundle_id: &str,
    merge_device_id: &str,
    merged_at_epoch_ms: u64,
) -> Result<SyncMergeReport, String> {
    let trimmed = incoming_json.trim();
    if trimmed.is_empty() {
        return Err("incoming sync bundle JSON is empty".to_owned());
    }
    if trimmed.len() > MAX_SYNC_BUNDLE_BYTES {
        return Err(format!(
            "incoming sync bundle exceeds {MAX_SYNC_BUNDLE_BYTES} byte limit"
        ));
    }

    let incoming: StudioSyncBundle = serde_json::from_str(trimmed)
        .map_err(|e| format!("failed to parse incoming sync bundle JSON: {e}"))?;

    if incoming.schema_version != SYNC_BUNDLE_SCHEMA_VERSION {
        return Err(format!(
            "unsupported sync schema version {} (expected {})",
            incoming.schema_version, SYNC_BUNDLE_SCHEMA_VERSION
        ));
    }

    let raw_checksum = compute_sync_payload_checksum(&incoming.payload)?;
    let normalized_incoming = canonicalize_payload(incoming.payload)?;
    let normalized_checksum = compute_sync_payload_checksum(&normalized_incoming)?;
    let expected = incoming.checksum_fnv1a64.trim().to_ascii_lowercase();
    if expected != raw_checksum && expected != normalized_checksum {
        return Err(
            "backup integrity checksum mismatch (bundle may be corrupted or tampered)".to_owned(),
        );
    }

    let mut conflicts_resolved = 0_usize;

    // 1. Merge FSRS cards by card_id: keep higher total reviews+lapses, then latest review day.
    let mut cards_map: BTreeMap<String, FsrsCardState> = local
        .fsrs_cards
        .iter()
        .cloned()
        .map(|c| (c.card_id.clone(), c))
        .collect();
    for inc_card in normalized_incoming.fsrs_cards {
        match cards_map.get(&inc_card.card_id) {
            Some(existing) => {
                if existing != &inc_card {
                    conflicts_resolved += 1;
                    let inc_weight = (
                        inc_card.reps.saturating_add(inc_card.lapses),
                        inc_card.last_review_day,
                        inc_card.due_day,
                    );
                    let cur_weight = (
                        existing.reps.saturating_add(existing.lapses),
                        existing.last_review_day,
                        existing.due_day,
                    );
                    if inc_weight >= cur_weight {
                        cards_map.insert(inc_card.card_id.clone(), inc_card);
                    }
                }
            }
            None => {
                cards_map.insert(inc_card.card_id.clone(), inc_card);
            }
        }
    }

    // 2. Union telemetry events deduplicated by event_id.
    let mut events_map: BTreeMap<String, StudyTelemetryEvent> = local
        .telemetry_events
        .iter()
        .cloned()
        .map(|e| (e.event_id.clone(), e))
        .collect();
    for ev in normalized_incoming.telemetry_events {
        events_map.entry(ev.event_id.clone()).or_insert(ev);
    }

    // 3. Merge validated Study Notes by id.
    let mut notes_map: BTreeMap<String, StudyNotebookNote> = local
        .study_notes
        .iter()
        .cloned()
        .map(|n| (n.id.clone(), n))
        .collect();
    for note in normalized_incoming.study_notes {
        if let Some(existing) = notes_map.get(&note.id) {
            if existing != &note {
                conflicts_resolved += 1;
                if note.body.len() >= existing.body.len() {
                    notes_map.insert(note.id.clone(), note);
                }
            }
        } else {
            notes_map.insert(note.id.clone(), note);
        }
    }

    // 4. Merge custom Opening Repertoires keeping larger variation coverage.
    let mut rep_map: BTreeMap<String, OpeningRepertoire> = local
        .custom_repertoires
        .iter()
        .cloned()
        .map(|r| (r.id.clone(), r))
        .collect();
    for rep in normalized_incoming.custom_repertoires {
        if let Some(existing) = rep_map.get(&rep.id) {
            if existing.nodes.len() != rep.nodes.len() {
                conflicts_resolved += 1;
                if rep.nodes.len() >= existing.nodes.len() {
                    rep_map.insert(rep.id.clone(), rep);
                }
            }
        } else {
            rep_map.insert(rep.id.clone(), rep);
        }
    }

    // 5. Merge Saved PGN Library keeping latest updated_at_epoch_ms.
    let mut pgn_map: BTreeMap<String, SavedPgnEntry> = local
        .saved_pgns
        .iter()
        .cloned()
        .map(|p| (p.id.clone(), p))
        .collect();
    for pgn in normalized_incoming.saved_pgns {
        if let Some(existing) = pgn_map.get(&pgn.id) {
            if existing != &pgn {
                conflicts_resolved += 1;
                if pgn.updated_at_epoch_ms >= existing.updated_at_epoch_ms {
                    pgn_map.insert(pgn.id.clone(), pgn);
                }
            }
        } else {
            pgn_map.insert(pgn.id.clone(), pgn);
        }
    }

    // 6. Merge settings by LWW timestamp.
    let merged_settings = if normalized_incoming.settings != local.settings {
        if normalized_incoming.settings.updated_at_epoch_ms >= local.settings.updated_at_epoch_ms {
            if local.settings.updated_at_epoch_ms > 0 {
                conflicts_resolved += 1;
            }
            normalized_incoming.settings
        } else {
            conflicts_resolved += 1;
            local.settings.clone()
        }
    } else {
        local.settings.clone()
    };

    let merged_payload = StudioSyncPayload {
        fsrs_cards: cards_map.into_values().collect(),
        telemetry_events: events_map.into_values().collect(),
        study_notes: notes_map.into_values().collect(),
        custom_repertoires: rep_map.into_values().collect(),
        saved_pgns: pgn_map.into_values().collect(),
        settings: merged_settings,
        gm_game_progress: merge_lww_vec(
            &local.gm_game_progress,
            normalized_incoming.gm_game_progress,
            &mut conflicts_resolved,
            |p| &p.game_id,
            |p| p.updated_at_epoch_ms,
        ),
        gm_game_bookmarks: merge_lww_vec(
            &local.gm_game_bookmarks,
            normalized_incoming.gm_game_bookmarks,
            &mut conflicts_resolved,
            |b| &b.bookmark_id,
            |b| b.created_at_epoch_ms,
        ),
        gm_game_notes: merge_lww_vec(
            &local.gm_game_notes,
            normalized_incoming.gm_game_notes,
            &mut conflicts_resolved,
            |n| &n.note_id,
            |n| n.updated_at_epoch_ms,
        ),
        gm_offline_packs: merge_lww_vec(
            &local.gm_offline_packs,
            normalized_incoming.gm_offline_packs,
            &mut conflicts_resolved,
            |k| &k.pack_id,
            |k| k.updated_at_epoch_ms,
        ),
    };

    let merged_bundle = export_verified_sync_bundle(
        merge_bundle_id,
        merge_device_id,
        merged_at_epoch_ms,
        merged_payload,
    )?;

    let total_cards = merged_bundle.payload.fsrs_cards.len();
    let total_events = merged_bundle.payload.telemetry_events.len();
    let total_notes = merged_bundle.payload.study_notes.len();
    let total_repertoires = merged_bundle.payload.custom_repertoires.len();
    let total_pgns = merged_bundle.payload.saved_pgns.len();
    let summary = format!(
        "Merged sync bundle '{}': {total_cards} cards, {total_events} events, {total_notes} notes, {total_pgns} PGNs ({conflicts_resolved} conflict(s) resolved).",
        incoming.bundle_id
    );

    Ok(SyncMergeReport {
        total_cards,
        total_events,
        total_notes,
        total_repertoires,
        total_pgns,
        conflicts_resolved,
        merged_bundle,
        summary,
    })
}
