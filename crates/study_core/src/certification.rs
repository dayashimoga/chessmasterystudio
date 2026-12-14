//! Authoritative 6-Tier Mastery Certification Engine (`Subphase 15.1.1`).
//!
//! Draws FIDE-verified assessment items strictly from `builtin_curriculum_modules()`
//! (`chess_core`-compiled FENs and legal solution lines), enforces deterministic pass
//! thresholds and hint caps, and issues sanitized vector SVG + Markdown certificates
//! with FNV-1a integrity digests (`#![forbid(unsafe_code)]`).

#![forbid(unsafe_code)]

use std::collections::{BTreeMap, BTreeSet};

use serde::{Deserialize, Serialize};

use crate::curriculum::{builtin_curriculum_modules, CompiledCurriculumModule, ItemKind};
use crate::exercise::ItemAttemptSummary;

/// Six cumulative Mastery Certification tiers (`Beginner` -> `Grandmaster`).
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum MasteryTier {
    /// Tier 1–2 Foundations, checkmates, and legal check defense.
    Beginner,
    /// Tier 3–4 Opening traps, pins, forks, skewers, and discovered tactics.
    Intermediate,
    /// Tier 5 Checks-Captures-Threats scan and forcing calculation trees.
    Advanced,
    /// Tier 6 Pawn structures, outposts, piece coordination, and opposition.
    Expert,
    /// Tier 7–8 Clearance combinations, pawn breaks, imbalances, and prophylaxis.
    Master,
    /// Tier 9 Lucena/Philidor rook endgames, fortresses, and zugzwang.
    Grandmaster,
}

impl MasteryTier {
    /// Ordered progression across all six certification tiers.
    pub const ALL: [MasteryTier; 6] = [
        MasteryTier::Beginner,
        MasteryTier::Intermediate,
        MasteryTier::Advanced,
        MasteryTier::Expert,
        MasteryTier::Master,
        MasteryTier::Grandmaster,
    ];

    /// Canonical lowercase wire identifier (`"beginner"`, ..., `"grandmaster"`).
    #[must_use]
    pub const fn wire_name(self) -> &'static str {
        match self {
            Self::Beginner => "beginner",
            Self::Intermediate => "intermediate",
            Self::Advanced => "advanced",
            Self::Expert => "expert",
            Self::Master => "master",
            Self::Grandmaster => "grandmaster",
        }
    }

    /// Official certification display title.
    #[must_use]
    pub const fn display_title(self) -> &'static str {
        match self {
            Self::Beginner => "Beginner",
            Self::Intermediate => "Intermediate",
            Self::Advanced => "Advanced",
            Self::Expert => "Expert",
            Self::Master => "Master",
            Self::Grandmaster => "Grandmaster",
        }
    }

    /// Descriptive tier tagline summarizing assessed competencies.
    #[must_use]
    pub const fn subtitle(self) -> &'static str {
        match self {
            Self::Beginner => "Foundations, legal defenses, and core checkmates",
            Self::Intermediate => "Opening traps, pins, forks, skewers, and discovered tactics",
            Self::Advanced => "Checks-Captures-Threats calculation scan and candidate trees",
            Self::Expert => "Pawn structures, outposts, coordination, and king opposition",
            Self::Master => "Clearance combinations, pawn breaks, imbalances, and prophylaxis",
            Self::Grandmaster => "Lucena/Philidor rook endgames, fortresses, and zugzwang",
        }
    }

    /// Inclusive curriculum tier range covered by this certification (`1..=9`).
    #[must_use]
    pub const fn tier_bounds(self) -> (u8, u8) {
        match self {
            Self::Beginner => (1, 2),
            Self::Intermediate => (3, 4),
            Self::Advanced => (5, 5),
            Self::Expert => (6, 6),
            Self::Master => (7, 8),
            Self::Grandmaster => (9, 9),
        }
    }

    /// Minimum aggregate exam accuracy percentage required to earn certification.
    #[must_use]
    pub const fn pass_threshold_pct(self) -> u8 {
        match self {
            Self::Beginner => 75,
            Self::Intermediate => 80,
            Self::Advanced => 80,
            Self::Expert => 85,
            Self::Master => 85,
            Self::Grandmaster => 90,
        }
    }

    /// Maximum progressive hints permitted across the full tier assessment.
    #[must_use]
    pub const fn max_hints_allowed(self) -> u8 {
        match self {
            Self::Beginner => 3,
            Self::Intermediate => 2,
            Self::Advanced => 2,
            Self::Expert => 1,
            Self::Master => 1,
            Self::Grandmaster => 0,
        }
    }
}

