import 'dart:async';

import 'package:flutter/material.dart';

import '../board/board_arrows.dart';
import '../board/board_theme.dart';
import '../bridge/bridge_models.dart';
import '../bridge/studio_bridge.dart';
import '../storage/studio_database.dart';
import 'certification_panel.dart';
import 'curriculum_models.dart';
import 'knowledge_explorer_widget.dart';
import 'learning_path_models.dart';

export 'curriculum_models.dart' show LessonBoardPresentation;

enum _LessonSubMode {
  guidedDemo,
  exercise,
  certification,
  notation,
  encyclopedia,
  skillGraph,
}

enum _TrainerFilter {
  all,
  pawnBreaks,
  quietMoves,
  forcedMoves,
  combinations,
  defense,
}

/// Interactive Curriculum Module Browser, Guided Demo Player & Exercise Engine
/// (`CURRICULUM.md` §1 & §3, `ROADMAP.md` Subphase 4.1–4.2).
class LessonPlayerWidget extends StatefulWidget {
  const LessonPlayerWidget({
    super.key,
    required this.modules,
    required this.theme,
    required this.onPresentationChanged,
    this.bridge,
    this.database,
    this.isLoading = false,
    this.loadError,
    this.onRetryLoad,
    this.requestedModuleId,
    this.onOpenAdaptiveDrills,
    this.onOpenRecommendedGmGame,
    this.onLaunchSimulation,
  });

  final List<CompiledCurriculumModuleDto> modules;
  final StudioBoardTheme theme;
  final ValueChanged<LessonBoardPresentation?> onPresentationChanged;
  final StudioBridge? bridge;
  final StudioDatabase? database;
  final bool isLoading;
  final String? loadError;
  final VoidCallback? onRetryLoad;
  final String? requestedModuleId;
  final VoidCallback? onOpenAdaptiveDrills;
  final ValueChanged<String>? onOpenRecommendedGmGame;
  final void Function(String fen, String title)? onLaunchSimulation;

  @override
  State<LessonPlayerWidget> createState() => _LessonPlayerWidgetState();
}

class _LessonPlayerWidgetState extends State<LessonPlayerWidget> {
  int _selectedModuleIndex = 0;
  AcademyStage? _selectedStage;
  _LessonSubMode _subMode = _LessonSubMode.guidedDemo;

  // Guided Demo state
  int _stepIndex = 0;
  bool _stepMovePlayed = false;
  Timer? _autoPlayTimer;
  bool _isAutoPlaying = false;

  // Interactive Exercise & Checkpoint state
  int _selectedExerciseIndex = 0;
  _TrainerFilter _trainerFilter = _TrainerFilter.all;
  ExerciseStateDto? _activeExercise;
  CommittedTransitionDto? _exerciseTransition;
  bool _exerciseBusy = false;
  final Map<String, Map<String, ItemAttemptSummaryDto>> _attemptsByModule =
      <String, Map<String, ItemAttemptSummaryDto>>{};
  final Map<String, CheckpointEvaluationDto> _checkpointsByModule =
      <String, CheckpointEvaluationDto>{};
  final Set<String> _completedModuleIds = <String>{};
  StudyAtlasDto? _studyAtlas;
  bool _atlasLoading = false;

  CompiledCurriculumModuleDto? get _activeModule {
    if (widget.modules.isEmpty) return null;
    final int idx = _selectedModuleIndex.clamp(0, widget.modules.length - 1);
    return widget.modules[idx];
  }

  CompiledCurriculumItemDto? get _activeDemo {
    final CompiledCurriculumModuleDto? mod = _activeModule;
    if (mod == null) return null;
    final List<CompiledCurriculumItemDto> demos = mod.guidedDemos;
    if (demos.isNotEmpty) return demos.first;
    return mod.items.isNotEmpty ? mod.items.first : null;
  }

  CompiledCurriculumItemDto? get _activeExerciseItem {
    final CompiledCurriculumModuleDto? mod = _activeModule;
    if (mod == null) return null;
    final List<CompiledCurriculumItemDto> list = mod.exercises;
    if (list.isEmpty) return null;
    final int idx = _selectedExerciseIndex.clamp(0, list.length - 1);
    return list[idx];
  }

  CompiledDemoStepDto? get _activeStep {
    final CompiledCurriculumItemDto? demo = _activeDemo;
    if (demo == null || demo.steps.isEmpty) return null;
    final int idx = _stepIndex.clamp(0, demo.steps.length - 1);
    return demo.steps[idx];
  }

