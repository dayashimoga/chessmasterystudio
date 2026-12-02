//! Authoritative Spaced Repetition Scheduler (FSRS), Mistake DNA Profiler,
//! and Adaptive Review Queue Prioritizer (`REQUIREMENTS.md` §FR-08, `ARCHITECTURE.md` §3).

use std::collections::BTreeMap;

use serde::{Deserialize, Serialize};

const FSRS_FACTOR: f64 = 19.0 / 81.0;
const FSRS_DECAY: f64 = -0.5;
const MIN_STABILITY: f64 = 0.1;
const MAX_STABILITY: f64 = 3650.0;
const MIN_DIFFICULTY: f64 = 1.0;
const MAX_DIFFICULTY: f64 = 10.0;

/// FSRS 4-grade recall rating (`1=Again`, `2=Hard`, `3=Good`, `4=Easy`).
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum FsrsRating {
    /// Recall failed; card lapses and enters short re-learning interval.
    Again = 1,
    /// Recalled with heavy effort / hints / slow time.
    Hard = 2,
    /// Clean recall with normal effort.
    Good = 3,
    /// Instant recall with zero hints.
    Easy = 4,
}

impl FsrsRating {
    /// Numeric grade `1..=4`.
    #[must_use]
    pub const fn as_grade(self) -> f64 {
        match self {
            Self::Again => 1.0,
            Self::Hard => 2.0,
            Self::Good => 3.0,
            Self::Easy => 4.0,
        }
    }
}

/// Configurable FSRS v4.5-style scheduling hyperparameters.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct FsrsParameters {
    /// Desired probability of recall at the next review (`0.70..=0.99`, default `0.90`).
    pub request_retention: f64,
    /// Maximum scheduled interval in days (default `3650`).
    pub maximum_interval: u32,
    /// Initial stabilities in days for `[Again, Hard, Good, Easy]`.
    pub initial_stabilities: [f64; 4],
}

impl Default for FsrsParameters {
    fn default() -> Self {
        Self {
            request_retention: 0.90,
            maximum_interval: 3650,
            initial_stabilities: [0.4, 1.2, 3.0, 7.5],
        }
    }
}

/// Persistent FSRS memory card state for an opening line, tactical motif, or endgame position.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct FsrsCardState {
    /// Stable card identifier (e.g. `"rep:spanish_b5:ply4"` or `"tactic:pin_03"`).
    pub card_id: String,
    /// Normalized domain/motif tag matching Mistake DNA axes (e.g. `"pin"`, `"opening"`, `"endgame"`).
    pub topic_tag: String,
    /// Current memory stability `S` in days (interval where retrievability is ~90%).
    pub stability: f64,
    /// Item difficulty `D` clamped in `[1.0, 10.0]`.
    pub difficulty: f64,
    /// Cumulative successful/total reviews logged on this card.
    pub reps: u32,
    /// Number of times this card lapsed (`FsrsRating::Again` after `reps > 0`).
    pub lapses: u32,
    /// Elapsed days since previous review at last scheduling step.
    pub elapsed_days: f64,
    /// Scheduled interval in whole days.
    pub scheduled_days: u32,
    /// Next review due day index (monotonically comparable integer day epoch).
    pub due_day: u32,
    /// Day index of most recent review (`0` if unreviewed).
    pub last_review_day: u32,
    /// Most recent rating applied to this card.
    #[serde(default)]
    pub last_rating: Option<FsrsRating>,
}

impl FsrsCardState {
    /// Creates a brand-new unreviewed card scheduled immediately on `due_day`.
    #[must_use]
    pub fn new(card_id: impl Into<String>, topic_tag: impl Into<String>, due_day: u32) -> Self {
        Self {
            card_id: card_id.into(),
            topic_tag: topic_tag.into().trim().to_ascii_lowercase(),
            stability: 0.0,
            difficulty: 5.0,
            reps: 0,
            lapses: 0,
            elapsed_days: 0.0,
            scheduled_days: 0,
            due_day,
            last_review_day: 0,
            last_rating: None,
        }
    }
}

/// Result of scheduling one FSRS review step.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct FsrsReviewOutcome {
    /// Updated FSRS card state ready for persistence.
    pub updated_card: FsrsCardState,
    /// Estimated recall probability immediately prior to this review (`0.0..=1.0`).
    pub retrievability_before: f64,
    /// Next scheduled interval in days.
    pub interval_days: u32,
    /// Next due day (`review_day + interval_days`).
    pub next_due_day: u32,
    /// Concise human-readable scheduling explanation.
    pub summary: String,
}