/// Authoritative curriculum exercise item belonging to a [`MasteryTier`] assessment.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct CertificationExamItemRef {
    /// Source curriculum module ID (passed directly to `start_exercise`).
    pub module_id: String,
    /// Source module title.
    pub module_title: String,
    /// Curriculum tier (`1..=9`).
    pub curriculum_tier: u8,
    /// Curriculum item ID within `module_id`.
    pub item_id: String,
    /// Exercise goal identifier (`"checkmate"`, `"win_material"`, etc.).
    pub goal: Option<String>,
    /// Starting FEN compiled & verified by `chess_core`.
    pub initial_fen: String,
}

/// Complete status, curriculum progress, and exam specification for one certification tier.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct CertificationTierSummary {
    /// Tier enum identifier.
    pub tier: MasteryTier,
    /// Human-readable tier name.
    pub title: String,
    /// Competency summary.
    pub subtitle: String,
    /// Curriculum tier range badge (e.g., `"Tiers 1–2"`).
    pub curriculum_tier_range: String,
    /// Minimum aggregate accuracy required (`75..=90`).
    pub pass_threshold_pct: u8,
    /// Maximum hints permitted across the exam (`0..=3`).
    pub max_hints_allowed: u8,
    /// Built-in curriculum module IDs mapped to this tier.
    pub required_module_ids: Vec<String>,
    /// Number of modules completed in this tier.
    pub completed_modules_count: usize,
    /// Total modules in this tier.
    pub total_modules_count: usize,
    /// Percentage of curriculum modules completed (`0..=100`).
    pub curriculum_progress_pct: u8,
    /// True when a verified passing certificate exists for this tier.
    pub certified: bool,
    /// Highest verified score recorded (`None` if no valid certificate yet).
    pub best_score_pct: Option<u8>,
    /// Representative `chess_core`-verified exercises forming the tier assessment.
    pub exam_items: Vec<CertificationExamItemRef>,
    /// Most recent earned certificate for this tier, if any.
    pub certificate: Option<MasteryCertificate>,
}

/// Aggregate 6-tier progress report returned by [`get_certification_overview`].
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct CertificationOverviewReport {
    /// Number of tiers certified (`0..=6`).
    pub certified_count: usize,
    /// Total certification tiers (`6`).
    pub total_tiers: usize,
    /// Overall completed curriculum modules count.
    pub completed_modules_count: usize,
    /// Total built-in curriculum modules.
    pub total_modules_count: usize,
    /// Ordered tier summaries from `Beginner` through `Grandmaster`.
    pub tiers: Vec<CertificationTierSummary>,
}

/// Single submitted exam item attempt referencing `(module_id, item_id)` + [`ItemAttemptSummary`].
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct CertificationItemAttempt {
    /// Module ID where the exercise ran.
    pub module_id: String,
    /// Attempt metrics produced by `ExerciseSession`.
    pub attempt: ItemAttemptSummary,
}

/// Request payload for [`evaluate_certification_exam`].
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct CertificationExamRequest {
    /// Target certification tier.
    pub tier: MasteryTier,
    /// Optional learner display name inscribed on the certificate.
    #[serde(default)]
    pub learner_name: Option<String>,
    /// Completed curriculum module IDs tracked for progress attribution.
    #[serde(default)]
    pub completed_module_ids: Vec<String>,
    /// Epoch milliseconds timestamp for issued certificate stamping.
    pub issued_at_epoch_ms: u64,
    /// Attempts matching the tier's `exam_items`.
    pub attempts: Vec<CertificationItemAttempt>,
}

