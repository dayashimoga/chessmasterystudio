//! Authoritative Chess Game-to-Video Timeline Planner (`ROADMAP.md` Subphase `8.1.1`, `ADR-0008`).
//!
//! Compiles any valid PGN into an immutable, `chess_core::parse_pgn`-verified
//! ply-by-ply timeline (`ply 0` initial board + every White and Black move)
//! with deterministic frame counts, move highlights, checking-king squares,
//! directional arrows, and bounded metadata (`O(N plies)` metadata, zero pixel buffers).

use chess_core::{parse_pgn, BoardSnapshot, Color, PieceDelta, PieceKind};
use serde::{Deserialize, Serialize};

/// Aspect ratio presets for Video Studio export (`8.1.1` / `8.2.1`).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize, Default)]
#[serde(rename_all = "snake_case")]
pub enum VideoAspectPreset {
    /// 16:9 widescreen desktop / YouTube format.
    #[default]
    Landscape16x9,
    /// 9:16 vertical mobile / Shorts / Reels format.
    Portrait9x16,
    /// 1:1 square social feed format.
    Square1x1,
}

/// Output resolution presets (`720p` or `1080p`).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize, Default)]
#[serde(rename_all = "snake_case")]
pub enum VideoResolutionPreset {
    /// 720p HD (`1280x720`, `720x1280`, or `720x720`).
    #[default]
    Hd720p,
    /// 1080p Full HD (`1920x1080`, `1080x1920`, or `1080x1080`).
    FullHd1080p,
}

impl VideoResolutionPreset {
    /// Resolves pixel `(width, height)` for a given [`VideoAspectPreset`].
    pub const fn dimensions(self, aspect: VideoAspectPreset) -> (u32, u32) {
        match (self, aspect) {
            (Self::Hd720p, VideoAspectPreset::Landscape16x9) => (1280, 720),
            (Self::Hd720p, VideoAspectPreset::Portrait9x16) => (720, 1280),
            (Self::Hd720p, VideoAspectPreset::Square1x1) => (720, 720),
            (Self::FullHd1080p, VideoAspectPreset::Landscape16x9) => (1920, 1080),
            (Self::FullHd1080p, VideoAspectPreset::Portrait9x16) => (1080, 1920),
            (Self::FullHd1080p, VideoAspectPreset::Square1x1) => (1080, 1080),
        }
    }
}

fn default_fps() -> u32 {
    30
}

fn default_ms_per_ply() -> u32 {
    1000
}

fn default_intro_ms() -> u32 {
    800
}

fn default_outro_ms() -> u32 {
    1600
}

fn default_true() -> bool {
    true
}

/// Request parameters to compile an authoritative PGN into a [`VideoRenderPlan`].
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct VideoRenderRequest {
    /// Complete valid PGN source text.
    pub pgn: String,
    /// Optional custom title overriding PGN `Event` / player header.
    #[serde(default)]
    pub title: Option<String>,
    /// Target aspect ratio (`landscape16x9`, `portrait9x16`, `square1x1`).
    #[serde(default)]
    pub aspect: VideoAspectPreset,
    /// Target resolution tier (`hd720p` or `full_hd1080p`).
    #[serde(default)]
    pub resolution: VideoResolutionPreset,
    /// Output frames per second (`1..=60`, default `30`).
    #[serde(default = "default_fps")]
    pub fps: u32,
    /// Hold duration in milliseconds for each mainline move (`200..=10000`).
    #[serde(default = "default_ms_per_ply")]
    pub ms_per_ply: u32,
    /// Hold duration in milliseconds for initial ply `0` board (`0..=10000`).
    #[serde(default = "default_intro_ms")]
    pub intro_ms: u32,
    /// Extra hold duration in milliseconds added to the final ply (`0..=15000`).
    #[serde(default = "default_outro_ms")]
    pub outro_ms: u32,
    /// Whether to emit move-vector arrows for each ply.
    #[serde(default = "default_true")]
    pub include_arrows: bool,
    /// Whether to carry PGN move annotations into ply subtitles.
    #[serde(default = "default_true")]
    pub include_annotations: bool,
    /// Optional legal/historical attribution line displayed in footer.
    #[serde(default)]
    pub source_attribution: Option<String>,
}