/// Game phase bucket for Mistake DNA telemetry (`FR-08`).
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum GamePhaseBucket {
    /// Early opening moves / repertoire deviations.
    Opening,
    /// Tactical & strategic middlegame decisions.
    Middlegame,
    /// Reduced-material / pawn-race endgames.
    Endgame,
}

/// Single study/drill/post-game telemetry observation submitted to Mistake DNA profiler.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct StudyTelemetryEvent {
    /// Event or exercise identifier.
    pub event_id: String,
    /// Game phase where the event occurred.
    pub phase: GamePhaseBucket,
    /// Canonical motif or error pattern key (`"pin"`, `"fork"`, `"blunder"`, `"endgame_opposition"`, etc.).
    pub motif: String,
    /// Whether the learner solved / played accurately.
    pub correct: bool,
    /// Genuine engine win-probability drop in `[0.0, 100.0]` (`0.0` when drill-only).
    #[serde(default)]
    pub severity_win_loss_pct: f64,
    /// Learner response time in milliseconds.
    #[serde(default)]
    pub solve_time_ms: u32,
    /// Progressive hints requested on this item.
    #[serde(default)]
    pub hints_used: u32,
    /// Day index when event occurred.
    #[serde(default)]
    pub recorded_day: u32,
}

/// Aggregated weakness and fluency metrics for one motif or game phase axis.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct MistakeDnaAxisStats {
    /// Motif key (`"pin"`, `"hanging_piece"`, ...) or phase (`"opening"`, `"middlegame"`, `"endgame"`).
    pub axis_key: String,
    /// Total observed attempts along this axis.
    pub attempts: usize,
    /// Failed / inaccurate attempts.
    pub errors: usize,
    /// Error percentage (`0.0..=100.0`).
    pub error_rate_pct: f64,
    /// Mean solve latency in milliseconds.
    pub avg_solve_time_ms: u32,
    /// Percentage of attempts that required at least 1 hint.
    pub hint_rate_pct: f64,
    /// Mean win-probability loss percentage across events on this axis.
    pub avg_win_loss_pct: f64,
    /// Composite weakness score (`0.0..=100.0`, higher = greater remediation priority).
    pub weakness_score: f64,
    /// Grounded remediation advice for coaching/queues.
    pub recommended_focus: String,
}

/// Full learner Mistake DNA profile across phases and motifs (`FR-08`).
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct MistakeDnaProfile {
    /// Number of telemetry events aggregated.
    pub total_events: usize,
    /// Overall accuracy percentage across all events (`0.0..=100.0`).
    pub overall_accuracy_pct: f64,
    /// Mean response time across all events (ms).
    pub mean_solve_time_ms: u32,
    /// Percentage of events where hints were used (`0.0..=100.0`).
    pub hint_reliance_pct: f64,
    /// Breakdown by game phase (`opening`, `middlegame`, `endgame`).
    pub by_phase: Vec<MistakeDnaAxisStats>,
    /// Motif weakness axes sorted from highest remediation priority to lowest.
    pub top_weaknesses: Vec<MistakeDnaAxisStats>,
    /// Highest-priority motif key, if any error/slow events exist.
    pub dominant_weakness_motif: Option<String>,
    /// Weakest game phase, if any telemetry exists.
    pub dominant_weakness_phase: Option<GamePhaseBucket>,
    /// Grounded headline summary.
    pub summary: String,
}

/// Prioritized item in the adaptive spaced-repetition review queue.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct AdaptiveQueueItem {
    /// Card identifier matching `FsrsCardState::card_id`.
    pub card_id: String,
    /// Topic/motif tag matching `FsrsCardState::topic_tag`.
    pub topic_tag: String,
    /// Scheduled due day of the card.
    pub due_day: u32,
    /// Days overdue (`> 0` means overdue, `<= 0` means upcoming).
    pub overdue_days: i32,
    /// Estimated recall probability at `current_day` (`0.0..=1.0`).
    pub retrievability: f64,
    /// Mistake DNA weakness contribution in `[0.0, 100.0]`.
    pub dna_boost: f64,
    /// Final composite priority score (higher = study sooner).
    pub priority_score: f64,
    /// Concise human-readable reason for queue placement.
    pub reason: String,
}