/// Authoritative signed mastery certificate issued when a tier exam passes.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct MasteryCertificate {
    /// Unique formatted certificate ID (e.g., `"CMS-CERT-BEGINNER-4F9A21C0"`).
    pub certificate_id: String,
    /// Certified mastery tier.
    pub tier: MasteryTier,
    /// Inscribed certificate heading.
    pub tier_title: String,
    /// Sanitized learner display name.
    pub learner_name: String,
    /// Verified aggregate exam accuracy (`0..=100`).
    pub score_pct: u8,
    /// Threshold required to pass (`75..=90`).
    pub pass_threshold_pct: u8,
    /// Number of exam items passed cleanly.
    pub items_passed: usize,
    /// Total exam items assessed.
    pub items_total: usize,
    /// Curriculum tier completion percentage (`0..=100`) at time of issue.
    pub curriculum_completion_pct: u8,
    /// Issuance timestamp in UTC epoch milliseconds.
    pub issued_at_epoch_ms: u64,
    /// Deterministic 16-hex FNV-1a64 integrity digest.
    pub verification_digest: String,
    /// Self-contained crisp printable vector SVG certificate.
    pub certificate_svg: String,
    /// Clean human-readable Markdown certificate summary.
    pub certificate_markdown: String,
}

/// Authoritative outcome of grading a tier certification exam in Rust.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct CertificationExamOutcome {
    /// Assessed tier.
    pub tier: MasteryTier,
    /// True only when every exam item is completed, accuracy >= threshold, and hints <= max_hints_allowed.
    pub passed: bool,
    /// Computed aggregate exam score (`0..=100`).
    pub score_pct: u8,
    /// Required passing threshold (`75..=90`).
    pub pass_threshold_pct: u8,
    /// Number of items completed above 0% accuracy.
    pub items_passed: usize,
    /// Total items required for the tier exam.
    pub items_total: usize,
    /// Total progressive hints revealed during the exam.
    pub total_hints_used: u8,
    /// Maximum hints allowed by tier policy.
    pub max_hints_allowed: u8,
    /// Human-readable grading summary.
    pub summary: String,
    /// Issued certificate when `passed == true`; always `None` when failed.
    pub certificate: Option<MasteryCertificate>,
}

fn select_exam_items_for_tier(
    tier: MasteryTier,
    modules: &[CompiledCurriculumModule],
) -> Vec<CertificationExamItemRef> {
    let (min_t, max_t) = tier.tier_bounds();
    let tier_modules: Vec<&CompiledCurriculumModule> = modules
        .iter()
        .filter(|m| m.tier >= min_t && m.tier <= max_t)
        .collect();

    let mut per_module: Vec<Vec<CertificationExamItemRef>> = tier_modules
        .iter()
        .map(|m| {
            m.items
                .iter()
                .filter(|item| item.kind != ItemKind::GuidedDemo)
                .map(|item| CertificationExamItemRef {
                    module_id: m.module_id.clone(),
                    module_title: m.title.clone(),
                    curriculum_tier: m.tier,
                    item_id: item.id.clone(),
                    goal: item.goal.clone(),
                    initial_fen: item.initial_snapshot.fen.clone(),
                })
                .collect::<Vec<_>>()
        })
        .filter(|v| !v.is_empty())
        .collect();

    let mut selected = Vec::new();
    let max_items = 4;
    let mut round = 0usize;
    while selected.len() < max_items {
        let mut added_in_round = false;
        for bucket in &mut per_module {
            if selected.len() >= max_items {
                break;
            }
            if round < bucket.len() {
                selected.push(bucket[round].clone());
                added_in_round = true;
            }
        }
        if !added_in_round {
            break;
        }
        round += 1;
    }
    selected
}

fn tier_range_label(tier: MasteryTier) -> String {
    let (min_t, max_t) = tier.tier_bounds();
    if min_t == max_t {
        format!("Tier {min_t}")
    } else {
        format!("Tiers {min_t}–{max_t}")
    }
}