  @override
  void initState() {
    super.initState();
    _loadPersistedCompletedModules();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final String? requested = widget.requestedModuleId;
      if (requested != null && widget.modules.isNotEmpty) {
        _openModuleById(requested);
      } else {
        _emitPresentation();
      }
    });
  }

  Future<void> _loadPersistedCompletedModules() async {
    final StudioDatabase? db = widget.database;
    if (db == null) return;
    try {
      final List<String> saved = await db.loadCompletedModuleIds();
      if (!mounted || saved.isEmpty) return;
      setState(() {
        _completedModuleIds.addAll(saved);
      });
      if (_studyAtlas != null) {
        await _ensureStudyAtlasLoaded(force: true);
      }
    } catch (_) {}
  }

  @override
  void didUpdateWidget(covariant LessonPlayerWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.modules != widget.modules) {
      _selectedModuleIndex = 0;
      _selectedExerciseIndex = 0;
      _stepIndex = 0;
      _stepMovePlayed = false;
      _stopAutoPlay(notify: false);
      _disposeActiveExerciseQuietly();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          if (widget.requestedModuleId != null) {
            _openModuleById(widget.requestedModuleId!);
          } else {
            _emitPresentation();
          }
        }
      });
    } else if (widget.requestedModuleId != null &&
        widget.requestedModuleId != oldWidget.requestedModuleId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.requestedModuleId != null) {
          _openModuleById(widget.requestedModuleId!);
        }
      });
    }
  }

  @override
  void dispose() {
    _stopAutoPlay(notify: false);
    _disposeActiveExerciseQuietly();
    super.dispose();
  }

  void _disposeActiveExerciseQuietly() {
    final ExerciseStateDto? ex = _activeExercise;
    final StudioBridge? bridge = widget.bridge;
    _activeExercise = null;
    _exerciseTransition = null;
    if (ex != null && bridge != null) {
      bridge.destroyExercise(ex.exerciseId).ignore();
    }
  }

  void _stopAutoPlay({bool notify = true}) {
    _autoPlayTimer?.cancel();
    _autoPlayTimer = null;
    if (_isAutoPlaying && notify && mounted) {
      setState(() => _isAutoPlaying = false);
    } else {
      _isAutoPlaying = false;
    }
  }

  void _emitPresentation() {
    if (_subMode == _LessonSubMode.exercise) {
      final ExerciseStateDto? ex = _activeExercise;
      final CompiledCurriculumItemDto? exItem = _activeExerciseItem;
      if (ex != null) {
        widget.onPresentationChanged(
          LessonBoardPresentation(
            snapshot: ex.snapshot,
            transition: _exerciseTransition,
            highlights: ex.hintHighlights.toSet(),
            legalMoves: ex.completed ? const <LegalMoveDto>[] : ex.legalMoves,
            onExerciseMove: ex.completed ? null : _submitExerciseMove,
          ),
        );
        return;
      }
      if (exItem != null) {
        widget.onPresentationChanged(
          LessonBoardPresentation(snapshot: exItem.initialSnapshot),
        );
        return;
      }
      widget.onPresentationChanged(null);
      return;
    }

    final CompiledCurriculumItemDto? demo = _activeDemo;
    final CompiledDemoStepDto? step = _activeStep;
    if (demo == null) {
      widget.onPresentationChanged(null);
      return;
    }
    if (step == null) {
      widget.onPresentationChanged(
        LessonBoardPresentation(snapshot: demo.initialSnapshot),
      );
      return;
    }

    final bool played = _stepMovePlayed && step.transition != null;
    final BoardSnapshotDto snap =
        played ? step.transition!.snapshot : step.snapshotBefore;
    final CommittedTransitionDto? transition = played ? step.transition : null;
    final List<BoardArrowSpec> arrows = step.arrows
        .map(
          (GuidedArrowDto a) => BoardArrowSpec(
            from: a.from,
            to: a.to,
            layer: BoardArrowLayer.instructional,
          ),
        )
        .toList(growable: false);

    widget.onPresentationChanged(
      LessonBoardPresentation(
        snapshot: snap,
        transition: transition,
        arrows: arrows,
        highlights: step.highlights.toSet(),
      ),
    );
  }

  void _selectModule(int index) {
    _stopAutoPlay(notify: false);
    _disposeActiveExerciseQuietly();
    setState(() {
      _selectedModuleIndex = index;
      _selectedExerciseIndex = 0;
      _stepIndex = 0;
      _stepMovePlayed = false;
      _subMode = _LessonSubMode.guidedDemo;
    });
    _emitPresentation();
  }

  Future<void> _switchSubMode(_LessonSubMode mode) async {
    if (_subMode == mode) return;
    _stopAutoPlay(notify: false);
    if (_subMode == _LessonSubMode.exercise && mode != _LessonSubMode.exercise) {
      _disposeActiveExerciseQuietly();
    }
    setState(() => _subMode = mode);
    if (mode == _LessonSubMode.exercise) {
      await _startActiveExercise();
    } else if (mode == _LessonSubMode.notation ||
        mode == _LessonSubMode.encyclopedia ||
        mode == _LessonSubMode.skillGraph) {
      await _ensureStudyAtlasLoaded();
      if (mode == _LessonSubMode.skillGraph) {
        _emitPresentation();
      }
    } else {
      _emitPresentation();
    }
  }

  Future<void> _ensureStudyAtlasLoaded({bool force = false}) async {
    final StudioBridge? bridge = widget.bridge;
    if (bridge == null) return;
    if (!force && (_studyAtlas != null || _atlasLoading)) return;
    setState(() => _atlasLoading = true);
    try {
      final StudyAtlasDto atlas = await bridge.getStudyAtlas(
        completedModuleIds: _completedModuleIds.toList(growable: false),
      );
      if (!mounted) return;
      setState(() => _studyAtlas = atlas);
    } finally {
      if (mounted) {
        setState(() => _atlasLoading = false);
      }
    }
  }

  void _openModuleById(String moduleId) {
    final int idx = widget.modules.indexWhere(
      (CompiledCurriculumModuleDto m) => m.moduleId == moduleId,
    );
    if (idx < 0) return;
    if (_selectedStage != null &&
        !_selectedStage!.containsTier(widget.modules[idx].tier)) {
      _selectedStage = AcademyStage.forTier(widget.modules[idx].tier);
    }
    _selectModule(idx);
  }

  void _selectStage(AcademyStage? stage) {
    final int firstMatchingIdx = stage == null
        ? 0
        : widget.modules.indexWhere(
            (CompiledCurriculumModuleDto m) => stage.containsTier(m.tier),
          );
    setState(() {
      _selectedStage = stage;
    });
    if (stage != null &&
        firstMatchingIdx >= 0 &&
        (_activeModule == null || !stage.containsTier(_activeModule!.tier))) {
      _selectModule(firstMatchingIdx);
    }
  }

  void _continueNextRecommendedModule() {
    final AcademyStage? filter = _selectedStage;
    int nextIdx = widget.modules.indexWhere(
      (CompiledCurriculumModuleDto m) =>
          (filter == null || filter.containsTier(m.tier)) &&
          !_completedModuleIds.contains(m.moduleId),
    );
    if (nextIdx < 0) {
      nextIdx = widget.modules.indexWhere(
        (CompiledCurriculumModuleDto m) =>
            filter == null || filter.containsTier(m.tier),
      );
    }
    if (nextIdx >= 0) {
      _selectModule(nextIdx);
    }
  }

  Future<void> _openTrainerDrill(int moduleIndex, int exerciseIndex) async {
    _stopAutoPlay(notify: false);
    _disposeActiveExerciseQuietly();
    setState(() {
      _selectedModuleIndex = moduleIndex;
      _selectedExerciseIndex = exerciseIndex;
      _stepIndex = 0;
      _stepMovePlayed = false;
      _subMode = _LessonSubMode.exercise;
    });
    await _startActiveExercise();
  }

  bool _matchesTrainerFilter(String kind) {
    switch (_trainerFilter) {
      case _TrainerFilter.all:
        return true;
      case _TrainerFilter.pawnBreaks:
        return kind == 'pawn_break_trainer';
      case _TrainerFilter.quietMoves:
        return kind == 'quiet_move_drill';
      case _TrainerFilter.forcedMoves:
        return kind == 'forced_move_drill';
      case _TrainerFilter.combinations:
        return kind == 'tactical_exercise' || kind == 'candidate_move_drill';
      case _TrainerFilter.defense:
        return kind == 'defensive_resource_trainer';
    }
  }

  String _trainerModeLabel(String kind) {
    switch (kind) {
      case 'pawn_break_trainer':
        return 'Pawn-Break Trainer';
      case 'quiet_move_drill':
        return 'Quiet-Move Drill';
      case 'forced_move_drill':
        return 'Forced-Move Drill';
      case 'candidate_move_drill':
        return 'Candidate-Move Drill';
      case 'defensive_resource_trainer':
        return 'Defensive Trainer';
      case 'tactical_exercise':
        return 'Tactical Combination';
      default:
        return 'Interactive Drill';
    }
  }

  Future<void> _startActiveExercise() async {
    final StudioBridge? bridge = widget.bridge;
    final CompiledCurriculumModuleDto? mod = _activeModule;
    final CompiledCurriculumItemDto? item = _activeExerciseItem;
    if (bridge == null || mod == null || item == null) {
      _emitPresentation();
      return;
    }
    _disposeActiveExerciseQuietly();
    setState(() => _exerciseBusy = true);
    try {
      final ExerciseStateDto started =
          await bridge.startExercise(mod.moduleId, item.id);
      if (!mounted) {
        bridge.destroyExercise(started.exerciseId).ignore();
        return;
      }
      setState(() {
        _activeExercise = started;
        _exerciseTransition = null;
      });
      _emitPresentation();
    } finally {
      if (mounted) {
        setState(() => _exerciseBusy = false);
      }
    }
  }

  Future<void> _submitExerciseMove(
    String from,
    String to, {
    PieceKindDto? promotion,
  }) async {
    final StudioBridge? bridge = widget.bridge;
    final ExerciseStateDto? ex = _activeExercise;
    if (bridge == null || ex == null || _exerciseBusy || ex.completed) return;

    setState(() => _exerciseBusy = true);
    try {
      final ExerciseMoveResultDto res = await bridge.submitExerciseMove(
        ex.exerciseId,
        from,
        to,
        promotion: promotion,
      );
      if (!mounted) return;

      if (res.learnerTransition != null && res.opponentReplyTransition != null) {
        // Animate learner's move first, then play opponent auto-reply smoothly
        setState(() {
          _activeExercise = ExerciseStateDto(
            exerciseId: res.state.exerciseId,
            moduleId: res.state.moduleId,
            itemId: res.state.itemId,
            kind: res.state.kind,
            goal: res.state.goal,
            snapshot: res.learnerTransition!.snapshot,
            legalMoves: const <LegalMoveDto>[],
            hintsRevealed: res.state.hintsRevealed,
            totalHintsAvailable: res.state.totalHintsAvailable,
            maxHintsAllowed: res.state.maxHintsAllowed,
            wrongAttempts: res.state.wrongAttempts,
            accuracyPct: res.state.accuracyPct,
            completed: false,
            passed: false,
            lastFeedback: res.state.lastFeedback,
            lastDiagnosis: null,
            hintHighlights: res.state.hintHighlights,
          );
          _exerciseTransition = res.learnerTransition;
        });
        _emitPresentation();
        await Future<void>.delayed(const Duration(milliseconds: 220));
        if (!mounted || _activeExercise?.exerciseId != ex.exerciseId) return;
      }

      setState(() {
        _activeExercise = res.state;
        _exerciseTransition =
            res.opponentReplyTransition ?? res.learnerTransition;
      });
      _emitPresentation();

      if (res.state.completed) {
        await _recordAttemptAndEvaluateCheckpoint(res.state);
      }
    } finally {
      if (mounted) {
        setState(() => _exerciseBusy = false);
      }
    }
  }

  Future<void> _requestHint() async {
    final StudioBridge? bridge = widget.bridge;
    final ExerciseStateDto? ex = _activeExercise;
    if (bridge == null || ex == null || _exerciseBusy) return;
    setState(() => _exerciseBusy = true);
    try {
      final ExerciseStateDto next = await bridge.requestExerciseHint(
        ex.exerciseId,
      );
      if (!mounted) return;
      setState(() {
        _activeExercise = next;
      });
      _emitPresentation();
    } finally {
      if (mounted) {
        setState(() => _exerciseBusy = false);
      }
    }
  }

  Future<void> _recordAttemptAndEvaluateCheckpoint(
    ExerciseStateDto state,
  ) async {
    final StudioBridge? bridge = widget.bridge;
    if (bridge == null) return;
    final Map<String, ItemAttemptSummaryDto> moduleAttempts =
        _attemptsByModule.putIfAbsent(
          state.moduleId,
          () => <String, ItemAttemptSummaryDto>{},
        );
    moduleAttempts[state.itemId] = ItemAttemptSummaryDto(
      itemId: state.itemId,
      completed: state.completed,
      accuracyPct: state.accuracyPct,
      hintsUsed: state.hintsRevealed.length,
    );
    final CheckpointEvaluationDto eval = await bridge.evaluateCheckpoint(
      state.moduleId,
      moduleAttempts.values.toList(growable: false),
    );
    if (!mounted) return;
    setState(() {
      _checkpointsByModule[state.moduleId] = eval;
      if (eval.passed) {
        _completedModuleIds.add(state.moduleId);
      }
    });
    if (eval.passed) {
      final StudioDatabase? db = widget.database;
      if (db != null) {
        try {
          final List<String> sortedIds = _completedModuleIds.toList(growable: false)
            ..sort();
          await db.saveCompletedModuleIds(sortedIds);
        } catch (_) {}
      }
      if (_studyAtlas != null) {
        await _ensureStudyAtlasLoaded(force: true);
      }
    }
  }

  void _playStepMove() {
    final CompiledDemoStepDto? step = _activeStep;
    if (step == null || step.transition == null || _stepMovePlayed) return;
    setState(() {
      _stepMovePlayed = true;
    });
    _emitPresentation();
  }

  void _nextStep() {
    final CompiledCurriculumItemDto? demo = _activeDemo;
    if (demo == null || demo.steps.isEmpty) return;
    if (_stepIndex + 1 >= demo.steps.length) {
      _playStepMove();
      _stopAutoPlay();
      return;
    }
    setState(() {
      _stepIndex++;
      _stepMovePlayed = false;
    });
    _emitPresentation();
  }

  void _prevStep() {
    _stopAutoPlay();
    if (_stepMovePlayed) {
      setState(() => _stepMovePlayed = false);
      _emitPresentation();
      return;
    }
    if (_stepIndex > 0) {
      setState(() {
        _stepIndex--;
        _stepMovePlayed = false;
      });
      _emitPresentation();
    }
  }

  void _restartLesson() {
    _stopAutoPlay();
    setState(() {
      _stepIndex = 0;
      _stepMovePlayed = false;
    });
    _emitPresentation();
  }

  void _toggleAutoPlay() {
    if (_isAutoPlaying) {
      _stopAutoPlay();
      return;
    }
    final CompiledCurriculumItemDto? demo = _activeDemo;
    if (demo == null || demo.steps.isEmpty) return;

    setState(() => _isAutoPlaying = true);
    _autoPlayTimer?.cancel();
    _autoPlayTimer = Timer.periodic(const Duration(milliseconds: 900), (_) {
      if (!mounted) {
        _stopAutoPlay(notify: false);
        return;
      }
      final CompiledDemoStepDto? step = _activeStep;
      final CompiledCurriculumItemDto? activeDemo = _activeDemo;
      if (step == null || activeDemo == null) {
        _stopAutoPlay();
        return;
      }
      if (step.transition != null && !_stepMovePlayed) {
        _playStepMove();
      } else if (_stepIndex + 1 < activeDemo.steps.length) {
        _nextStep();
      } else {
        _stopAutoPlay();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final CompiledCurriculumModuleDto? module = _activeModule;
    final CompiledCurriculumItemDto? demo = _activeDemo;
    final CompiledDemoStepDto? step = _activeStep;

    return Column(
      key: const ValueKey<String>('lesson_player_panel'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                'Curriculum Lesson Player',
                style: TextStyle(
                  color: widget.theme.panelText,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (widget.isLoading || _exerciseBusy || _atlasLoading)
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (widget.loadError != null) ...<Widget>[
          Text(
            'Curriculum Load Error: ${widget.loadError}',
            style: const TextStyle(color: Color(0xFFDC2626), fontSize: 12),
          ),
          if (widget.onRetryLoad != null)
            TextButton(
              onPressed: widget.onRetryLoad,
              child: const Text('Retry'),
            ),
        ] else if (module == null)
          Text(
            widget.isLoading
                ? 'Validating curriculum modules against chess_core...'
                : 'No curriculum modules loaded.',
            style: TextStyle(color: widget.theme.panelText, fontSize: 12),
          )
        else ...<Widget>[
          _buildAcademyLearningPathCard(module),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (int i = 0; i < widget.modules.length; i++)
                if (_selectedStage == null ||
                    _selectedStage!.containsTier(widget.modules[i].tier))
                  _buildModuleSelectorPill(
                    index: i,
                    module: widget.modules[i],
                    selected: i == _selectedModuleIndex,
                    completed: _completedModuleIds.contains(
                      widget.modules[i].moduleId,
                    ),
                  ),
            ],
          ),
          const SizedBox(height: 10),
          _buildModuleMetadataCard(module),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              ChoiceChip(
                key: const ValueKey<String>('learn_mode_demo'),
                label: const Text('Guided Demo'),
                selected: _subMode == _LessonSubMode.guidedDemo,
                onSelected: (_) => _switchSubMode(_LessonSubMode.guidedDemo),
              ),
              if (module.exercises.isNotEmpty)
                ChoiceChip(
                  key: const ValueKey<String>('learn_mode_exercise'),
                  label: const Text('Practice & Checkpoint'),
                  selected: _subMode == _LessonSubMode.exercise,
                  onSelected: (_) => _switchSubMode(_LessonSubMode.exercise),
                ),
              ChoiceChip(
                key: const ValueKey<String>('learn_mode_notation'),
                label: const Text('Notation'),
                selected: _subMode == _LessonSubMode.notation,
                onSelected: (_) => _switchSubMode(_LessonSubMode.notation),
              ),
              ChoiceChip(
                key: const ValueKey<String>('learn_mode_encyclopedia'),
                label: const Text('Encyclopedia'),
                selected: _subMode == _LessonSubMode.encyclopedia,
                onSelected: (_) => _switchSubMode(_LessonSubMode.encyclopedia),
              ),
              ChoiceChip(
                key: const ValueKey<String>('learn_mode_skill_graph'),
                label: const Text('Skill Graph'),
                selected: _subMode == _LessonSubMode.skillGraph,
                onSelected: (_) => _switchSubMode(_LessonSubMode.skillGraph),
              ),
              ChoiceChip(
                key: const ValueKey<String>('learn_mode_certification'),
                label: const Text('Certificates'),
                selected: _subMode == _LessonSubMode.certification,
                onSelected: (_) => _switchSubMode(_LessonSubMode.certification),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_subMode == _LessonSubMode.exercise)
            _buildExercisePlayerCard(module)
          else if (_subMode == _LessonSubMode.certification)
            CertificationPanel(
              bridge: widget.bridge,
              theme: widget.theme,
              completedModuleIds: _completedModuleIds.toList(growable: false),
              onPresentationChanged: widget.onPresentationChanged,
              database: widget.database,
            )
          else if (_subMode == _LessonSubMode.notation)
            NotationExplorerView(
              entries:
                  _studyAtlas?.notationSymbols ??
                  const <NotationSymbolEntryDto>[],
              theme: widget.theme,
              onPresentationChanged: widget.onPresentationChanged,
            )
          else if (_subMode == _LessonSubMode.encyclopedia)
            EncyclopediaExplorerView(
              entries:
                  _studyAtlas?.encyclopedia ??
                  const <EncyclopediaEntryDto>[],
              theme: widget.theme,
              onPresentationChanged: widget.onPresentationChanged,
              onOpenModule: _openModuleById,
            )
          else if (_subMode == _LessonSubMode.skillGraph)
            ConceptDagView(
              dag: _studyAtlas?.conceptDag,
              theme: widget.theme,
              onOpenModule: _openModuleById,
            )
          else if (demo != null && step != null)
            _buildStepPlayerCard(demo, step)
          else
            Text(
              'Selected item has no guided demo steps.',
              style: TextStyle(color: widget.theme.panelText, fontSize: 12),
            ),
        ],
      ],
    );
  }

  Widget _buildAcademyLearningPathCard(CompiledCurriculumModuleDto activeModule) {
    final AcademyStage activeStage =
        _selectedStage ?? AcademyStage.forTier(activeModule.tier);
    final int totalModules = widget.modules.length;
    final int completedCount = widget.modules
        .where(
          (CompiledCurriculumModuleDto m) =>
              _completedModuleIds.contains(m.moduleId),
        )
        .length;
    final double progress =
        totalModules == 0 ? 0.0 : completedCount / totalModules;

    return Container(
      key: const ValueKey<String>('academy_learning_path_card'),
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: widget.theme.workspaceBackground.withValues(alpha: 0.34),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: widget.theme.previewBorder.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                Icons.route_rounded,
                size: 16,
                color: widget.theme.previewBorder,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Beginner -> GM Academy Path ($completedCount/$totalModules mastered)',
                  style: TextStyle(
                    color: widget.theme.panelText,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton.icon(
                key: const ValueKey<String>('academy_continue_button'),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: _continueNextRecommendedModule,
                icon: const Icon(Icons.play_arrow_rounded, size: 15),
                label: const Text('Continue', style: TextStyle(fontSize: 11)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 5,
              backgroundColor:
                  widget.theme.panelText.withValues(alpha: 0.12),
              valueColor: AlwaysStoppedAnimation<Color>(
                widget.theme.previewBorder,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              ChoiceChip(
                key: const ValueKey<String>('academy_stage_all'),
                label: Text(
                  'All ($totalModules)',
                  style: const TextStyle(fontSize: 11),
                ),
                selected: _selectedStage == null,
                onSelected: (_) => _selectStage(null),
              ),
              for (final AcademyStage stage in AcademyStage.values)
                ChoiceChip(
                  key: ValueKey<String>('academy_stage_${stage.id}'),
                  label: Text(
                    '${stage.stageNumber}. ${stage.shortLabel}',
                    style: const TextStyle(fontSize: 11),
                  ),
                  selected: _selectedStage == stage,
                  onSelected: (_) => _selectStage(stage),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${activeStage.title} (${activeStage.tierRangeLabel}): ${activeStage.summary}',
            style: TextStyle(
              color: widget.theme.panelText.withValues(alpha: 0.85),
              fontSize: 11.5,
            ),
          ),
          if (widget.onOpenRecommendedGmGame != null ||
              widget.onOpenAdaptiveDrills != null ||
              widget.onLaunchSimulation != null) ...<Widget>[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                if (widget.onLaunchSimulation != null)
                  ActionChip(
                    key: const ValueKey<String>('academy_open_sim_button'),
                    avatar: const Icon(Icons.sports_esports_outlined, size: 14),
                    label: Text(
                      'Simulate: ${activeStage.simulationTitle}',
                      style: const TextStyle(fontSize: 11),
                    ),
                    onPressed: () => widget.onLaunchSimulation!(
                      activeStage.simulationFen,
                      activeStage.simulationTitle,
                    ),
                  ),
                if (widget.onOpenRecommendedGmGame != null)
                  ActionChip(
                    key: const ValueKey<String>('academy_open_gm_button'),
                    avatar: const Icon(Icons.menu_book_outlined, size: 14),
                    label: Text(
                      'GM Classic: ${activeStage.recommendedGmLabel.split('(').first.trim()}',
                      style: const TextStyle(fontSize: 11),
                    ),
                    onPressed: () => widget.onOpenRecommendedGmGame!(
                      activeStage.recommendedGmGameId,
                    ),
                  ),
                if (widget.onOpenAdaptiveDrills != null)
                  ActionChip(
                    key: const ValueKey<String>('academy_open_drills_button'),
                    avatar: const Icon(Icons.insights_outlined, size: 14),
                    label: const Text(
                      'Practice FSRS Puzzles',
                      style: TextStyle(fontSize: 11),
                    ),
                    onPressed: widget.onOpenAdaptiveDrills!,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildModuleSelectorPill({
    required int index,
    required CompiledCurriculumModuleDto module,
    required bool selected,
    required bool completed,
  }) {
    final Color borderColor = selected
        ? widget.theme.previewBorder
        : widget.theme.panelText.withValues(alpha: 0.22);
    final Color fillColor = selected
        ? widget.theme.previewBorder.withValues(alpha: 0.2)
        : widget.theme.workspaceBackground.withValues(alpha: 0.32);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: ValueKey<String>('learn_module_${module.moduleId}'),
        borderRadius: BorderRadius.circular(8),
        onTap: () => _selectModule(index),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: fillColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: borderColor,
              width: selected ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (completed) ...<Widget>[
                const Icon(
                  Icons.check_circle,
                  size: 14,
                  color: Color(0xFF16A34A),
                ),
                const SizedBox(width: 5),
              ] else if (selected) ...<Widget>[
                Icon(
                  Icons.check_rounded,
                  size: 14,
                  color: widget.theme.previewBorder,
                ),
                const SizedBox(width: 5),
              ],
              Flexible(
                child: Text(
                  'T${module.tier}: ${module.title}',
                  softWrap: true,
                  style: TextStyle(
                    color: widget.theme.panelText,
                    fontSize: 11.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModuleMetadataCard(CompiledCurriculumModuleDto module) {
    final String prereqs = module.prerequisites.isEmpty
        ? 'None'
        : module.prerequisites.join(', ');
    final AcademyStage stage = AcademyStage.forTier(module.tier);
    return Container(
      key: const ValueKey<String>('learn_module_metadata_card'),
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: widget.theme.workspaceBackground.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: widget.theme.previewBorder.withValues(alpha: 0.24),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Stage ${stage.stageNumber} · Tier ${module.tier} · ~${module.estimatedMinutes} min study',
            style: TextStyle(
              color: widget.theme.panelText,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Prerequisites: $prereqs',
            style: TextStyle(
              color: widget.theme.panelText.withValues(alpha: 0.8),
              fontSize: 11.5,
            ),
          ),
          if (module.concepts.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: <Widget>[
                for (final String concept in module.concepts)
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(concept, style: const TextStyle(fontSize: 10.5)),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStepPlayerCard(
    CompiledCurriculumItemDto demo,
    CompiledDemoStepDto step,
  ) {
    final bool canPrev = _stepIndex > 0 || _stepMovePlayed;
    final bool canPlayMove = step.transition != null && !_stepMovePlayed;
    final bool canNext =
        (_stepIndex + 1 < demo.steps.length) || canPlayMove;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: widget.theme.workspaceBackground.withValues(alpha: 0.34),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: widget.theme.previewBorder.withValues(alpha: 0.32),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Container(
                key: const ValueKey<String>('learn_honesty_badge'),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0x334F46E5),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0x994F46E5)),
                ),
                child: Text(
                  step.annotationSource == 'instructional_illustration'
                      ? 'Instructional Illustration'
                      : step.annotationSource,
                  style: TextStyle(
                    color: widget.theme.panelText,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                'Step ${_stepIndex + 1} / ${demo.steps.length}',
                key: const ValueKey<String>('learn_step_counter'),
                style: TextStyle(
                  color: widget.theme.panelText,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (step.autoPlaySan != null)
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    'Move: ${step.autoPlaySan!}',
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            step.explanation,
            key: const ValueKey<String>('learn_step_explanation'),
            style: TextStyle(
              color: widget.theme.panelText,
              fontSize: 13,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              OutlinedButton.icon(
                key: const ValueKey<String>('learn_prev_step_button'),
                onPressed: canPrev ? _prevStep : null,
                icon: const Icon(Icons.chevron_left_rounded, size: 18),
                label: const Text('Prev'),
              ),
              FilledButton.tonalIcon(
                key: const ValueKey<String>('learn_play_move_button'),
                onPressed: canPlayMove ? _playStepMove : null,
                icon: const Icon(Icons.play_for_work_rounded, size: 17),
                label: Text(_stepMovePlayed ? 'Played' : 'Play Move'),
              ),
              FilledButton.icon(
                key: const ValueKey<String>('learn_next_step_button'),
                onPressed: canNext ? _nextStep : null,
                icon: const Icon(Icons.chevron_right_rounded, size: 18),
                label: const Text('Next'),
              ),
              IconButton(
                key: const ValueKey<String>('learn_autoplay_button'),
                tooltip: _isAutoPlaying ? 'Stop Auto-Play' : 'Auto-Play Lesson',
                onPressed: _toggleAutoPlay,
                icon: Icon(
                  _isAutoPlaying
                      ? Icons.pause_circle_outline_rounded
                      : Icons.play_circle_outline_rounded,
                ),
              ),
              IconButton(
                key: const ValueKey<String>('learn_restart_button'),
                tooltip: 'Restart Lesson',
                onPressed: _restartLesson,
                icon: const Icon(Icons.restart_alt_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildExercisePlayerCard(CompiledCurriculumModuleDto module) {
    final ExerciseStateDto? ex = _activeExercise;
    final CheckpointEvaluationDto? checkpoint =
        _checkpointsByModule[module.moduleId];
    final List<CompiledCurriculumItemDto> list = module.exercises;

    return Container(
      key: const ValueKey<String>('learn_exercise_card'),
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: widget.theme.workspaceBackground.withValues(alpha: 0.34),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: widget.theme.previewBorder.withValues(alpha: 0.32),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Trainer Mode Filter:',
            style: TextStyle(
              color: widget.theme.panelText.withValues(alpha: 0.78),
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: <Widget>[
              ChoiceChip(
                key: const ValueKey<String>('trainer_filter_all'),
                label: const Text('Module Drills', style: TextStyle(fontSize: 11)),
                selected: _trainerFilter == _TrainerFilter.all,
                onSelected: (_) => setState(() => _trainerFilter = _TrainerFilter.all),
              ),
              ChoiceChip(
                key: const ValueKey<String>('trainer_filter_pawn_break'),
                label: const Text('Pawn Breaks', style: TextStyle(fontSize: 11)),
                selected: _trainerFilter == _TrainerFilter.pawnBreaks,
                onSelected: (_) =>
                    setState(() => _trainerFilter = _TrainerFilter.pawnBreaks),
              ),
              ChoiceChip(
                key: const ValueKey<String>('trainer_filter_quiet_move'),
                label: const Text('Quiet Moves', style: TextStyle(fontSize: 11)),
                selected: _trainerFilter == _TrainerFilter.quietMoves,
                onSelected: (_) =>
                    setState(() => _trainerFilter = _TrainerFilter.quietMoves),
              ),
              ChoiceChip(
                key: const ValueKey<String>('trainer_filter_forced_move'),
                label: const Text('Forced Moves', style: TextStyle(fontSize: 11)),
                selected: _trainerFilter == _TrainerFilter.forcedMoves,
                onSelected: (_) =>
                    setState(() => _trainerFilter = _TrainerFilter.forcedMoves),
              ),
              ChoiceChip(
                key: const ValueKey<String>('trainer_filter_combinations'),
                label: const Text('Combinations', style: TextStyle(fontSize: 11)),
                selected: _trainerFilter == _TrainerFilter.combinations,
                onSelected: (_) =>
                    setState(() => _trainerFilter = _TrainerFilter.combinations),
              ),
              ChoiceChip(
                key: const ValueKey<String>('trainer_filter_defense'),
                label: const Text('Defense', style: TextStyle(fontSize: 11)),
                selected: _trainerFilter == _TrainerFilter.defense,
                onSelected: (_) =>
                    setState(() => _trainerFilter = _TrainerFilter.defense),
              ),
            ],
          ),
          if (_trainerFilter != _TrainerFilter.all) ...<Widget>[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: <Widget>[
                for (int mIdx = 0; mIdx < widget.modules.length; mIdx++)
                  for (int eIdx = 0;
                      eIdx < widget.modules[mIdx].exercises.length;
                      eIdx++)
                    if (_matchesTrainerFilter(
                      widget.modules[mIdx].exercises[eIdx].kind,
                    ))
                      ActionChip(
                        key: ValueKey<String>(
                          'trainer_jump_${widget.modules[mIdx].exercises[eIdx].id}',
                        ),
                        label: Text(
                          'T${widget.modules[mIdx].tier}: ${widget.modules[mIdx].exercises[eIdx].id}',
                          style: const TextStyle(fontSize: 10.5),
                        ),
                        onPressed: () => _openTrainerDrill(mIdx, eIdx),
                      ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          if (list.length > 1) ...<Widget>[
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: <Widget>[
                for (int i = 0; i < list.length; i++)
                  ChoiceChip(
                    key: ValueKey<String>('learn_exercise_item_${list[i].id}'),
                    label: Text('Exercise ${i + 1}'),
                    selected: i == _selectedExerciseIndex,
                    onSelected: (_) {
                      setState(() => _selectedExerciseIndex = i);
                      _startActiveExercise();
                    },
                  ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          if (ex == null)
            Text(
              'Starting interactive exercise...',
              style: TextStyle(color: widget.theme.panelText, fontSize: 12),
            )
          else ...<Widget>[
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: <Widget>[
                Chip(
                  key: const ValueKey<String>('learn_trainer_kind_chip'),
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    _trainerModeLabel(ex.kind),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    'Goal: ${ex.goal ?? ex.kind}',
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
                Chip(
                  key: const ValueKey<String>('learn_exercise_accuracy_chip'),
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    'Accuracy: ${ex.accuracyPct}%',
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              key: const ValueKey<String>('learn_exercise_feedback'),
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: ex.completed
                    ? const Color(0x2810B981)
                    : (ex.lastDiagnosis != null
                          ? const Color(0x28DC2626)
                          : widget.theme.workspaceBackground
                              .withValues(alpha: 0.25)),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: ex.completed
                      ? const Color(0xFF10B981)
                      : (ex.lastDiagnosis != null
                            ? const Color(0xFFDC2626)
                            : widget.theme.previewBorder
                                .withValues(alpha: 0.2)),
                ),
              ),
              child: Text(
                ex.lastFeedback ?? 'Play the strongest move on the board.',
                style: TextStyle(
                  color: widget.theme.panelText,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                OutlinedButton.icon(
                  key: const ValueKey<String>('learn_hint_button'),
                  onPressed: ex.completed ||
                          ex.hintsRevealed.length >= ex.totalHintsAvailable
                      ? null
                      : _requestHint,
                  icon: const Icon(Icons.lightbulb_outline_rounded, size: 17),
                  label: Text(
                    'Hint (${ex.hintsRevealed.length}/${ex.totalHintsAvailable})',
                  ),
                ),
                OutlinedButton.icon(
                  key: const ValueKey<String>('learn_retry_exercise_button'),
                  onPressed: _startActiveExercise,
                  icon: const Icon(Icons.refresh_rounded, size: 17),
                  label: const Text('Retry'),
                ),
              ],
            ),
            if (ex.hintsRevealed.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              for (final HintSpecDto h in ex.hintsRevealed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    'Hint ${h.level}: ${h.text}',
                    key: ValueKey<String>('learn_revealed_hint_${h.level}'),
                    style: TextStyle(
                      color: widget.theme.panelText.withValues(alpha: 0.88),
                      fontSize: 12,
                    ),
                  ),
                ),
            ],
            if (checkpoint != null) ...<Widget>[
              const SizedBox(height: 10),
              Container(
                key: const ValueKey<String>('learn_checkpoint_banner'),
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: checkpoint.passed
                      ? const Color(0x330D9488)
                      : const Color(0x33D97706),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: checkpoint.passed
                        ? const Color(0xFF0D9488)
                        : const Color(0xFFD97706),
                  ),
                ),
                child: Text(
                  checkpoint.summary,
                  style: TextStyle(
                    color: widget.theme.panelText,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