fn sanitize_finite(v: f64, fallback: f64) -> f64 {
    if v.is_finite() {
        v
    } else {
        fallback
    }
}

/// Computes FSRS power-law forgetting-curve recall probability `R(elapsed_days, stability)`.
#[must_use]
pub fn fsrs_retrievability(elapsed_days: f64, stability: f64) -> f64 {
    let s = sanitize_finite(stability, 0.0);
    if s <= 0.0 {
        return 0.0;
    }
    let elapsed = sanitize_finite(elapsed_days, 0.0).max(0.0);
    (1.0 + FSRS_FACTOR * elapsed / s)
        .powf(FSRS_DECAY)
        .clamp(0.0, 1.0)
}

fn next_interval_from_stability(stability: f64, params: &FsrsParameters) -> u32 {
    let retention = sanitize_finite(params.request_retention, 0.90).clamp(0.70, 0.99);
    let max_ivl = params.maximum_interval.max(1);
    let raw = (stability / FSRS_FACTOR) * (retention.powf(1.0 / FSRS_DECAY) - 1.0);
    let clamped = sanitize_finite(raw, 1.0)
        .round()
        .clamp(1.0, f64::from(max_ivl));
    clamped as u32
}

/// Schedules the next review for `card` at `review_day` using deterministic FSRS updates.
pub fn schedule_fsrs_review(
    card: &FsrsCardState,
    rating: FsrsRating,
    review_day: u32,
    params: &FsrsParameters,
) -> Result<FsrsReviewOutcome, String> {
    if card.card_id.trim().is_empty() {
        return Err("FSRS card_id cannot be empty".to_owned());
    }

    let elapsed_days = if card.reps == 0 || card.last_review_day == 0 {
        0.0
    } else {
        f64::from(review_day.saturating_sub(card.last_review_day))
    };

    let retrievability_before = if card.reps == 0 {
        0.0
    } else {
        fsrs_retrievability(elapsed_days, card.stability)
    };

    let grade = rating.as_grade();
    let d0_good = 4.6_f64;

    let (new_stability, new_difficulty, new_lapses, interval_days) = if card.reps == 0 {
        let idx = match rating {
            FsrsRating::Again => 0,
            FsrsRating::Hard => 1,
            FsrsRating::Good => 2,
            FsrsRating::Easy => 3,
        };
        let init_s = sanitize_finite(params.initial_stabilities[idx], 1.0)
            .clamp(MIN_STABILITY, MAX_STABILITY);
        let init_d = (7.0 - 1.2 * (grade - 1.0)).clamp(MIN_DIFFICULTY, MAX_DIFFICULTY);
        let init_lapses = u32::from(rating == FsrsRating::Again);
        let ivl = if rating == FsrsRating::Again {
            1
        } else {
            next_interval_from_stability(init_s, params)
        };
        (init_s, init_d, init_lapses, ivl)
    } else {
        let prev_s = sanitize_finite(card.stability, 1.0).clamp(MIN_STABILITY, MAX_STABILITY);
        let prev_d = sanitize_finite(card.difficulty, 5.0).clamp(MIN_DIFFICULTY, MAX_DIFFICULTY);
        let delta_d = -0.75 * (grade - 3.0);
        // Gentle mean reversion toward nominal difficulty prevents runaway lock-in.
        let new_d =
            (prev_d + delta_d + 0.12 * (d0_good - prev_d)).clamp(MIN_DIFFICULTY, MAX_DIFFICULTY);

        if rating == FsrsRating::Again {
            let post_lapse_s =
                (prev_s * 0.35 * (1.0 + 0.1 * (10.0 - new_d)) * 0.65).clamp(0.2, prev_s.max(0.2));
            (post_lapse_s, new_d, card.lapses.saturating_add(1), 1)
        } else {
            let hard_penalty = if rating == FsrsRating::Hard {
                0.80
            } else {
                1.0
            };
            let easy_bonus = if rating == FsrsRating::Easy {
                1.30
            } else {
                1.0
            };
            let recall_gain = (1.15 * (1.0 - retrievability_before)).exp() - 1.0;
            let stability_growth = 1.0
                + 0.42
                    * (11.0 - new_d)
                    * prev_s.powf(-0.15)
                    * (recall_gain.max(0.18))
                    * hard_penalty
                    * easy_bonus;
            let next_s = (prev_s * stability_growth.max(1.05)).clamp(MIN_STABILITY, MAX_STABILITY);
            let ivl = next_interval_from_stability(next_s, params);
            (next_s, new_d, card.lapses, ivl)
        }
    };

    let next_due_day = review_day.saturating_add(interval_days);
    let updated_card = FsrsCardState {
        card_id: card.card_id.trim().to_owned(),
        topic_tag: card.topic_tag.trim().to_ascii_lowercase(),
        stability: (new_stability * 100.0).round() / 100.0,
        difficulty: (new_difficulty * 100.0).round() / 100.0,
        reps: card.reps.saturating_add(1),
        lapses: new_lapses,
        elapsed_days,
        scheduled_days: interval_days,
        due_day: next_due_day,
        last_review_day: review_day,
        last_rating: Some(rating),
    };

    let summary = format!(
        "Scheduled '{}' ({rating:?}) -> next review in {} day(s) on day {} (S={:.2}, D={:.2}).",
        updated_card.card_id,
        interval_days,
        next_due_day,
        updated_card.stability,
        updated_card.difficulty
    );

    Ok(FsrsReviewOutcome {
        updated_card,
        retrievability_before: (retrievability_before * 1000.0).round() / 1000.0,
        interval_days,
        next_due_day,
        summary,
    })
}