/// Computes overall 6-tier progress, completed module counts, and representative exam pools
/// backed authoritatively by [`builtin_curriculum_modules`].
pub fn get_certification_overview(
    completed_module_ids: &[String],
    earned_certificates: &[MasteryCertificate],
) -> Result<CertificationOverviewReport, String> {
    let modules = builtin_curriculum_modules()
        .map_err(|e| format!("failed to compile built-in curriculum: {e:?}"))?;
    let completed_set: BTreeSet<&str> = completed_module_ids.iter().map(String::as_str).collect();
    let mut certs_by_tier: BTreeMap<MasteryTier, &MasteryCertificate> = BTreeMap::new();
    for cert in earned_certificates {
        match certs_by_tier.get(&cert.tier) {
            Some(existing) if existing.score_pct > cert.score_pct => {}
            _ => {
                certs_by_tier.insert(cert.tier, cert);
            }
        }
    }

    let mut tiers = Vec::with_capacity(MasteryTier::ALL.len());
    let mut certified_count = 0usize;

    for tier in MasteryTier::ALL {
        let (min_t, max_t) = tier.tier_bounds();
        let required_module_ids: Vec<String> = modules
            .iter()
            .filter(|m| m.tier >= min_t && m.tier <= max_t)
            .map(|m| m.module_id.clone())
            .collect();
        let total_modules_count = required_module_ids.len();
        let completed_modules_count = required_module_ids
            .iter()
            .filter(|id| completed_set.contains(id.as_str()))
            .count();
        let curriculum_progress_pct = (completed_modules_count * 100)
            .checked_div(total_modules_count)
            .map_or(100, |v| u8::try_from(v).unwrap_or(100));
        let exam_items = select_exam_items_for_tier(tier, &modules);
        let cert = certs_by_tier.get(&tier).copied().cloned();
        let certified = cert.is_some();
        if certified {
            certified_count += 1;
        }
        let best_score_pct = cert.as_ref().map(|c| c.score_pct);

        tiers.push(CertificationTierSummary {
            tier,
            title: tier.display_title().to_owned(),
            subtitle: tier.subtitle().to_owned(),
            curriculum_tier_range: tier_range_label(tier),
            pass_threshold_pct: tier.pass_threshold_pct(),
            max_hints_allowed: tier.max_hints_allowed(),
            required_module_ids,
            completed_modules_count,
            total_modules_count,
            curriculum_progress_pct,
            certified,
            best_score_pct,
            exam_items,
            certificate: cert,
        });
    }

    let completed_total = modules
        .iter()
        .filter(|m| completed_set.contains(m.module_id.as_str()))
        .count();

    Ok(CertificationOverviewReport {
        certified_count,
        total_tiers: MasteryTier::ALL.len(),
        completed_modules_count: completed_total,
        total_modules_count: modules.len(),
        tiers,
    })
}

