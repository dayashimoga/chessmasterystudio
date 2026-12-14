import 'package:flutter/foundation.dart' show immutable;

import '../board/board_arrows.dart';
import '../bridge/bridge_models.dart';

/// Guided lesson or interactive exercise board snapshot, animated transition,
/// legal move targets, arrows, and highlights.
@immutable
class LessonBoardPresentation {
  const LessonBoardPresentation({
    required this.snapshot,
    this.transition,
    this.arrows = const <BoardArrowSpec>[],
    this.highlights = const <String>{},
    this.legalMoves = const <LegalMoveDto>[],
    this.onExerciseMove,
  });

  final BoardSnapshotDto snapshot;
  final CommittedTransitionDto? transition;
  final List<BoardArrowSpec> arrows;
  final Set<String> highlights;
  final List<LegalMoveDto> legalMoves;
  final Future<void> Function(
    String from,
    String to, {
    PieceKindDto? promotion,
  })? onExerciseMove;
}

/// Guided arrow annotation produced by Rust `study_core`.
class GuidedArrowDto {
  const GuidedArrowDto({
    required this.from,
    required this.to,
    required this.style,
  });

  factory GuidedArrowDto.fromJson(Map<String, dynamic> json) {
    return GuidedArrowDto(
      from: json['from'] as String,
      to: json['to'] as String,
      style: json['style'] as String,
    );
  }

  final String from;
  final String to;
  final String style;
}

/// Single step in a `guided_demo` walkthrough compiled against `chess_core`.
class CompiledDemoStepDto {
  const CompiledDemoStepDto({
    required this.stepIndex,
    required this.explanation,
    required this.annotationSource,
    required this.highlights,
    required this.arrows,
    required this.autoPlayUci,
    required this.autoPlaySan,
    required this.snapshotBefore,
    required this.transition,
  });

  factory CompiledDemoStepDto.fromJson(Map<String, dynamic> json) {
    return CompiledDemoStepDto(
      stepIndex: json['step_index'] as int,
      explanation: json['explanation'] as String,
      annotationSource: json['annotation_source'] as String,
      highlights: (json['highlights'] as List<dynamic>).cast<String>(),
      arrows: (json['arrows'] as List<dynamic>)
          .map((dynamic e) => GuidedArrowDto.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      autoPlayUci: json['auto_play_uci'] as String?,
      autoPlaySan: json['auto_play_san'] as String?,
      snapshotBefore: BoardSnapshotDto.fromJson(
        json['snapshot_before'] as Map<String, dynamic>,
      ),
      transition: json['transition'] == null
          ? null
          : CommittedTransitionDto.fromJson(
              json['transition'] as Map<String, dynamic>,
            ),
    );
  }

  final int stepIndex;
  final String explanation;
  final String annotationSource;
  final List<String> highlights;
  final List<GuidedArrowDto> arrows;
  final String? autoPlayUci;
  final String? autoPlaySan;
  final BoardSnapshotDto snapshotBefore;
  final CommittedTransitionDto? transition;
}

/// Progressive hint descriptor.
class HintSpecDto {
  const HintSpecDto({
    required this.level,
    required this.highlights,
    required this.text,
  });

  factory HintSpecDto.fromJson(Map<String, dynamic> json) {
    return HintSpecDto(
      level: json['level'] as int,
      highlights: (json['highlights'] as List<dynamic>).cast<String>(),
      text: json['text'] as String,
    );
  }

  final int level;
  final List<String> highlights;
  final String text;
}

/// Validated & compiled curriculum item.
class CompiledCurriculumItemDto {
  const CompiledCurriculumItemDto({
    required this.id,
    required this.kind,
    required this.initialSnapshot,
    required this.steps,
    required this.goal,
    required this.solutionLinesSan,
    required this.acceptableAlternativesSan,
    required this.hints,
    required this.mistakeDiagnoses,
  });