/// Converts objective drill performance telemetry into a recommended FSRS recall grade.
#[must_use]
pub fn recommend_fsrs_rating_from_attempt(
    solved: bool,
    elapsed_ms: u32,
    hints_used: u32,
    wrong_attempts: u32,
) -> FsrsRating {
    if !solved || wrong_attempts >= 2 {
        FsrsRating::Again
    } else if hints_used > 0 || wrong_attempts == 1 || elapsed_ms > 20_000 {
        FsrsRating::Hard
    } else if elapsed_ms <= 5_000 {
        FsrsRating::Easy
    } else {
        FsrsRating::Good
    }
}

#[derive(Default)]
struct AxisAcc {
    attempts: usize,
    errors: usize,
    hinted: usize,
    total_time_ms: u64,
    total_win_loss_pct: f64,
}

impl AxisAcc {
    fn record(&mut self, event: &StudyTelemetryEvent) {
        self.attempts += 1;
        if !event.correct {
            self.errors += 1;
        }
        if event.hints_used > 0 {
            self.hinted += 1;
        }
        self.total_time_ms += u64::from(event.solve_time_ms);
        let loss = sanitize_finite(event.severity_win_loss_pct, 0.0).clamp(0.0, 100.0);
        self.total_win_loss_pct += loss;
    }

    fn into_stats(self, axis_key: String) -> MistakeDnaAxisStats {
        let attempts_f = self.attempts.max(1) as f64;
        let error_rate_pct = (self.errors as f64 / attempts_f) * 100.0;
        let hint_rate_pct = (self.hinted as f64 / attempts_f) * 100.0;
        let avg_win_loss_pct = self.total_win_loss_pct / attempts_f;
        let avg_solve_time_ms = (self.total_time_ms / self.attempts.max(1) as u64) as u32;

        // Latency drag caps gently at 30s so thoughtful calculation doesn't mimic a blunder.
        let latency_penalty =
            ((f64::from(avg_solve_time_ms) - 4_000.0).max(0.0) / 26_000.0).clamp(0.0, 1.0) * 100.0;
        let sample_confidence = (attempts_f / (attempts_f + 2.0)).clamp(0.33, 1.0);
        let raw_weakness = (0.50 * error_rate_pct
            + 0.20 * hint_rate_pct
            + 0.20 * (avg_win_loss_pct * 2.5).clamp(0.0, 100.0)
            + 0.10 * latency_penalty)
            * sample_confidence;
        let weakness_score = (raw_weakness.clamp(0.0, 100.0) * 10.0).round() / 10.0;

        let recommended_focus = if error_rate_pct >= 50.0 {
            format!("High error frequency on '{axis_key}' ({error_rate_pct:.0}% errors): prioritize short-interval FSRS drills.")
        } else if hint_rate_pct >= 40.0 {
            format!("Elevated hint reliance on '{axis_key}' ({hint_rate_pct:.0}% hinted): practice calculation without hints.")
        } else if avg_win_loss_pct >= 12.0 {
            format!("Costly evaluation swings on '{axis_key}' ({avg_win_loss_pct:.1}% avg win% loss): review critical blunders.")
        } else if self.errors > 0 {
            format!(
                "Occasional slips on '{axis_key}': keep in scheduled spaced-repetition rotation."
            )
        } else {
            format!(
                "Solid mastery on '{axis_key}' across {0} observation(s).",
                self.attempts
            )
        };

        MistakeDnaAxisStats {
            axis_key,
            attempts: self.attempts,
            errors: self.errors,
            error_rate_pct: (error_rate_pct * 10.0).round() / 10.0,
            avg_solve_time_ms,
            hint_rate_pct: (hint_rate_pct * 10.0).round() / 10.0,
            avg_win_loss_pct: (avg_win_loss_pct * 10.0).round() / 10.0,
            weakness_score,
            recommended_focus,
        }
    }
}