/// Grades a tier mastery certification attempt strictly against `builtin_curriculum_modules()`
/// and issues a signed, printable vector SVG + Markdown certificate when all criteria pass.
pub fn evaluate_certification_exam(
    request: &CertificationExamRequest,
) -> Result<CertificationExamOutcome, String> {
    let modules = builtin_curriculum_modules()
        .map_err(|e| format!("failed to compile built-in curriculum: {e:?}"))?;
    let exam_items = select_exam_items_for_tier(request.tier, &modules);
    if exam_items.is_empty() {
        return Err(format!(
            "no exam items found for certification tier '{}'",
            request.tier.wire_name()
        ));
    }

    let mut attempts_by_key: BTreeMap<(&str, &str), &ItemAttemptSummary> = BTreeMap::new();
    for entry in &request.attempts {
        if entry.attempt.accuracy_pct > 100 {
            return Err(format!(
                "invalid accuracy_pct {} for item {}:{}",
                entry.attempt.accuracy_pct, entry.module_id, entry.attempt.item_id
            ));
        }
        let key = (entry.module_id.as_str(), entry.attempt.item_id.as_str());
        let known = exam_items
            .iter()
            .any(|item| item.module_id == key.0 && item.item_id == key.1);
        if !known {
            return Err(format!(
                "item {}:{} does not belong to tier '{}' assessment",
                entry.module_id,
                entry.attempt.item_id,
                request.tier.wire_name()
            ));
        }
        attempts_by_key.insert(key, &entry.attempt);
    }

    let items_total = exam_items.len();
    let mut items_passed = 0usize;
    let mut score_sum = 0usize;
    let mut total_hints_used: u8 = 0;

    for item in &exam_items {
        if let Some(att) = attempts_by_key.get(&(item.module_id.as_str(), item.item_id.as_str())) {
            total_hints_used = total_hints_used.saturating_add(att.hints_used);
            if att.completed {
                score_sum += usize::from(att.accuracy_pct);
                if att.accuracy_pct > 0 {
                    items_passed += 1;
                }
            }
        }
    }

    let score_pct = u8::try_from(score_sum / items_total).unwrap_or(100);
    let pass_threshold_pct = request.tier.pass_threshold_pct();
    let max_hints_allowed = request.tier.max_hints_allowed();
    let all_solved = items_passed == items_total;
    let meets_score = score_pct >= pass_threshold_pct;
    let within_hints = total_hints_used <= max_hints_allowed;
    let passed = all_solved && meets_score && within_hints;

    let (min_t, max_t) = request.tier.tier_bounds();
    let completed_set: BTreeSet<&str> = request
        .completed_module_ids
        .iter()
        .map(String::as_str)
        .collect();
    let tier_mod_ids: Vec<&str> = modules
        .iter()
        .filter(|m| m.tier >= min_t && m.tier <= max_t)
        .map(|m| m.module_id.as_str())
        .collect();
    let completed_in_tier = tier_mod_ids
        .iter()
        .filter(|id| completed_set.contains(*id))
        .count();
    let curriculum_completion_pct = (completed_in_tier * 100)
        .checked_div(tier_mod_ids.len())
        .map_or(100, |v| u8::try_from(v).unwrap_or(100));

    let learner_name = sanitize_learner_name(request.learner_name.as_deref());

    let certificate = if passed {
        Some(build_mastery_certificate(
            request.tier,
            &learner_name,
            score_pct,
            pass_threshold_pct,
            items_passed,
            items_total,
            curriculum_completion_pct,
            request.issued_at_epoch_ms,
        ))
    } else {
        None
    };

    let summary = if passed {
        format!(
            "{} Certification PASSED ({score_pct}% >= {pass_threshold_pct}% required; {items_passed}/{items_total} challenges solved; {total_hints_used}/{max_hints_allowed} hints).",
            request.tier.display_title()
        )
    } else if !all_solved {
        format!(
            "{} Certification incomplete ({items_passed}/{items_total} challenges solved; all challenges must be solved cleanly).",
            request.tier.display_title()
        )
    } else if !within_hints {
        format!(
            "{} Certification NOT PASSED — revealed {total_hints_used} hint(s) (maximum allowed: {max_hints_allowed}).",
            request.tier.display_title()
        )
    } else {
        format!(
            "{} Certification NOT PASSED — achieved {score_pct}% (requires >= {pass_threshold_pct}% accuracy).",
            request.tier.display_title()
        )
    };

    Ok(CertificationExamOutcome {
        tier: request.tier,
        passed,
        score_pct,
        pass_threshold_pct,
        items_passed,
        items_total,
        total_hints_used,
        max_hints_allowed,
        summary,
        certificate,
    })
}

fn sanitize_learner_name(raw: Option<&str>) -> String {
    let cleaned: String = raw
        .unwrap_or("")
        .trim()
        .chars()
        .filter(|c| !c.is_control())
        .take(64)
        .collect();
    if cleaned.is_empty() {
        "Chess Mastery Scholar".to_owned()
    } else {
        cleaned
    }
}

fn escape_xml(input: &str) -> String {
    let mut out = String::with_capacity(input.len());
    for ch in input.chars() {
        match ch {
            '&' => out.push_str("&amp;"),
            '<' => out.push_str("&lt;"),
            '>' => out.push_str("&gt;"),
            '"' => out.push_str("&quot;"),
            '\'' => out.push_str("&#39;"),
            other => out.push(other),
        }
    }
    out
}

fn fnv1a_64_digest(bytes: &[u8]) -> u64 {
    let mut hash: u64 = 0xcbf2_9ce4_8422_2325;
    for &b in bytes {
        hash ^= u64::from(b);
        hash = hash.wrapping_mul(0x0100_0000_01b3);
    }
    hash
}