/// Authoritative specification for a single ply step (`0` = start, `1..=N` = moves).
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct VideoPlyFrameSpec {
    /// 0-based ply index (`0` = start position; odd = White move; even > 0 = Black move).
    pub ply: usize,
    /// Human-readable move label (`"Start"`, `"1. e4"`, `"1... c5"`).
    pub move_number_label: String,
    /// Canonical FIDE SAN (`"Start"` for ply 0).
    pub san: String,
    /// UCI notation (`""` for ply 0).
    pub uci: String,
    /// Side that moved (`"initial"`, `"white"`, or `"black"`).
    pub side_to_move: String,
    /// Canonical FEN from `chess_core`.
    pub fen: String,
    /// Move origin square for highlight rendering.
    pub from_square: Option<String>,
    /// Move destination square for highlight rendering.
    pub to_square: Option<String>,
    /// Square of checked king if side-to-move is in check.
    pub checking_king_square: Option<String>,
    /// Directional arrow origin square (when enabled).
    pub arrow_from: Option<String>,
    /// Directional arrow destination square (when enabled).
    pub arrow_to: Option<String>,
    /// Optional PGN annotation attached to this ply.
    pub comment: Option<String>,
    /// Exact video frame count allocated to this ply (`>= 1`).
    pub frame_count: u32,
    /// Nominal hold duration for this ply in milliseconds.
    pub duration_ms: u32,
    /// Authoritative `chess_core` snapshot for FFI/rasterizer conversion.
    #[serde(skip)]
    pub core_snapshot: Option<BoardSnapshot>,
    /// Authoritative `chess_core` piece deltas from previous ply -> this ply.
    #[serde(skip)]
    pub core_deltas: Vec<PieceDelta>,
}

/// Bounded-memory render plan mapping 1 PGN mainline -> ordered ply frames.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct VideoRenderPlan {
    /// Banner title.
    pub title: String,
    /// White player header (`?` fallback).
    pub white: String,
    /// Black player header (`?` fallback).
    pub black: String,
    /// Event header (`Studio Analysis` fallback).
    pub event: String,
    /// Date/year string from PGN headers.
    pub date: String,
    /// PGN result (`1-0`, `0-1`, `1/2-1/2`, `*`).
    pub result: String,
    /// Resolved aspect preset.
    pub aspect: VideoAspectPreset,
    /// Resolved resolution preset.
    pub resolution: VideoResolutionPreset,
    /// Target frame width in pixels.
    pub width: u32,
    /// Target frame height in pixels.
    pub height: u32,
    /// Target FPS.
    pub fps: u32,
    /// Total number of moves (`frames.len() - 1`).
    pub total_plies: usize,
    /// Exact total video frame count (`sum(frame.frame_count)`).
    pub total_frames: u32,
    /// Total duration in milliseconds (`sum(frame.duration_ms)`).
    pub total_duration_ms: u32,
    /// Attribution line rendered on frames.
    pub source_attribution: String,
    /// Chronological per-ply render specs (`1 + total_plies`).
    pub frames: Vec<VideoPlyFrameSpec>,
}

fn frame_count_for_duration(duration_ms: u32, fps: u32) -> u32 {
    let raw = ((u64::from(duration_ms) * u64::from(fps)) + 500) / 1000;
    raw.max(1).min(u64::from(u32::MAX)) as u32
}

fn find_checking_king_square(snap: &BoardSnapshot) -> Option<String> {
    if !snap.in_check {
        return None;
    }
    snap.pieces
        .iter()
        .find(|p| p.kind == PieceKind::King && p.color == snap.side_to_move)
        .map(|p| p.square.to_algebraic())
}