fn phase_label(phase: GamePhaseBucket) -> &'static str {
    match phase {
        GamePhaseBucket::Opening => "opening",
        GamePhaseBucket::Middlegame => "middlegame",
        GamePhaseBucket::Endgame => "endgame",
    }
}

/// Aggregates learner telemetry into a ranked Mistake DNA weakness profile (`FR-08`).
#[must_use]
pub fn analyze_mistake_dna_profile(events: &[StudyTelemetryEvent]) -> MistakeDnaProfile {
    if events.is_empty() {
        return MistakeDnaProfile {
            total_events: 0,
            overall_accuracy_pct: 100.0,
            mean_solve_time_ms: 0,
            hint_reliance_pct: 0.0,
            by_phase: Vec::new(),
            top_weaknesses: Vec::new(),
            dominant_weakness_motif: None,
            dominant_weakness_phase: None,
            summary: "No study telemetry recorded yet. Complete drills or game reviews to build Mistake DNA.".to_owned(),
        };
    }

    let mut phase_map: BTreeMap<GamePhaseBucket, AxisAcc> = BTreeMap::new();
    let mut motif_map: BTreeMap<String, AxisAcc> = BTreeMap::new();

    let mut correct_count = 0_usize;
    let mut hinted_count = 0_usize;
    let mut total_time_ms = 0_u64;

    for ev in events {
        if ev.correct {
            correct_count += 1;
        }
        if ev.hints_used > 0 {
            hinted_count += 1;
        }
        total_time_ms += u64::from(ev.solve_time_ms);

        phase_map.entry(ev.phase).or_default().record(ev);
        let motif_key = {
            let trimmed = ev.motif.trim().to_ascii_lowercase();
            if trimmed.is_empty() {
                "general_tactics".to_owned()
            } else {
                trimmed
            }
        };
        motif_map.entry(motif_key).or_default().record(ev);
    }

    let total_events = events.len();
    let overall_accuracy_pct =
        ((correct_count as f64 / total_events as f64) * 1000.0).round() / 10.0;
    let hint_reliance_pct = ((hinted_count as f64 / total_events as f64) * 1000.0).round() / 10.0;
    let mean_solve_time_ms = (total_time_ms / total_events as u64) as u32;

    let mut phase_weaknesses: Vec<(GamePhaseBucket, MistakeDnaAxisStats)> = phase_map
        .into_iter()
        .map(|(phase, acc)| (phase, acc.into_stats(phase_label(phase).to_owned())))
        .collect();
    phase_weaknesses.sort_by(|a, b| {
        b.1.weakness_score
            .total_cmp(&a.1.weakness_score)
            .then_with(|| b.1.errors.cmp(&a.1.errors))
            .then_with(|| a.0.cmp(&b.0))
    });

    let dominant_weakness_phase = phase_weaknesses
        .first()
        .filter(|(_, s)| s.weakness_score > 0.0)
        .map(|(p, _)| *p);
    let by_phase: Vec<MistakeDnaAxisStats> = phase_weaknesses.into_iter().map(|(_, s)| s).collect();

    let mut top_weaknesses: Vec<MistakeDnaAxisStats> = motif_map
        .into_iter()
        .map(|(k, acc)| acc.into_stats(k))
        .collect();
    top_weaknesses.sort_by(|a, b| {
        b.weakness_score
            .total_cmp(&a.weakness_score)
            .then_with(|| b.errors.cmp(&a.errors))
            .then_with(|| a.axis_key.cmp(&b.axis_key))
    });

    let dominant_weakness_motif = top_weaknesses
        .first()
        .filter(|s| s.weakness_score > 0.0)
        .map(|s| s.axis_key.clone());

    let summary = match &dominant_weakness_motif {
        Some(motif) => format!(
            "Analyzed {total_events} study events ({overall_accuracy_pct:.1}% accuracy). Top weakness motif: '{motif}'."
        ),
        None => format!(
            "Analyzed {total_events} study events with {overall_accuracy_pct:.1}% accuracy and zero errors."
        ),
    };

    MistakeDnaProfile {
        total_events,
        overall_accuracy_pct,
        mean_solve_time_ms,
        hint_reliance_pct,
        by_phase,
        top_weaknesses,
        dominant_weakness_motif,
        dominant_weakness_phase,
        summary,
    }
}