#[allow(clippy::too_many_arguments)]
fn build_mastery_certificate(
    tier: MasteryTier,
    learner_name: &str,
    score_pct: u8,
    pass_threshold_pct: u8,
    items_passed: usize,
    items_total: usize,
    curriculum_completion_pct: u8,
    issued_at_epoch_ms: u64,
) -> MasteryCertificate {
    let digest_input = format!(
        "CMS-V1|{}|{}|{}|{}|{}|{}|{}",
        tier.wire_name(),
        learner_name,
        score_pct,
        items_passed,
        items_total,
        curriculum_completion_pct,
        issued_at_epoch_ms
    );
    let hash = fnv1a_64_digest(digest_input.as_bytes());
    let verification_digest = format!("{hash:016x}");
    let certificate_id = format!(
        "CMS-CERT-{}-{}",
        tier.wire_name().to_ascii_uppercase(),
        verification_digest[..8].to_ascii_uppercase()
    );
    let tier_title = format!("Certified {} Mastery", tier.display_title());

    let esc_id = escape_xml(&certificate_id);
    let esc_name = escape_xml(learner_name);
    let esc_title = escape_xml(&tier_title);
    let esc_subtitle = escape_xml(tier.subtitle());
    let esc_range = escape_xml(&tier_range_label(tier));
    let esc_digest = escape_xml(&verification_digest);

    let certificate_svg = format!(
        r##"<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 960 640" width="960" height="640">
  <defs>
    <linearGradient id="bg" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#FAF6EC"/>
      <stop offset="100%" stop-color="#F1E7D2"/>
    </linearGradient>
    <linearGradient id="seal" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#D4A64A"/>
      <stop offset="100%" stop-color="#9A6D1F"/>
    </linearGradient>
  </defs>
  <rect width="960" height="640" fill="url(#bg)"/>
  <rect x="24" y="24" width="912" height="592" rx="16" fill="none" stroke="#1E293B" stroke-width="4"/>
  <rect x="38" y="38" width="884" height="564" rx="12" fill="none" stroke="#B68B3A" stroke-width="2"/>
  <text x="480" y="102" text-anchor="middle" font-family="Georgia, serif" font-size="18" letter-spacing="4" fill="#78561B" font-weight="bold">CHESS MASTERY STUDIO</text>
  <text x="480" y="152" text-anchor="middle" font-family="Georgia, serif" font-size="38" fill="#0F172A" font-weight="bold">CERTIFICATE OF MASTERY</text>
  <line x1="220" y1="176" x2="740" y2="176" stroke="#B68B3A" stroke-width="2"/>
  <text x="480" y="220" text-anchor="middle" font-family="system-ui, sans-serif" font-size="16" fill="#475569">THIS CERTIFIES THAT</text>
  <text x="480" y="276" text-anchor="middle" font-family="Georgia, serif" font-size="36" fill="#1E293B" font-weight="bold">{esc_name}</text>
  <line x1="260" y1="296" x2="700" y2="296" stroke="#CBD5E1" stroke-width="1.5"/>
  <text x="480" y="340" text-anchor="middle" font-family="system-ui, sans-serif" font-size="16" fill="#475569">HAS SUCCESSFULLY PASSED THE RUST-VERIFIED ASSESSMENT FOR</text>
  <text x="480" y="388" text-anchor="middle" font-family="Georgia, serif" font-size="30" fill="#7C2D12" font-weight="bold">{esc_title}</text>
  <text x="480" y="420" text-anchor="middle" font-family="system-ui, sans-serif" font-size="15" fill="#334155">{esc_range} · {esc_subtitle}</text>
  <circle cx="152" cy="508" r="52" fill="url(#seal)"/>
  <circle cx="152" cy="508" r="43" fill="none" stroke="#FAF6EC" stroke-width="2" stroke-dasharray="4 3"/>
  <text x="152" y="502" text-anchor="middle" font-family="Georgia, serif" font-size="13" fill="#FFFFFF" font-weight="bold">VERIFIED</text>
  <text x="152" y="522" text-anchor="middle" font-family="system-ui, sans-serif" font-size="16" fill="#FFFFFF" font-weight="bold">{score_pct}%</text>
  <text x="480" y="492" text-anchor="middle" font-family="system-ui, sans-serif" font-size="14" fill="#1E293B" font-weight="600">Score: {score_pct}% (Pass &gt;= {pass_threshold_pct}%) · Solved: {items_passed}/{items_total} · Curriculum Coverage: {curriculum_completion_pct}%</text>
  <text x="480" y="524" text-anchor="middle" font-family="monospace" font-size="13" fill="#475569">ID: {esc_id} · Digest: {esc_digest}</text>
  <text x="480" y="556" text-anchor="middle" font-family="system-ui, sans-serif" font-size="12" fill="#64748B">Authoritative Verification: Rust chess_core (FIDE Legality) &amp; study_core</text>
</svg>"##
    );

    let certificate_markdown = format!(
        "# Certificate of Mastery — {tier_title}\n\n\
        - **Recipient:** {learner_name}\n\
        - **Certification Tier:** {} ({})\n\
        - **Exam Score:** {score_pct}% (Pass threshold: >= {pass_threshold_pct}%)\n\
        - **Solved Challenges:** {items_passed}/{items_total}\n\
        - **Curriculum Tier Completion:** {curriculum_completion_pct}%\n\
        - **Certificate ID:** `{certificate_id}`\n\
        - **Integrity Digest (FNV-1a64):** `{verification_digest}`\n\
        - **Issued At (Epoch ms):** `{issued_at_epoch_ms}`\n",
        tier.display_title(),
        tier_range_label(tier),
    );

    MasteryCertificate {
        certificate_id,
        tier,
        tier_title,
        learner_name: learner_name.to_owned(),
        score_pct,
        pass_threshold_pct,
        items_passed,
        items_total,
        curriculum_completion_pct,
        issued_at_epoch_ms,
        verification_digest,
        certificate_svg,
        certificate_markdown,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn all_six_tiers_compile_real_exam_items_and_thresholds() {
        let Ok(overview) = get_certification_overview(&[], &[]) else {
            panic!("certification overview failed");
        };
        assert_eq!(overview.total_tiers, 6);
        assert_eq!(overview.certified_count, 0);
        for summary in &overview.tiers {
            assert!(
                !summary.exam_items.is_empty(),
                "tier {:?} missing compiled exam items",
                summary.tier
            );
            assert!(summary.pass_threshold_pct >= 75);
        }
    }

    #[test]
    fn evaluates_pass_fail_hints_and_sanitizes_svg_certificate() {
        let Ok(overview) = get_certification_overview(&[], &[]) else {
            panic!("overview failed");
        };
        let beginner = &overview.tiers[0];
        let full_attempts: Vec<CertificationItemAttempt> = beginner
            .exam_items
            .iter()
            .map(|item| CertificationItemAttempt {
                module_id: item.module_id.clone(),
                attempt: ItemAttemptSummary {
                    item_id: item.item_id.clone(),
                    completed: true,
                    accuracy_pct: 100,
                    hints_used: 0,
                },
            })
            .collect();

        let Ok(passed) = evaluate_certification_exam(&CertificationExamRequest {
            tier: MasteryTier::Beginner,
            learner_name: Some("Alex <GM> & Co".to_owned()),
            completed_module_ids: beginner.required_module_ids.clone(),
            issued_at_epoch_ms: 1_765_600_000_000,
            attempts: full_attempts.clone(),
        }) else {
            panic!("passing exam failed");
        };
        assert!(passed.passed);
        assert_eq!(passed.score_pct, 100);
        let Some(cert) = passed.certificate else {
            panic!("expected certificate");
        };
        assert!(cert.certificate_id.starts_with("CMS-CERT-BEGINNER-"));
        assert!(cert.certificate_svg.contains("Alex &lt;GM&gt; &amp; Co"));
        assert!(!cert.certificate_svg.contains("Alex <GM>"));

        // Exceeding tier hint limit fails honestly even at 100% accuracy.
        let mut too_many_hints = full_attempts;
        too_many_hints[0].attempt.hints_used = 4;
        let Ok(hint_fail) = evaluate_certification_exam(&CertificationExamRequest {
            tier: MasteryTier::Beginner,
            learner_name: None,
            completed_module_ids: Vec::new(),
            issued_at_epoch_ms: 1_765_600_000_000,
            attempts: too_many_hints,
        }) else {
            panic!("hint fail check errored");
        };
        assert!(!hint_fail.passed);
        assert!(hint_fail.certificate.is_none());

        // Submitting an item from wrong tier is rejected cleanly.
        let gm_tier = &overview.tiers[5];
        let mismatch = evaluate_certification_exam(&CertificationExamRequest {
            tier: MasteryTier::Beginner,
            learner_name: None,
            completed_module_ids: Vec::new(),
            issued_at_epoch_ms: 1_765_600_000_000,
            attempts: vec![CertificationItemAttempt {
                module_id: gm_tier.exam_items[0].module_id.clone(),
                attempt: ItemAttemptSummary {
                    item_id: gm_tier.exam_items[0].item_id.clone(),
                    completed: true,
                    accuracy_pct: 100,
                    hints_used: 0,
                },
            }],
        });
        assert!(mismatch.is_err());
    }
}