/// Compiles and validates a PGN into a deterministic per-ply [`VideoRenderPlan`]
/// strictly backed by `chess_core::parse_pgn`.
pub fn build_video_render_plan(req: &VideoRenderRequest) -> Result<VideoRenderPlan, String> {
    let trimmed_pgn = req.pgn.trim();
    if trimmed_pgn.is_empty() {
        return Err("PGN input cannot be empty for video planning".to_owned());
    }
    if req.fps == 0 || req.fps > 60 {
        return Err(format!("video fps {} must be within 1..=60", req.fps));
    }
    let ms_per_ply = req.ms_per_ply.clamp(200, 10_000);
    let intro_ms = req.intro_ms.clamp(0, 10_000);
    let outro_ms = req.outro_ms.clamp(0, 15_000);

    let game =
        parse_pgn(trimmed_pgn).map_err(|e| format!("failed to parse PGN via chess_core: {e:?}"))?;
    let nodes = game.session.nodes();

    let mut mainline_indices = Vec::new();
    let mut cursor = Some(0usize);
    while let Some(idx) = cursor {
        let node = nodes
            .get(idx)
            .ok_or_else(|| format!("dangling PGN node index {idx}"))?;
        mainline_indices.push(idx);
        cursor = node.children.first().map(|c| c.0);
    }
    if mainline_indices.is_empty() {
        return Err("missing root board node in parsed PGN".to_owned());
    }

    let total_plies = mainline_indices.len().saturating_sub(1);
    let (width, height) = req.resolution.dimensions(req.aspect);
    let mut frames = Vec::with_capacity(mainline_indices.len());
    let mut total_frames = 0_u32;
    let mut total_duration_ms = 0_u32;

    for (ply, &node_idx) in mainline_indices.iter().enumerate() {
        let node = &nodes[node_idx];
        let snap = node.board.to_snapshot(ply as u64);
        let checking_king_square = find_checking_king_square(&snap);

        let (move_number_label, san, uci, side_to_move, from_square, to_square, duration_ms) =
            if ply == 0 {
                let dur = if intro_ms == 0 {
                    ms_per_ply.min(400)
                } else {
                    intro_ms
                };
                (
                    "Start".to_owned(),
                    "Start".to_owned(),
                    String::new(),
                    "initial".to_owned(),
                    None,
                    None,
                    dur,
                )
            } else {
                let san_str = node.san.clone().unwrap_or_else(|| "?".to_owned());
                let uci_str = node.uci.clone().unwrap_or_default();
                let mover = match snap.side_to_move {
                    Color::White => "black",
                    Color::Black => "white",
                };
                let move_num = (ply - 1) / 2 + 1;
                let label = if mover == "white" {
                    format!("{move_num}. {san_str}")
                } else {
                    format!("{move_num}... {san_str}")
                };
                let (from_sq, to_sq) = if uci_str.len() >= 4 {
                    (
                        Some(uci_str[0..2].to_owned()),
                        Some(uci_str[2..4].to_owned()),
                    )
                } else {
                    (None, None)
                };
                let dur = if ply == total_plies {
                    ms_per_ply.saturating_add(outro_ms)
                } else {
                    ms_per_ply
                };
                (
                    label,
                    san_str,
                    uci_str,
                    mover.to_owned(),
                    from_sq,
                    to_sq,
                    dur,
                )
            };

        let frame_count = frame_count_for_duration(duration_ms, req.fps);
        total_frames = total_frames.saturating_add(frame_count);
        total_duration_ms = total_duration_ms.saturating_add(duration_ms);

        let (arrow_from, arrow_to) = if req.include_arrows && ply > 0 {
            (from_square.clone(), to_square.clone())
        } else {
            (None, None)
        };

        frames.push(VideoPlyFrameSpec {
            ply,
            move_number_label,
            san,
            uci,
            side_to_move,
            fen: snap.fen.clone(),
            from_square,
            to_square,
            checking_king_square,
            arrow_from,
            arrow_to,
            comment: if req.include_annotations {
                node.comment.clone()
            } else {
                None
            },
            frame_count,
            duration_ms,
            core_snapshot: Some(snap),
            core_deltas: node.forward_deltas.clone(),
        });
    }

    let white = game
        .header("White")
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .unwrap_or("White")
        .to_owned();
    let black = game
        .header("Black")
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .unwrap_or("Black")
        .to_owned();
    let event = game
        .header("Event")
        .map(str::trim)
        .filter(|s| !s.is_empty() && *s != "?")
        .unwrap_or("Chess Mastery Studio")
        .to_owned();
    let date = game
        .header("Date")
        .map(str::trim)
        .filter(|s| !s.is_empty() && *s != "????.??.??")
        .unwrap_or("")
        .to_owned();
    let title = req
        .title
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .map(ToOwned::to_owned)
        .unwrap_or_else(|| format!("{white} vs {black}"));
    let source_attribution = req
        .source_attribution
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .unwrap_or("Rendered via Chess Mastery Studio (chess_core verified)")
        .to_owned();

    Ok(VideoRenderPlan {
        title,
        white,
        black,
        event,
        date,
        result: game.result.as_str().to_owned(),
        aspect: req.aspect,
        resolution: req.resolution,
        width,
        height,
        fps: req.fps,
        total_plies,
        total_frames,
        total_duration_ms,
        source_attribution,
        frames,
    })
}