  factory CompiledCurriculumItemDto.fromJson(Map<String, dynamic> json) {
    return CompiledCurriculumItemDto(
      id: json['id'] as String,
      kind: json['kind'] as String,
      initialSnapshot: BoardSnapshotDto.fromJson(
        json['initial_snapshot'] as Map<String, dynamic>,
      ),
      steps: (json['steps'] as List<dynamic>)
          .map(
            (dynamic e) =>
                CompiledDemoStepDto.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
      goal: json['goal'] as String?,
      solutionLinesSan: (json['solution_lines_san'] as List<dynamic>)
          .map((dynamic line) => (line as List<dynamic>).cast<String>())
          .toList(growable: false),
      acceptableAlternativesSan:
          (json['acceptable_alternatives_san'] as List<dynamic>)
              .map((dynamic line) => (line as List<dynamic>).cast<String>())
              .toList(growable: false),
      hints: (json['hints'] as List<dynamic>)
          .map((dynamic e) => HintSpecDto.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      mistakeDiagnoses:
          (json['mistake_diagnoses'] as Map<String, dynamic>).map(
        (String k, dynamic v) => MapEntry<String, String>(k, v as String),
      ),
    );
  }

  final String id;
  final String kind;
  final BoardSnapshotDto initialSnapshot;
  final List<CompiledDemoStepDto> steps;
  final String? goal;
  final List<List<String>> solutionLinesSan;
  final List<List<String>> acceptableAlternativesSan;
  final List<HintSpecDto> hints;
  final Map<String, String> mistakeDiagnoses;
}

/// Compiled versioned curriculum module returned by Rust `study_core`.
class CompiledCurriculumModuleDto {
  const CompiledCurriculumModuleDto({
    required this.schemaVersion,
    required this.contentVersion,
    required this.moduleId,
    required this.tier,
    required this.title,
    required this.prerequisites,
    required this.concepts,
    required this.estimatedMinutes,
    required this.items,
    this.checkpoint,
  });

  factory CompiledCurriculumModuleDto.fromJson(Map<String, dynamic> json) {
    return CompiledCurriculumModuleDto(
      schemaVersion: json['schema_version'] as String,
      contentVersion: json['content_version'] as String,
      moduleId: json['module_id'] as String,
      tier: json['tier'] as int,
      title: json['title'] as String,
      prerequisites: (json['prerequisites'] as List<dynamic>).cast<String>(),
      concepts: (json['concepts'] as List<dynamic>).cast<String>(),
      estimatedMinutes: json['estimated_minutes'] as int,
      items: (json['items'] as List<dynamic>)
          .map(
            (dynamic e) =>
                CompiledCurriculumItemDto.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
      checkpoint: json['checkpoint'] == null
          ? null
          : CheckpointSpecDto.fromJson(
              json['checkpoint'] as Map<String, dynamic>,
            ),
    );
  }

  final String schemaVersion;
  final String contentVersion;
  final String moduleId;
  final int tier;
  final String title;
  final List<String> prerequisites;
  final List<String> concepts;
  final int estimatedMinutes;
  final List<CompiledCurriculumItemDto> items;
  final CheckpointSpecDto? checkpoint;

  List<CompiledCurriculumItemDto> get guidedDemos => items
      .where((CompiledCurriculumItemDto item) => item.kind == 'guided_demo')
      .toList(growable: false);

  List<CompiledCurriculumItemDto> get exercises => items
      .where((CompiledCurriculumItemDto item) => item.kind != 'guided_demo')
      .toList(growable: false);
}

/// Checkpoint threshold specification attached to a module.
class CheckpointSpecDto {
  const CheckpointSpecDto({
    required this.minAccuracyPct,
    required this.maxHintsAllowed,
    required this.itemIds,
  });

  factory CheckpointSpecDto.fromJson(Map<String, dynamic> json) {
    return CheckpointSpecDto(
      minAccuracyPct: json['min_accuracy_pct'] as int,
      maxHintsAllowed: json['max_hints_allowed'] as int,
      itemIds: (json['item_ids'] as List<dynamic>).cast<String>(),
    );
  }

  final int minAccuracyPct;
  final int maxHintsAllowed;
  final List<String> itemIds;
}

/// Live state DTO for an interactive curriculum exercise run in Rust `study_core`.
class ExerciseStateDto {
  const ExerciseStateDto({
    required this.exerciseId,
    required this.moduleId,
    required this.itemId,
    required this.kind,
    required this.goal,
    required this.snapshot,
    required this.legalMoves,
    required this.hintsRevealed,
    required this.totalHintsAvailable,
    required this.maxHintsAllowed,
    required this.wrongAttempts,
    required this.accuracyPct,
    required this.completed,
    required this.passed,
    required this.lastFeedback,
    required this.lastDiagnosis,
    required this.hintHighlights,
  });

  factory ExerciseStateDto.fromJson(Map<String, dynamic> json) {
    return ExerciseStateDto(
      exerciseId: json['exercise_id'] as int,
      moduleId: json['module_id'] as String,
      itemId: json['item_id'] as String,
      kind: json['kind'] as String,
      goal: json['goal'] as String?,
      snapshot:
          BoardSnapshotDto.fromJson(json['snapshot'] as Map<String, dynamic>),
      legalMoves: (json['legal_moves'] as List<dynamic>)
          .map((dynamic e) => LegalMoveDto.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      hintsRevealed: (json['hints_revealed'] as List<dynamic>)
          .map((dynamic e) => HintSpecDto.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      totalHintsAvailable: json['total_hints_available'] as int,
      maxHintsAllowed: json['max_hints_allowed'] as int?,
      wrongAttempts: json['wrong_attempts'] as int,
      accuracyPct: json['accuracy_pct'] as int,
      completed: json['completed'] as bool,
      passed: json['passed'] as bool,
      lastFeedback: json['last_feedback'] as String?,
      lastDiagnosis: json['last_diagnosis'] as String?,
      hintHighlights: (json['hint_highlights'] as List<dynamic>).cast<String>(),
    );
  }

  final int exerciseId;
  final String moduleId;
  final String itemId;
  final String kind;
  final String? goal;
  final BoardSnapshotDto snapshot;
  final List<LegalMoveDto> legalMoves;
  final List<HintSpecDto> hintsRevealed;
  final int totalHintsAvailable;
  final int? maxHintsAllowed;
  final int wrongAttempts;
  final int accuracyPct;
  final bool completed;
  final bool passed;
  final String? lastFeedback;
  final String? lastDiagnosis;
  final List<String> hintHighlights;
}

/// Evaluation response for a candidate move submitted to an exercise.
class ExerciseMoveResultDto {
  const ExerciseMoveResultDto({
    required this.accepted,
    required this.outcome,
    required this.state,
    required this.learnerTransition,
    required this.opponentReplyTransition,
  });

  factory ExerciseMoveResultDto.fromJson(Map<String, dynamic> json) {
    return ExerciseMoveResultDto(
      accepted: json['accepted'] as bool,
      outcome: json['outcome'] as String,
      state:
          ExerciseStateDto.fromJson(json['state'] as Map<String, dynamic>),
      learnerTransition: json['learner_transition'] == null
          ? null
          : CommittedTransitionDto.fromJson(
              json['learner_transition'] as Map<String, dynamic>,
            ),
      opponentReplyTransition: json['opponent_reply_transition'] == null
          ? null
          : CommittedTransitionDto.fromJson(
              json['opponent_reply_transition'] as Map<String, dynamic>,
            ),
    );
  }

  final bool accepted;
  final String outcome;
  final ExerciseStateDto state;
  final CommittedTransitionDto? learnerTransition;
  final CommittedTransitionDto? opponentReplyTransition;
}

/// Summary record for grading a module checkpoint.
class ItemAttemptSummaryDto {
  const ItemAttemptSummaryDto({
    required this.itemId,
    required this.completed,
    required this.accuracyPct,
    required this.hintsUsed,
  });

  final String itemId;
  final bool completed;
  final int accuracyPct;
  final int hintsUsed;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'item_id': itemId,
        'completed': completed,
        'accuracy_pct': accuracyPct,
        'hints_used': hintsUsed,
      };
}

/// Checkpoint grading outcome returned by Rust `study_core::evaluate_checkpoint`.
class CheckpointEvaluationDto {
  const CheckpointEvaluationDto({
    required this.moduleId,
    required this.passed,
    required this.accuracyPct,
    required this.minAccuracyPct,
    required this.itemsPassed,
    required this.itemsTotal,
    required this.totalHintsUsed,
    required this.maxHintsAllowed,
    required this.summary,
  });

  factory CheckpointEvaluationDto.fromJson(Map<String, dynamic> json) {
    return CheckpointEvaluationDto(
      moduleId: json['module_id'] as String,
      passed: json['passed'] as bool,
      accuracyPct: json['accuracy_pct'] as int,
      minAccuracyPct: json['min_accuracy_pct'] as int,
      itemsPassed: json['items_passed'] as int,
      itemsTotal: json['items_total'] as int,
      totalHintsUsed: json['total_hints_used'] as int,
      maxHintsAllowed: json['max_hints_allowed'] as int,
      summary: json['summary'] as String,
    );
  }

  final String moduleId;
  final bool passed;
  final int accuracyPct;
  final int minAccuracyPct;
  final int itemsPassed;
  final int itemsTotal;
  final int totalHintsUsed;
  final int maxHintsAllowed;
  final String summary;
}

/// Interactive Visual Notation Explorer entry compiled in Rust `study_core`.
class NotationSymbolEntryDto {
  const NotationSymbolEntryDto({
    required this.id,
    required this.symbol,
    required this.title,
    required this.summary,
    required this.annotationSource,
    required this.highlights,
    required this.arrows,
    required this.snapshotBefore,
    required this.transition,
  });

  factory NotationSymbolEntryDto.fromJson(Map<String, dynamic> json) {
    return NotationSymbolEntryDto(
      id: json['id'] as String,
      symbol: json['symbol'] as String,
      title: json['title'] as String,
      summary: json['summary'] as String,
      annotationSource: json['annotation_source'] as String,
      highlights: (json['highlights'] as List<dynamic>).cast<String>(),
      arrows: (json['arrows'] as List<dynamic>)
          .map((dynamic e) => GuidedArrowDto.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      snapshotBefore: BoardSnapshotDto.fromJson(
        json['snapshot_before'] as Map<String, dynamic>,
      ),
      transition: CommittedTransitionDto.fromJson(
        json['transition'] as Map<String, dynamic>,
      ),
    );
  }

  final String id;
  final String symbol;
  final String title;
  final String summary;
  final String annotationSource;
  final List<String> highlights;
  final List<GuidedArrowDto> arrows;
  final BoardSnapshotDto snapshotBefore;
  final CommittedTransitionDto transition;
}

/// Offline verified Chess Encyclopedia reference article DTO.
class EncyclopediaEntryDto {
  const EncyclopediaEntryDto({
    required this.id,
    required this.title,
    required this.category,
    required this.tags,
    required this.summary,
    required this.keyTakeaway,
    required this.relatedModuleId,
    required this.annotationSource,
    required this.highlights,
    required this.arrows,
    required this.exampleSnapshot,
  });

  factory EncyclopediaEntryDto.fromJson(Map<String, dynamic> json) {
    return EncyclopediaEntryDto(
      id: json['id'] as String,
      title: json['title'] as String,
      category: json['category'] as String,
      tags: (json['tags'] as List<dynamic>).cast<String>(),
      summary: json['summary'] as String,
      keyTakeaway: json['key_takeaway'] as String,
      relatedModuleId: json['related_module_id'] as String?,
      annotationSource: json['annotation_source'] as String,
      highlights: (json['highlights'] as List<dynamic>).cast<String>(),
      arrows: (json['arrows'] as List<dynamic>)
          .map((dynamic e) => GuidedArrowDto.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      exampleSnapshot: BoardSnapshotDto.fromJson(
        json['example_snapshot'] as Map<String, dynamic>,
      ),
    );
  }

  final String id;
  final String title;
  final String category;
  final List<String> tags;
  final String summary;
  final String keyTakeaway;
  final String? relatedModuleId;
  final String annotationSource;
  final List<String> highlights;
  final List<GuidedArrowDto> arrows;
  final BoardSnapshotDto exampleSnapshot;
}

/// Node in Rust's verified Concept Dependency Graph (DAG).
class ConceptDagNodeDto {
  const ConceptDagNodeDto({
    required this.moduleId,
    required this.title,
    required this.tier,
    required this.depth,
    required this.concepts,
    required this.prerequisites,
    required this.unlocks,
    required this.unlocked,
    required this.completed,
  });

  factory ConceptDagNodeDto.fromJson(Map<String, dynamic> json) {
    return ConceptDagNodeDto(
      moduleId: json['module_id'] as String,
      title: json['title'] as String,
      tier: json['tier'] as int,
      depth: json['depth'] as int,
      concepts: (json['concepts'] as List<dynamic>).cast<String>(),
      prerequisites: (json['prerequisites'] as List<dynamic>).cast<String>(),
      unlocks: (json['unlocks'] as List<dynamic>).cast<String>(),
      unlocked: json['unlocked'] as bool,
      completed: json['completed'] as bool,
    );
  }

  final String moduleId;
  final String title;
  final int tier;
  final int depth;
  final List<String> concepts;
  final List<String> prerequisites;
  final List<String> unlocks;
  final bool unlocked;
  final bool completed;
}

/// Directed prerequisite edge in the Concept DAG.
class ConceptDagEdgeDto {
  const ConceptDagEdgeDto({
    required this.fromModuleId,
    required this.toModuleId,
  });

  factory ConceptDagEdgeDto.fromJson(Map<String, dynamic> json) {
    return ConceptDagEdgeDto(
      fromModuleId: json['from_module_id'] as String,
      toModuleId: json['to_module_id'] as String,
    );
  }

  final String fromModuleId;
  final String toModuleId;
}

/// Verified acyclic Concept Dependency Graph report.
class ConceptDagReportDto {
  const ConceptDagReportDto({
    required this.nodes,
    required this.edges,
  });

  factory ConceptDagReportDto.fromJson(Map<String, dynamic> json) {
    return ConceptDagReportDto(
      nodes: (json['nodes'] as List<dynamic>)
          .map((dynamic e) => ConceptDagNodeDto.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      edges: (json['edges'] as List<dynamic>)
          .map((dynamic e) => ConceptDagEdgeDto.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
    );
  }

  final List<ConceptDagNodeDto> nodes;
  final List<ConceptDagEdgeDto> edges;
}

/// Complete Subphase 4.3 Study Atlas (Concept DAG + Visual Notation + Encyclopedia).
class StudyAtlasDto {
  const StudyAtlasDto({
    required this.conceptDag,
    required this.notationSymbols,
    required this.encyclopedia,
  });

  factory StudyAtlasDto.fromJson(Map<String, dynamic> json) {
    return StudyAtlasDto(
      conceptDag: ConceptDagReportDto.fromJson(
        json['concept_dag'] as Map<String, dynamic>,
      ),
      notationSymbols: (json['notation_symbols'] as List<dynamic>)
          .map(
            (dynamic e) =>
                NotationSymbolEntryDto.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
      encyclopedia: (json['encyclopedia'] as List<dynamic>)
          .map(
            (dynamic e) =>
                EncyclopediaEntryDto.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
    );
  }

  final ConceptDagReportDto conceptDag;
  final List<NotationSymbolEntryDto> notationSymbols;
  final List<EncyclopediaEntryDto> encyclopedia;
}

/// Six progressive Mastery Certification tiers (`Subphase 15.1.1`).
enum MasteryTierDto {
  beginner('beginner', 'Beginner'),
  intermediate('intermediate', 'Intermediate'),
  advanced('advanced', 'Advanced'),
  expert('expert', 'Expert'),
  master('master', 'Master'),
  grandmaster('grandmaster', 'Grandmaster');

  const MasteryTierDto(this.wireName, this.displayTitle);

  final String wireName;
  final String displayTitle;

  static MasteryTierDto fromWire(String? raw) {
    return switch (raw?.trim().toLowerCase()) {
      'intermediate' => MasteryTierDto.intermediate,
      'advanced' => MasteryTierDto.advanced,
      'expert' => MasteryTierDto.expert,
      'master' => MasteryTierDto.master,
      'grandmaster' => MasteryTierDto.grandmaster,
      'beginner' || null || '' => MasteryTierDto.beginner,
      final other => throw FormatException('Unknown MasteryTier: $other'),
    };
  }
}

class CertificationExamItemRefDto {
  const CertificationExamItemRefDto({
    required this.moduleId,
    required this.moduleTitle,
    required this.curriculumTier,
    required this.itemId,
    required this.initialFen,
    this.goal,
  });

  factory CertificationExamItemRefDto.fromJson(Map<String, dynamic> json) {
    return CertificationExamItemRefDto(
      moduleId: json['module_id'] as String,
      moduleTitle: json['module_title'] as String,
      curriculumTier: (json['curriculum_tier'] as num).toInt(),
      itemId: json['item_id'] as String,
      initialFen: json['initial_fen'] as String,
      goal: json['goal'] as String?,
    );
  }

  final String moduleId;
  final String moduleTitle;
  final int curriculumTier;
  final String itemId;
  final String initialFen;
  final String? goal;
}

class MasteryCertificateDto {
  const MasteryCertificateDto({
    required this.certificateId,
    required this.tier,
    required this.tierTitle,
    required this.learnerName,
    required this.scorePct,
    required this.passThresholdPct,
    required this.itemsPassed,
    required this.itemsTotal,
    required this.curriculumCompletionPct,
    required this.issuedAtEpochMs,
    required this.verificationDigest,
    required this.certificateSvg,
    required this.certificateMarkdown,
  });

  factory MasteryCertificateDto.fromJson(Map<String, dynamic> json) {
    return MasteryCertificateDto(
      certificateId: json['certificate_id'] as String,
      tier: MasteryTierDto.fromWire(json['tier'] as String?),
      tierTitle: json['tier_title'] as String,
      learnerName: json['learner_name'] as String,
      scorePct: (json['score_pct'] as num).toInt(),
      passThresholdPct: (json['pass_threshold_pct'] as num).toInt(),
      itemsPassed: (json['items_passed'] as num).toInt(),
      itemsTotal: (json['items_total'] as num).toInt(),
      curriculumCompletionPct:
          (json['curriculum_completion_pct'] as num).toInt(),
      issuedAtEpochMs: (json['issued_at_epoch_ms'] as num).toInt(),
      verificationDigest: json['verification_digest'] as String,
      certificateSvg: json['certificate_svg'] as String,
      certificateMarkdown: json['certificate_markdown'] as String,
    );
  }

  final String certificateId;
  final MasteryTierDto tier;
  final String tierTitle;
  final String learnerName;
  final int scorePct;
  final int passThresholdPct;
  final int itemsPassed;
  final int itemsTotal;
  final int curriculumCompletionPct;
  final int issuedAtEpochMs;
  final String verificationDigest;
  final String certificateSvg;
  final String certificateMarkdown;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'certificate_id': certificateId,
      'tier': tier.wireName,
      'tier_title': tierTitle,
      'learner_name': learnerName,
      'score_pct': scorePct,
      'pass_threshold_pct': passThresholdPct,
      'items_passed': itemsPassed,
      'items_total': itemsTotal,
      'curriculum_completion_pct': curriculumCompletionPct,
      'issued_at_epoch_ms': issuedAtEpochMs,
      'verification_digest': verificationDigest,
      'certificate_svg': certificateSvg,
      'certificate_markdown': certificateMarkdown,
    };
  }
}

class CertificationTierSummaryDto {
  const CertificationTierSummaryDto({
    required this.tier,
    required this.title,
    required this.subtitle,
    required this.curriculumTierRange,
    required this.passThresholdPct,
    required this.maxHintsAllowed,
    required this.requiredModuleIds,
    required this.completedModulesCount,
    required this.totalModulesCount,
    required this.curriculumProgressPct,
    required this.certified,
    required this.examItems,
    this.bestScorePct,
    this.certificate,
  });

  factory CertificationTierSummaryDto.fromJson(Map<String, dynamic> json) {
    return CertificationTierSummaryDto(
      tier: MasteryTierDto.fromWire(json['tier'] as String?),
      title: json['title'] as String,
      subtitle: json['subtitle'] as String,
      curriculumTierRange: json['curriculum_tier_range'] as String,
      passThresholdPct: (json['pass_threshold_pct'] as num).toInt(),
      maxHintsAllowed: (json['max_hints_allowed'] as num).toInt(),
      requiredModuleIds:
          (json['required_module_ids'] as List<dynamic>).cast<String>(),
      completedModulesCount: (json['completed_modules_count'] as num).toInt(),
      totalModulesCount: (json['total_modules_count'] as num).toInt(),
      curriculumProgressPct: (json['curriculum_progress_pct'] as num).toInt(),
      certified: json['certified'] as bool,
      bestScorePct: (json['best_score_pct'] as num?)?.toInt(),
      examItems: (json['exam_items'] as List<dynamic>)
          .map(
            (dynamic e) => CertificationExamItemRefDto.fromJson(
              e as Map<String, dynamic>,
            ),
          )
          .toList(growable: false),
      certificate: json['certificate'] == null
          ? null
          : MasteryCertificateDto.fromJson(
              json['certificate'] as Map<String, dynamic>,
            ),
    );
  }

  final MasteryTierDto tier;
  final String title;
  final String subtitle;
  final String curriculumTierRange;
  final int passThresholdPct;
  final int maxHintsAllowed;
  final List<String> requiredModuleIds;
  final int completedModulesCount;
  final int totalModulesCount;
  final int curriculumProgressPct;
  final bool certified;
  final int? bestScorePct;
  final List<CertificationExamItemRefDto> examItems;
  final MasteryCertificateDto? certificate;
}

class CertificationOverviewReportDto {
  const CertificationOverviewReportDto({
    required this.certifiedCount,
    required this.totalTiers,
    required this.completedModulesCount,
    required this.totalModulesCount,
    required this.tiers,
  });

  factory CertificationOverviewReportDto.fromJson(Map<String, dynamic> json) {
    return CertificationOverviewReportDto(
      certifiedCount: (json['certified_count'] as num).toInt(),
      totalTiers: (json['total_tiers'] as num).toInt(),
      completedModulesCount: (json['completed_modules_count'] as num).toInt(),
      totalModulesCount: (json['total_modules_count'] as num).toInt(),
      tiers: (json['tiers'] as List<dynamic>)
          .map(
            (dynamic e) => CertificationTierSummaryDto.fromJson(
              e as Map<String, dynamic>,
            ),
          )
          .toList(growable: false),
    );
  }

  final int certifiedCount;
  final int totalTiers;
  final int completedModulesCount;
  final int totalModulesCount;
  final List<CertificationTierSummaryDto> tiers;
}

class CertificationItemAttemptDto {
  const CertificationItemAttemptDto({
    required this.moduleId,
    required this.attempt,
  });

  final String moduleId;
  final ItemAttemptSummaryDto attempt;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'module_id': moduleId,
      'attempt': attempt.toJson(),
    };
  }
}

class CertificationExamOutcomeDto {
  const CertificationExamOutcomeDto({
    required this.tier,
    required this.passed,
    required this.scorePct,
    required this.passThresholdPct,
    required this.itemsPassed,
    required this.itemsTotal,
    required this.totalHintsUsed,
    required this.maxHintsAllowed,
    required this.summary,
    this.certificate,
  });

  factory CertificationExamOutcomeDto.fromJson(Map<String, dynamic> json) {
    return CertificationExamOutcomeDto(
      tier: MasteryTierDto.fromWire(json['tier'] as String?),
      passed: json['passed'] as bool,
      scorePct: (json['score_pct'] as num).toInt(),
      passThresholdPct: (json['pass_threshold_pct'] as num).toInt(),
      itemsPassed: (json['items_passed'] as num).toInt(),
      itemsTotal: (json['items_total'] as num).toInt(),
      totalHintsUsed: (json['total_hints_used'] as num).toInt(),
      maxHintsAllowed: (json['max_hints_allowed'] as num).toInt(),
      summary: json['summary'] as String,
      certificate: json['certificate'] == null
          ? null
          : MasteryCertificateDto.fromJson(
              json['certificate'] as Map<String, dynamic>,
            ),
    );
  }

  final MasteryTierDto tier;
  final bool passed;
  final int scorePct;
  final int passThresholdPct;
  final int itemsPassed;
  final int itemsTotal;
  final int totalHintsUsed;
  final int maxHintsAllowed;
  final String summary;
  final MasteryCertificateDto? certificate;
}