/// Prioritizes FSRS review cards at `current_day` using forgetting-curve urgency + Mistake DNA boost.
#[must_use]
pub fn rank_adaptive_review_queue(
    cards: &[FsrsCardState],
    profile: &MistakeDnaProfile,
    current_day: u32,
    max_items: usize,
) -> Vec<AdaptiveQueueItem> {
    let dna_lookup: BTreeMap<&str, f64> = profile
        .top_weaknesses
        .iter()
        .map(|w| (w.axis_key.as_str(), w.weakness_score))
        .collect();

    let mut items: Vec<AdaptiveQueueItem> = cards
        .iter()
        .filter(|c| !c.card_id.trim().is_empty())
        .map(|card| {
            let overdue_days = if current_day >= card.due_day {
                i32::try_from(current_day - card.due_day).unwrap_or(i32::MAX)
            } else {
                -i32::try_from(card.due_day - current_day).unwrap_or(i32::MAX)
            };

            let retrievability = if card.reps == 0 || card.last_review_day == 0 {
                0.0
            } else {
                let elapsed = f64::from(current_day.saturating_sub(card.last_review_day));
                fsrs_retrievability(elapsed, card.stability)
            };

            let normalized_tag = card.topic_tag.trim().to_ascii_lowercase();
            let dna_boost = dna_lookup.get(normalized_tag.as_str()).copied().unwrap_or(0.0);

            // Due/overdue urgency dominates, while Mistake DNA severity breaks ties and surfaces high-risk themes.
            let urgency_base = if overdue_days >= 0 {
                60.0 + (f64::from(overdue_days) * 6.0).min(40.0)
            } else {
                (30.0 + f64::from(overdue_days) * 4.0).clamp(0.0, 30.0)
            };
            let memory_risk = (1.0 - retrievability) * 35.0;
            let priority_score =
                ((urgency_base + memory_risk + 0.45 * dna_boost) * 10.0).round() / 10.0;

            let reason = if overdue_days > 0 && dna_boost >= 20.0 {
                format!(
                    "Overdue {overdue_days}d & aligns with Mistake DNA '{normalized_tag}' ({dna_boost:.1})."
                )
            } else if overdue_days >= 0 && card.reps == 0 {
                format!("New card ready on '{normalized_tag}'.")
            } else if overdue_days >= 0 {
                format!("Due now (R={:.0}%).", retrievability * 100.0)
            } else if dna_boost >= 20.0 {
                format!(
                    "Upcoming in {}d; elevated priority from '{normalized_tag}' Mistake DNA.",
                    -overdue_days
                )
            } else {
                format!("Scheduled in {}d (R={:.0}%).", -overdue_days, retrievability * 100.0)
            };

            AdaptiveQueueItem {
                card_id: card.card_id.clone(),
                topic_tag: normalized_tag,
                due_day: card.due_day,
                overdue_days,
                retrievability: (retrievability * 1000.0).round() / 1000.0,
                dna_boost,
                priority_score,
                reason,
            }
        })
        .collect();

    items.sort_by(|a, b| {
        b.priority_score
            .total_cmp(&a.priority_score)
            .then_with(|| a.due_day.cmp(&b.due_day))
            .then_with(|| a.card_id.cmp(&b.card_id))
    });

    if max_items > 0 && items.len() > max_items {
        items.truncate(max_items);
    }
    items
}
