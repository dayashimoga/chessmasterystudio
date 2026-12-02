import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../adaptive/adaptive_analytics_panel.dart';
import '../adaptive/adaptive_training_controller.dart';
import '../analysis/analysis_panel_widget.dart';
import '../analysis/eval_bar_widget.dart';
import '../analysis/position_editor_sheet.dart';
import '../analysis/variation_tree_panel.dart';
import '../analysis/xray_models.dart';
import '../analysis/xray_panel_widget.dart';
import '../audio/board_sound_service.dart';
import '../board/board_animation_state.dart';
import '../board/board_arrows.dart';
import '../board/board_heatmap.dart';
import '../board/board_theme.dart';
import '../board/chess_board_widget.dart';
import '../board/theme_studio_panel.dart';
import '../bridge/bridge_models.dart';
import '../bridge/studio_bridge.dart';
import '../coach/coach_adapter.dart';
import '../coach/coach_panel_widget.dart';
import '../coach/llm_coach_adapter.dart';
import '../curriculum/curriculum_models.dart';
import '../curriculum/lesson_player_widget.dart';
import '../engine/engine_controller.dart';
import '../engine/engine_service.dart';
import '../labs/visualization_labs_controller.dart';
import '../labs/visualization_labs_panel.dart';
import '../openings/master_games_controller.dart';
import '../openings/master_games_models.dart';
import '../openings/master_games_panel.dart';
import '../openings/opening_repertoire_controller.dart';
import '../openings/opening_repertoire_panel.dart';
import '../openings/prep_notebook_controller.dart';
import '../openings/prep_notebook_panel.dart';
import '../performance/frame_budget_monitor.dart';
import '../performance/performance_3d_panel.dart';
import '../play/play_mode_controller.dart';
import '../play/play_models.dart';
import '../play/play_panel_widget.dart';
import '../review/post_game_review_controller.dart';
import '../review/post_game_review_panel.dart';
import '../state/game_session_controller.dart';
import '../storage/storage_sync_controller.dart';
import '../storage/storage_sync_panel.dart';

/// Responsive viewport classes aligned with UI_UX_GUIDELINES.md.
enum StudioBreakpoint {
  mobile,
  tablet,
  desktop;

  static StudioBreakpoint fromWidth(double width) {
    if (width < 600) {
      return StudioBreakpoint.mobile;
    }
    if (width < 900) {
      return StudioBreakpoint.tablet;
    }
    return StudioBreakpoint.desktop;
  }
}

enum _StudioPanelTab { controls, analysis, xray, coach, play, tree, learn }

/// Primary Chess Mastery Studio shell (Subphase 3.2).
///
/// Hosts the interactive vector [ChessBoardView], live [EvalBarWidget],
/// [AnalysisPanelWidget] (Multi-PV lines, configurable arrows, null-move threat),
/// legal [PositionEditorDialog], Visual Clarity Mode (`V`), and responsive layouts.
class StudioShell extends StatefulWidget {
  const StudioShell({
    super.key,
    this.bridge,
    this.controller,
    this.soundService,
    this.engineController,
    this.coachRegistry,
    this.playController,
    this.reviewController,
    this.labsController,
    this.repertoireController,
    this.masterGamesController,
    this.prepNotebookController,
    this.adaptiveController,
    this.storageController,
    this.llmTransport,
    this.initialSnapshot,
    this.initialTheme = BoardThemePreset.classic,
    this.initialPieceStyle = VectorPieceStyle.classicStaunton,
    this.initialCoordinateMode = CoordinateDisplayMode.insideCorners,
    this.initialAnimationSpeed = AnimationSpeedPreset.normal,
    this.initialVisualClarity = false,
  });

  final StudioBridge? bridge;
  final GameSessionController? controller;
  final BoardSoundService? soundService;
  final EngineController? engineController;
  final CoachAdapterRegistry? coachRegistry;
  final PlayModeController? playController;
  final PostGameReviewController? reviewController;
  final VisualizationLabsController? labsController;
  final OpeningRepertoireController? repertoireController;
  final MasterGamesController? masterGamesController;
  final PrepNotebookController? prepNotebookController;
  final AdaptiveTrainingController? adaptiveController;
  final StorageSyncController? storageController;
  final LlmJsonTransport? llmTransport;
  final BoardSnapshotDto? initialSnapshot;

  final BoardThemePreset initialTheme;
  final VectorPieceStyle initialPieceStyle;
  final CoordinateDisplayMode initialCoordinateMode;
  final AnimationSpeedPreset initialAnimationSpeed;
  final bool initialVisualClarity;

  @override
  State<StudioShell> createState() => _StudioShellState();
}

class _StudioShellState extends State<StudioShell> {
  GameSessionController? _ownedController;
  StudioBridge? _ownedBridge;
  BoardSoundService? _ownedSoundService;
  EngineController? _ownedEngineController;
  CoachAdapterRegistry? _ownedCoachRegistry;
  PlayModeController? _ownedPlayController;
  PostGameReviewController? _ownedReviewController;
  VisualizationLabsController? _ownedLabsController;
  OpeningRepertoireController? _ownedRepertoireController;
  MasterGamesController? _ownedMasterGamesController;
  PrepNotebookController? _ownedPrepNotebookController;
  AdaptiveTrainingController? _ownedAdaptiveController;
  StorageSyncController? _ownedStorageController;
  FrameBudgetMonitor? _ownedFrameMonitor;
  bool _showingPostGameReview = false;
  bool _showingVisualizationLabs = false;
  bool _showingOpeningRepertoire = false;
  bool _showingMasterGames = false;
  bool _showingPrepNotebook = false;
  bool _showingAdaptiveDashboard = false;
  bool _showingStorageSync = false;
  bool _showingThemeStudio = false;
  bool _showingPerformance3d = false;
  StudioBoardTheme? _customThemeOverride;
  bool _blindfoldHidePieces = false;
  bool _perspective3dMode = false;

  bool get _hasOverlayOpen =>
      _showingPostGameReview ||
      _showingVisualizationLabs ||
      _showingOpeningRepertoire ||
      _showingMasterGames ||
      _showingPrepNotebook ||
      _showingAdaptiveDashboard ||
      _showingStorageSync ||
      _showingThemeStudio ||
      _showingPerformance3d;

  void _clearOverlays() {
    _showingPostGameReview = false;
    _showingVisualizationLabs = false;
    _showingOpeningRepertoire = false;
    _showingMasterGames = false;
    _showingPrepNotebook = false;
    _showingAdaptiveDashboard = false;
    _showingStorageSync = false;
    _showingThemeStudio = false;
    _showingPerformance3d = false;
  }

  final FocusNode _boardFocusNode = FocusNode(debugLabel: 'chess_board_focus');
  final FocusNode _quickMoveFocusNode = FocusNode(
    debugLabel: 'quick_move_input_focus',
  );
  final TextEditingController _quickMoveController = TextEditingController();

  late BoardThemePreset _selectedThemePreset;
  late VectorPieceStyle _pieceStyle;
  late CoordinateDisplayMode _coordinateMode;
  late AnimationSpeedPreset _animationSpeed;
  late bool _visualClarityMode;
  _StudioPanelTab _activeTab = _StudioPanelTab.controls;
  bool _flipped = false;
  bool _loading = false;
  String? _loadError;
  String? _actionFeedback;
  int? _lastSoundEpoch;
  HeatmapMode _heatmapMode = HeatmapMode.none;
  PositionXRayReportDto? _xrayReport;
  Set<String> _highlightedSquares = const <String>{};
  bool _xrayLoading = false;
  String? _lastXrayFen;
  Timer? _replayTimer;
  bool _isReplaying = false;
  ReplayPacePreset _replayPace = ReplayPacePreset.slowMotion;
  bool _isPeekingBefore = false;
  String? _pinnedBeforeFen;
  String? _pinnedBeforeLabel;
  BoardSnapshotDto? _beforeSnapshot;
  PositionXRayReportDto? _beforeXray;
  String? _lastBeforeFen;
  List<CompiledCurriculumModuleDto> _curriculumModules =
      const <CompiledCurriculumModuleDto>[];
  bool _curriculumLoading = false;
  String? _curriculumError;
  LessonBoardPresentation? _lessonPresentation;

  GameSessionController? get _activeController =>
      widget.controller ?? _ownedController;

  StudioBridge? get _activeBridge =>
      widget.bridge ?? widget.controller?.bridge ?? _ownedBridge;

  BoardSoundService get _soundService =>
      widget.soundService ?? (_ownedSoundService ??= BoardSoundService());

  EngineController get _engineController =>
      widget.engineController ??
      (_ownedEngineController ??= EngineController(
        service: createEngineService(),
        studioBridge: _activeBridge,
      ));

  StudioBridge _resolveBridge() =>
      _activeBridge ?? (_ownedBridge ??= createStudioBridge());

  CoachAdapterRegistry get _coachRegistry =>
      widget.coachRegistry ??
      (_ownedCoachRegistry ??= CoachAdapterRegistry(
        adapters: <CoachAdapter>[
          OfflineEngineGroundedCoach(bridge: _resolveBridge()),
        ],
      ));

  PlayModeController? get _playController {
    if (widget.playController != null) {
      return widget.playController;
    }
    final GameSessionController? ctrl = _activeController;
    if (ctrl == null) {
      return null;
    }
    return _ownedPlayController ??= PlayModeController(
      bridge: _resolveBridge(),
      sessionController: ctrl,
      engineController: _engineController,
    );
  }

  PostGameReviewController? _ensureReviewController() {
    if (widget.reviewController != null) {
      return widget.reviewController;
    }
    final GameSessionController? ctrl = _activeController;
    if (ctrl == null) {
      return null;
    }
    return _ownedReviewController ??= PostGameReviewController(
      sessionController: ctrl,
      engineController: _engineController,
    );
  }

  void _openPostGameReview() {
    final PostGameReviewController? rev = _ensureReviewController();
    if (rev == null) return;
    setState(() {
      _clearOverlays();
      _showingPostGameReview = true;
    });
    if (!rev.isAnalyzing) {
      unawaited(rev.runReview());
    }
  }

  VisualizationLabsController _ensureLabsController() {
    if (widget.labsController != null) {
      return widget.labsController!;
    }
    return _ownedLabsController ??= VisualizationLabsController(
      bridge: _resolveBridge(),
    )..addListener(_onServiceChanged);
  }

  void _openVisualizationLabs() {
    final VisualizationLabsController labs = _ensureLabsController();
    setState(() {
      _clearOverlays();
      _showingVisualizationLabs = true;
    });
    unawaited(labs.ensureLoaded());
  }

  OpeningRepertoireController _ensureRepertoireController() {
    if (widget.repertoireController != null) {
      return widget.repertoireController!;
    }
    return _ownedRepertoireController ??= OpeningRepertoireController(
      bridge: _resolveBridge(),
    )..addListener(_onServiceChanged);
  }

  void _openOpeningRepertoire() {
    final OpeningRepertoireController rep = _ensureRepertoireController();
    setState(() {
      _clearOverlays();
      _showingOpeningRepertoire = true;
    });
    unawaited(rep.ensureLoaded());
  }

  MasterGamesController _ensureMasterGamesController() {
    if (widget.masterGamesController != null) {
      return widget.masterGamesController!;
    }
    return _ownedMasterGamesController ??= MasterGamesController(
      bridge: _resolveBridge(),
      sessionController: _activeController,
    )..addListener(_onServiceChanged);
  }

  void _openMasterGames() {
    final MasterGamesController mg = _ensureMasterGamesController();
    setState(() {
      _clearOverlays();
      _showingMasterGames = true;
    });
    unawaited(mg.ensureLoaded());
  }

  PrepNotebookController _ensurePrepNotebookController() {
    if (widget.prepNotebookController != null) {
      return widget.prepNotebookController!;
    }
    return _ownedPrepNotebookController ??= PrepNotebookController(
      bridge: _resolveBridge(),
      sessionController: _activeController,
    )..addListener(_onServiceChanged);
  }

  void _openPrepNotebook() {
    final PrepNotebookController prep = _ensurePrepNotebookController();
    setState(() {
      _clearOverlays();
      _showingPrepNotebook = true;
    });
    unawaited(prep.ensureSampleLoaded());
  }

  AdaptiveTrainingController _ensureAdaptiveController() {
    if (widget.adaptiveController != null) {
      return widget.adaptiveController!;
    }
    return _ownedAdaptiveController ??= AdaptiveTrainingController(
      bridge: _resolveBridge(),
      sessionController: _activeController,
    )..addListener(_onServiceChanged);
  }

  void _openAdaptiveDashboard() {
    final AdaptiveTrainingController adaptive = _ensureAdaptiveController();
    setState(() {
      _clearOverlays();
      _showingAdaptiveDashboard = true;
    });
    unawaited(adaptive.ensureInitialized());
  }

  StorageSyncController _ensureStorageController() {
    if (widget.storageController != null) {
      return widget.storageController!;
    }
    return _ownedStorageController ??= StorageSyncController(
      bridge: _resolveBridge(),
    )..addListener(_onServiceChanged);
  }

  void _openStorageSync() {
    final StorageSyncController storage = _ensureStorageController();
    setState(() {
      _clearOverlays();
      _showingStorageSync = true;
    });
    unawaited(storage.refreshDiagnostics());
  }

  void _openThemeStudio() {
    setState(() {
      _clearOverlays();
      _showingThemeStudio = true;
    });
  }

  FrameBudgetMonitor _ensureFrameMonitor() {
    return _ownedFrameMonitor ??= FrameBudgetMonitor()..attachToScheduler();
  }

  void _openPerformance3d() {
    _ensureFrameMonitor();
    setState(() {
      _clearOverlays();
      _showingPerformance3d = true;
    });
  }

  @override
  void initState() {
    super.initState();
    _selectedThemePreset = widget.initialTheme;
    _pieceStyle = widget.initialPieceStyle;
    _coordinateMode = widget.initialCoordinateMode;
    _animationSpeed = widget.initialAnimationSpeed;
    _visualClarityMode = widget.initialVisualClarity;
    _ownedSoundService ??= widget.soundService == null
        ? BoardSoundService()
        : null;
    _soundService.addListener(_onServiceChanged);
    widget.engineController?.addListener(_onServiceChanged);
    widget.playController?.addListener(_onServiceChanged);
    widget.labsController?.addListener(_onServiceChanged);
    widget.repertoireController?.addListener(_onServiceChanged);
    widget.masterGamesController?.addListener(_onServiceChanged);
    widget.prepNotebookController?.addListener(_onServiceChanged);
    widget.adaptiveController?.addListener(_onServiceChanged);
    widget.storageController?.addListener(_onServiceChanged);
    _initSession();
  }

  Future<void> _initSession() async {
    if (widget.initialSnapshot != null) {
      await _refreshXrayForSnapshot();
      await _refreshComparisonForSnapshot();
      return;
    }
    if (widget.controller != null) {
      widget.controller!.addListener(_onControllerChanged);
      _lastSoundEpoch = widget.controller!.lastTransition?.epoch;
      if (!widget.controller!.isInitialized) {
        setState(() {
          _loading = true;
          _loadError = null;
        });
        try {
          await widget.controller!.initialize();
        } catch (error) {
          if (mounted) {
            setState(() {
              _loadError = error.toString();
            });
          }
        } finally {
          if (mounted) {
            setState(() {
              _loading = false;
            });
          }
        }
      }
      _scheduleEngineForCurrentSnapshot();
      await _refreshXrayForSnapshot();
      await _refreshComparisonForSnapshot();
      return;
    }

    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final StudioBridge bridge = widget.bridge ?? (_ownedBridge ??= createStudioBridge());
      final GameSessionController controller = GameSessionController(
        bridge: bridge,
      );
      _ownedController = controller;
      controller.addListener(_onControllerChanged);
      if (widget.engineController == null && _ownedEngineController == null) {
        _ownedEngineController = EngineController(
          service: createEngineService(),
          studioBridge: bridge,
        )..addListener(_onServiceChanged);
      }
      await controller.initialize();
      _scheduleEngineForCurrentSnapshot();
      await _refreshXrayForSnapshot();
      await _refreshComparisonForSnapshot();
    } catch (error) {
      if (mounted) {
        setState(() {
          _loadError = error.toString();
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  void _onControllerChanged() {
    final GameSessionController? ctrl = _activeController;
    final CommittedTransitionDto? tr = (ctrl?.preview.isActive ?? false)
        ? ctrl?.preview.lastTransition
        : ctrl?.lastTransition;
    if (tr == null) {
      _lastSoundEpoch = null;
    } else if (tr.epoch != _lastSoundEpoch) {
      _lastSoundEpoch = tr.epoch;
      _soundService.playTransition(tr);
    }
    _scheduleEngineForCurrentSnapshot();
    _refreshXrayForSnapshot();
    _refreshComparisonForSnapshot();
    if (mounted) {
      setState(() {});
    }
  }

  (String?, String) _resolveBeforeTarget() {
    if (_pinnedBeforeFen != null) {
      return (_pinnedBeforeFen, _pinnedBeforeLabel ?? 'Pinned');
    }
    final GameSessionController? ctrl = _activeController;
    if (ctrl == null) return (null, 'None');
    if (ctrl.preview.isActive) {
      final VariationTreeDto? tree = ctrl.variationTree;
      final VariationNodeDto? anchor = tree?.byId()[tree.currentNodeId];
      return (
        ctrl.preview.baseSnapshot?.fen,
        anchor?.san ?? 'Anchor',
      );
    }
    final VariationTreeDto? tree = ctrl.variationTree;
    if (tree == null) return (null, 'None');
    final Map<int, VariationNodeDto> byId = tree.byId();
    final VariationNodeDto? current = byId[tree.currentNodeId];
    final int? parentId = current?.parentId;
    if (parentId == null) return (null, 'Start');
    final VariationNodeDto? parent = byId[parentId];
    return (parent?.fen, parent?.san ?? 'Start');
  }

  String _resolveAfterLabel() {
    final GameSessionController? ctrl = _activeController;
    if (ctrl == null) return 'Current';
    if (ctrl.preview.isActive) {
      return ctrl.preview.transitions.isEmpty
          ? 'What-If (0 plies)'
          : 'What-If (${ctrl.preview.transitions.last.san})';
    }
    final VariationTreeDto? tree = ctrl.variationTree;
    if (tree == null) return 'Current';
    final VariationNodeDto? current = tree.byId()[tree.currentNodeId];
    return current?.san ?? 'Start';
  }

  Future<void> _refreshComparisonForSnapshot() async {
    final StudioBridge? bridge = _activeBridge;
    final (String? beforeFen, String _) = _resolveBeforeTarget();
    if (bridge == null || beforeFen == null) {
      if (mounted &&
          (_beforeSnapshot != null ||
              _beforeXray != null ||
              _isPeekingBefore ||
              _lastBeforeFen != null)) {
        setState(() {
          _beforeSnapshot = null;
          _beforeXray = null;
          _isPeekingBefore = false;
          _lastBeforeFen = null;
        });
      }
      return;
    }
    if (_lastBeforeFen == beforeFen &&
        _beforeSnapshot != null &&
        _beforeXray != null) {
      return;
    }
    try {
      final BoardSnapshotDto snap = await bridge.validatePositionFen(beforeFen);
      final PositionXRayReportDto report =
          await bridge.analyzePosition(beforeFen);
      if (!mounted) return;
      final (String? latestBeforeFen, String _) = _resolveBeforeTarget();
      if (latestBeforeFen != beforeFen) return;
      setState(() {
        _beforeSnapshot = snap;
        _beforeXray = report;
        _lastBeforeFen = beforeFen;
      });
    } catch (_) {}
  }

  void _stopReplay({bool notify = true}) {
    _replayTimer?.cancel();
    _replayTimer = null;
    if (_isReplaying && notify && mounted) {
      setState(() {
        _isReplaying = false;
      });
    } else {
      _isReplaying = false;
    }
  }

  void _toggleReplay() {
    if (_isReplaying) {
      _stopReplay();
      return;
    }
    final GameSessionController? ctrl = _activeController;
    if (ctrl == null || !ctrl.isInitialized || ctrl.preview.isActive) return;

    setState(() {
      _isReplaying = true;
      _isPeekingBefore = false;
      _actionFeedback = null;
    });
    _replayTimer?.cancel();
    _replayTimer = Timer.periodic(_replayPace.interval, (_) async {
      if (!mounted) {
        _stopReplay();
        return;
      }
      final GameSessionController? active = _activeController;
      final VariationTreeDto? tree = active?.variationTree;
      if (active == null || tree == null || active.preview.isActive) {
        _stopReplay();
        return;
      }
      final VariationNodeDto? current = tree.byId()[tree.currentNodeId];
      if (current == null || current.childrenIds.isEmpty) {
        _stopReplay();
        return;
      }
      if (active.isBusy) return;
      try {
        await active.redo(childIndex: 0);
      } catch (_) {
        _stopReplay();
      }
    });
  }

  Future<void> _replayFromStart() async {
    _stopReplay();
    final GameSessionController? ctrl = _activeController;
    final VariationTreeDto? tree = ctrl?.variationTree;
    if (ctrl == null || tree == null || ctrl.preview.isActive) return;
    try {
      if (tree.currentNodeId != tree.rootId) {
        await ctrl.jumpToNode(tree.rootId);
      }
      if (mounted) {
        _toggleReplay();
      }
    } on BridgeException catch (e) {
      if (mounted) {
        setState(() => _actionFeedback = e.message);
      }
    }
  }

  void _onReplayPaceChanged(ReplayPacePreset pace) {
    final bool wasReplaying = _isReplaying;
    setState(() {
      _replayPace = pace;
    });
    if (wasReplaying) {
      _stopReplay();
      _toggleReplay();
    }
  }

  void _pinBeforeCurrent() {
    final BoardSnapshotDto? snap = _snapshot;
    if (snap == null) return;
    setState(() {
      _pinnedBeforeFen = snap.fen;
      _pinnedBeforeLabel = _resolveAfterLabel();
      _lastBeforeFen = null;
    });
    _refreshComparisonForSnapshot();
  }

  Future<void> _ensureCurriculumLoaded({bool force = false}) async {
    final StudioBridge? bridge = _activeBridge;
    if (bridge == null) return;
    if (!force && (_curriculumModules.isNotEmpty || _curriculumLoading)) return;
    setState(() {
      _curriculumLoading = true;
      _curriculumError = null;
    });
    try {
      final List<CompiledCurriculumModuleDto> loaded =
          await bridge.listBuiltinCurriculum();
      if (!mounted) return;
      setState(() {
        _curriculumModules = loaded;
        _curriculumLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _curriculumError = error.toString();
        _curriculumLoading = false;
      });
    }
  }

  Future<void> _refreshXrayForSnapshot() async {
    final BoardSnapshotDto? snap = _snapshot;
    final StudioBridge? bridge = _activeBridge;
    if (snap == null || bridge == null) return;
    if (_lastXrayFen == snap.fen && _xrayReport != null) return;
    final String requestedFen = snap.fen;
    if (mounted) {
      setState(() {
        _xrayLoading = true;
      });
    }
    try {
      final PositionXRayReportDto report =
          await bridge.analyzePosition(requestedFen);
      if (!mounted) return;
      if (_snapshot?.fen != requestedFen) return;
      setState(() {
        _xrayReport = report;
        _lastXrayFen = requestedFen;
        _highlightedSquares = const <String>{};
      });
    } catch (_) {
      // Preserve existing board view if bridge isn't ready.
    } finally {
      if (mounted) {
        setState(() {
          _xrayLoading = false;
        });
      }
    }
  }

  void _scheduleEngineForCurrentSnapshot() {
    if (_playController?.isGameActive ?? false) {
      return;
    }
    final GameSessionController? ctrl = _activeController;
    final BoardSnapshotDto? snap = _snapshot;
    final int? sid = ctrl?.sessionId;
    if (sid != null && snap != null && _engineController.isAvailable) {
      _engineController.scheduleAnalysis(
        sessionId: sid,
        stateEpoch: snap.epoch,
        fen: snap.fen,
      );
    }
  }

  void _onServiceChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _stopReplay(notify: false);
    widget.controller?.removeListener(_onControllerChanged);
    _ownedController?.removeListener(_onControllerChanged);
    _ownedController?.dispose();
    _soundService.removeListener(_onServiceChanged);
    _ownedSoundService?.dispose();
    widget.engineController?.removeListener(_onServiceChanged);
    _ownedEngineController?.removeListener(_onServiceChanged);
    _ownedEngineController?.dispose();
    _ownedCoachRegistry?.dispose();
    widget.playController?.removeListener(_onServiceChanged);
    _ownedPlayController?.removeListener(_onServiceChanged);
    _ownedPlayController?.dispose();
    _ownedReviewController?.dispose();
    widget.labsController?.removeListener(_onServiceChanged);
    _ownedLabsController?.removeListener(_onServiceChanged);
    _ownedLabsController?.dispose();
    widget.repertoireController?.removeListener(_onServiceChanged);
    _ownedRepertoireController?.removeListener(_onServiceChanged);
    _ownedRepertoireController?.dispose();
    widget.masterGamesController?.removeListener(_onServiceChanged);
    _ownedMasterGamesController?.removeListener(_onServiceChanged);
    _ownedMasterGamesController?.dispose();
    widget.prepNotebookController?.removeListener(_onServiceChanged);
    _ownedPrepNotebookController?.removeListener(_onServiceChanged);
    _ownedPrepNotebookController?.dispose();
    widget.adaptiveController?.removeListener(_onServiceChanged);
    _ownedAdaptiveController?.removeListener(_onServiceChanged);
    _ownedAdaptiveController?.dispose();
    widget.storageController?.removeListener(_onServiceChanged);
    _ownedStorageController?.removeListener(_onServiceChanged);
    _ownedStorageController?.dispose();
    _ownedFrameMonitor?.dispose();
    _boardFocusNode.dispose();
    _quickMoveFocusNode.dispose();
    _quickMoveController.dispose();
    super.dispose();
  }

  StudioBoardTheme get _theme =>
      _customThemeOverride ?? BoardThemeRegistry.byPreset(_selectedThemePreset);

  BoardSnapshotDto? get _snapshot {
    if (widget.initialSnapshot != null) {
      return widget.initialSnapshot;
    }
    final GameSessionController? controller = _activeController;
    if (controller == null) {
      return null;
    }
    return controller.preview.isActive
        ? (controller.preview.activeSnapshot ?? controller.snapshot)
        : controller.snapshot;
  }

  Future<void> _connectEngine() async {
    final bool ok = await _engineController.connect();
    if (ok) {
      _scheduleEngineForCurrentSnapshot();
    }
  }

  Future<void> _openPositionEditor() async {
    final BoardSnapshotDto? snap = _snapshot;
    final GameSessionController? ctrl = _activeController;
    if (snap == null || ctrl == null) return;
    final String? editedFen = await showDialog<String>(
      context: context,
      builder: (BuildContext context) {
        return PositionEditorDialog(
          initialSnapshot: snap,
          theme: _theme,
          pieceStyle: _pieceStyle,
          bridge: _activeBridge ?? createStudioBridge(),
        );
      },
    );
    if (editedFen != null && mounted) {
      _lastSoundEpoch = null;
      await ctrl.initialize(fen: editedFen);
    }
  }

  Future<void> _handleMoveIntent(
    String from,
    String to, {
    PieceKindDto? promotion,
  }) async {
    final GameSessionController? controller = _activeController;
    if (controller == null) return;
    _stopReplay();
    setState(() {
      _actionFeedback = null;
      _isPeekingBefore = false;
    });
    try {
      if (controller.preview.isActive) {
        await controller.stepPreviewMove(from, to, promotion: promotion);
      } else {
        await controller.submitMove(from, to, promotion: promotion);
      }
    } on BridgeException catch (e) {
      _soundService.playIllegalAttempt();
      if (mounted) {
        setState(() {
          _actionFeedback = e.message;
        });
      }
    }
  }

  Future<void> _handleQuickMoveSubmit(String rawInput) async {
    final GameSessionController? controller = _activeController;
    if (controller == null) return;
    final String normalized = rawInput.trim().toLowerCase();
    if (normalized.isEmpty) return;

    LegalMoveDto? match;
    for (final LegalMoveDto m in controller.legalMoves) {
      if (m.uci.toLowerCase() == normalized) {
        match = m;
        break;
      }
    }

    if (match == null) {
      _soundService.playIllegalAttempt();
      setState(() {
        _actionFeedback = 'Not a legal UCI move in this position: $normalized';
      });
      return;
    }

    _quickMoveController.clear();
    _boardFocusNode.requestFocus();
    await _handleMoveIntent(match.from, match.to, promotion: match.promotion);
  }

  Future<void> _handleUndo() async {
    final GameSessionController? controller = _activeController;
    if (controller == null) return;
    try {
      await controller.undo();
      if (mounted) {
        setState(() {
          _actionFeedback = null;
        });
      }
    } on BridgeException catch (e) {
      _soundService.playIllegalAttempt();
      if (mounted) {
        setState(() {
          _actionFeedback = e.message;
        });
      }
    }
  }

  Future<void> _handleRedo() async {
    final GameSessionController? controller = _activeController;
    if (controller == null) return;
    try {
      await controller.redo();
      if (mounted) {
        setState(() {
          _actionFeedback = null;
        });
      }
    } on BridgeException catch (e) {
      _soundService.playIllegalAttempt();
      if (mounted) {
        setState(() {
          _actionFeedback = e.message;
        });
      }
    }
  }

  Future<void> _handleReset() async {
    final GameSessionController? controller = _activeController;
    if (controller == null) return;
    setState(() {
      _actionFeedback = null;
      _lastSoundEpoch = null;
    });
    await controller.initialize();
  }

  void _toggleVisualClarity() {
    setState(() {
      _visualClarityMode = !_visualClarityMode;
    });
  }

  KeyEventResult _handleShellKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (_quickMoveFocusNode.hasFocus) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.keyV) {
      _toggleVisualClarity();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final StudioBoardTheme theme = _theme;
    final ThemeData materialTheme = ThemeData(
      useMaterial3: true,
      brightness: theme.brightness,
      colorScheme: ColorScheme.fromSeed(
        seedColor: theme.previewBorder,
        brightness: theme.brightness,
      ),
      scaffoldBackgroundColor: theme.workspaceBackground,
    );

    return Theme(
      data: materialTheme,
      child: Focus(
        onKeyEvent: _handleShellKeyEvent,
        child: Scaffold(
          backgroundColor: theme.workspaceBackground,
          appBar: _visualClarityMode
              ? null
              : AppBar(
                  backgroundColor: theme.panelSurface,
                  foregroundColor: theme.panelText,
                  elevation: 0,
                  title: const Text('Chess Mastery Studio'),
                  actions: <Widget>[
                    IconButton(
                      key: const ValueKey<String>('visual_clarity_toggle'),
                      tooltip: 'Visual Clarity Mode (V)',
                      onPressed: _toggleVisualClarity,
                      icon: const Icon(Icons.visibility_off_outlined),
                    ),
                    IconButton(
                      key: const ValueKey<String>('flip_board_button'),
                      tooltip: _flipped
                          ? 'Show White at bottom'
                          : 'Flip board (Black at bottom)',
                      onPressed: () {
                        setState(() {
                          _flipped = !_flipped;
                        });
                      },
                      icon: const Icon(Icons.swap_vert_rounded),
                    ),
                  ],
                ),
          body: SafeArea(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final StudioBreakpoint breakpoint = StudioBreakpoint.fromWidth(
                  constraints.maxWidth,
                );
                return _buildBody(context, constraints, breakpoint, theme);
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    BoxConstraints constraints,
    StudioBreakpoint breakpoint,
    StudioBoardTheme theme,
  ) {
    final BoardSnapshotDto? snapshot = _snapshot;
    if (_loading && snapshot == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            CircularProgressIndicator(color: theme.previewBorder),
            const SizedBox(height: 12),
            Text(
              'Initializing authoritative chess core...',
              style: TextStyle(color: theme.panelText),
            ),
          ],
        ),
      );
    }

    if (snapshot == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 480),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: theme.panelSurface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: theme.previewBorder),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Chess Core Bridge Unavailable',
                  style: TextStyle(
                    color: theme.panelText,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _loadError ?? 'No authoritative BoardSnapshotDto available.',
                  style: TextStyle(color: theme.panelText),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _initSession,
                  child: const Text('Retry Initialization'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_visualClarityMode) {
      return _buildVisualClarityLayout(constraints, theme, snapshot);
    }

    switch (breakpoint) {
      case StudioBreakpoint.mobile:
        return _buildMobileLayout(constraints, theme, snapshot);
      case StudioBreakpoint.tablet:
        return _buildTabletLayout(constraints, theme, snapshot);
      case StudioBreakpoint.desktop:
        return _buildDesktopLayout(constraints, theme, snapshot);
    }
  }

  Widget _buildVisualClarityLayout(
    BoxConstraints constraints,
    StudioBoardTheme theme,
    BoardSnapshotDto snapshot,
  ) {
    final double boardExtent = math.max(
      200.0,
      math.min(constraints.maxWidth - 24, constraints.maxHeight - 64),
    );
    return Stack(
      key: const ValueKey<String>('studio_visual_clarity_view'),
      children: <Widget>[
        Center(
          child: SizedBox.square(
            dimension: boardExtent,
            child: _buildBoard(
              theme,
              snapshot,
              showArrows: false,
              showHeatmap: false,
            ),
          ),
        ),
        Positioned(
          top: 10,
          right: 12,
          child: Semantics(
            label: 'Exit Visual Clarity Mode',
            button: true,
            child: FilledButton.tonalIcon(
              key: const ValueKey<String>('exit_visual_clarity_button'),
              onPressed: _toggleVisualClarity,
              icon: const Icon(Icons.visibility_outlined, size: 18),
              label: const Text('Clarity (V)'),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMobileLayout(
    BoxConstraints constraints,
    StudioBoardTheme theme,
    BoardSnapshotDto snapshot,
  ) {
    final PlayModeController? play = _playController;
    final bool showClock = !_visualClarityMode &&
        play != null &&
        play.isPlayingGame &&
        play.clock.isTimed;
    final double boardExtent = math.max(
      180.0,
      math.min(constraints.maxWidth - 24, constraints.maxHeight * 0.52),
    );
    return SingleChildScrollView(
      key: const ValueKey<String>('studio_layout_mobile'),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (showClock) ...<Widget>[
            PlayClockBar(
              clock: play.clock,
              humanColor: play.humanColor,
              theme: theme,
            ),
            const SizedBox(height: 8),
          ],
          EvalBarWidget(
            evaluation: _engineController.latestEvaluation,
            status: _engineController.status,
            theme: theme,
            flipped: _flipped,
            horizontal: true,
          ),
          const SizedBox(height: 8),
          Center(
            child: SizedBox.square(
              dimension: boardExtent,
              child: _buildBoard(theme, snapshot),
            ),
          ),
          const SizedBox(height: 12),
          _buildSideInspectorPanel(theme, snapshot),
        ],
      ),
    );
  }

  Widget _buildTabletLayout(
    BoxConstraints constraints,
    StudioBoardTheme theme,
    BoardSnapshotDto snapshot,
  ) {
    final PlayModeController? play = _playController;
    final bool showClock = !_visualClarityMode &&
        play != null &&
        play.isPlayingGame &&
        play.clock.isTimed;
    final double boardExtent = math.max(
      220.0,
      math.min(
        constraints.maxHeight - (showClock ? 84 : 32),
        constraints.maxWidth * 0.44,
      ),
    );
    return Padding(
      key: const ValueKey<String>('studio_layout_tablet'),
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (showClock) ...<Widget>[
                SizedBox(
                  width: boardExtent + 28,
                  child: PlayClockBar(
                    clock: play.clock,
                    humanColor: play.humanColor,
                    theme: theme,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SizedBox(
                    height: boardExtent,
                    child: EvalBarWidget(
                      evaluation: _engineController.latestEvaluation,
                      status: _engineController.status,
                      theme: theme,
                      flipped: _flipped,
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox.square(
                    dimension: boardExtent,
                    child: _buildBoard(theme, snapshot),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(width: 16),
          Expanded(
            child: SingleChildScrollView(
              child: _buildSideInspectorPanel(theme, snapshot),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopLayout(
    BoxConstraints constraints,
    StudioBoardTheme theme,
    BoardSnapshotDto snapshot,
  ) {
    final PlayModeController? play = _playController;
    final bool showClock = !_visualClarityMode &&
        play != null &&
        play.isPlayingGame &&
        play.clock.isTimed;
    final double boardExtent = math.max(
      280.0,
      math.min(
        constraints.maxHeight - (showClock ? 92 : 40),
        constraints.maxWidth - 472,
      ),
    );
    return Padding(
      key: const ValueKey<String>('studio_layout_desktop'),
      padding: const EdgeInsets.all(20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (showClock) ...<Widget>[
                    SizedBox(
                      width: boardExtent + 28,
                      child: PlayClockBar(
                        clock: play.clock,
                        humanColor: play.humanColor,
                        theme: theme,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      SizedBox(
                        height: boardExtent,
                        child: EvalBarWidget(
                          evaluation: _engineController.latestEvaluation,
                          status: _engineController.status,
                          theme: theme,
                          flipped: _flipped,
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox.square(
                        dimension: boardExtent,
                        child: _buildBoard(theme, snapshot),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 24),
          SizedBox(
            width: 360,
            child: SingleChildScrollView(
              child: _buildSideInspectorPanel(theme, snapshot),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBoard(
    StudioBoardTheme theme,
    BoardSnapshotDto snapshot, {
    bool showArrows = true,
    bool showHeatmap = true,
  }) {
    final Widget inner = _buildBoardInner(
      theme,
      snapshot,
      showArrows: showArrows,
      showHeatmap: showHeatmap,
    );
    if (!_perspective3dMode) {
      return inner;
    }
    return Transform(
      key: const ValueKey<String>('board_25d_perspective_transform'),
      alignment: Alignment.center,
      transform: Matrix4.identity()
        ..setEntry(3, 2, 0.00085)
        ..rotateX(-0.22),
      child: inner,
    );
  }

  Widget _buildBoardInner(
    StudioBoardTheme theme,
    BoardSnapshotDto snapshot, {
    bool showArrows = true,
    bool showHeatmap = true,
  }) {
    if (_showingMasterGames) {
      final MasterGamesController mg = _ensureMasterGamesController();
      final MasterGameMoveStepDto? step = mg.currentStep;
      final String? uci = step?.moveUci;
      final String? fromSq = (uci != null && uci.length >= 4) ? uci.substring(0, 2) : null;
      final String? toSq = (uci != null && uci.length >= 4) ? uci.substring(2, 4) : null;
      return ChessBoardView(
        snapshot: mg.boardSnapshot ?? snapshot,
        theme: theme,
        flipped: _flipped,
        pieceStyle: _pieceStyle,
        coordinateMode: _coordinateMode,
        lastMoveFrom: fromSq,
        lastMoveTo: toSq,
        blindfoldHidePieces: _blindfoldHidePieces,
        animationSpeed: _animationSpeed,
        isPreviewMode: true,
        focusNode: _boardFocusNode,
      );
    }

    if (_showingVisualizationLabs) {
      final VisualizationLabsController labs = _ensureLabsController();
      return ChessBoardView(
        snapshot: labs.boardSnapshot,
        theme: theme,
        flipped: _flipped,
        pieceStyle: _pieceStyle,
        coordinateMode: _coordinateMode,
        arrows: showArrows ? labs.arrows : const <BoardArrowSpec>[],
        highlightedSquares: labs.highlightedSquares,
        blindfoldHidePieces: labs.blindfoldHidePieces,
        animationSpeed: _animationSpeed,
        isPreviewMode: true,
        focusNode: _boardFocusNode,
        onSquareTap: (String sq) {
          unawaited(labs.handleBoardSquareTap(sq));
        },
      );
    }

    if (_showingOpeningRepertoire) {
      final OpeningRepertoireController rep = _ensureRepertoireController();
      return ChessBoardView(
        snapshot: rep.boardSnapshot ?? snapshot,
        theme: theme,
        flipped: _flipped,
        pieceStyle: _pieceStyle,
        coordinateMode: _coordinateMode,
        allLegalMoves: rep.legalMoves,
        arrows: showArrows ? rep.arrows : const <BoardArrowSpec>[],
        blindfoldHidePieces: _blindfoldHidePieces,
        animationSpeed: _animationSpeed,
        isPreviewMode: true,
        focusNode: _boardFocusNode,
        onMoveIntent: rep.handleBoardMove,
      );
    }

    final GameSessionController? controller = _activeController;
    final bool isLessonMode =
        _activeTab == _StudioPanelTab.learn && _lessonPresentation != null;
    final bool isPreviewOrPeek =
        !isLessonMode && ((controller?.preview.isActive ?? false) || _isPeekingBefore);
    final BoardSnapshotDto displaySnapshot = isLessonMode
        ? _lessonPresentation!.snapshot
        : ((_isPeekingBefore && _beforeSnapshot != null)
              ? _beforeSnapshot!
              : snapshot);
    final bool canSubmitMoves = isLessonMode
        ? (_lessonPresentation!.onExerciseMove != null)
        : (controller != null &&
              controller.isInitialized &&
              !_isPeekingBefore &&
              !_isReplaying);
    final List<LegalMoveDto> activeLegalMoves = isLessonMode
        ? _lessonPresentation!.legalMoves
        : (_isPeekingBefore
              ? const <LegalMoveDto>[]
              : ((controller?.preview.isActive ?? false)
                    ? controller!.preview.activeLegalMoves
                    : (controller?.legalMoves ?? const <LegalMoveDto>[])));
    final CommittedTransitionDto? activeTransition = isLessonMode
        ? _lessonPresentation!.transition
        : (_isPeekingBefore
              ? null
              : ((controller?.preview.isActive ?? false)
                    ? controller!.preview.lastTransition
                    : controller?.lastTransition));
    final List<BoardArrowSpec> activeArrows = !showArrows
        ? const <BoardArrowSpec>[]
        : (isLessonMode
              ? _lessonPresentation!.arrows
              : _engineController.computeArrows());
    final Set<String> activeHighlights = !showHeatmap
        ? const <String>{}
        : (isLessonMode
              ? _lessonPresentation!.highlights
              : _highlightedSquares);
    final PlayModeController? play = _playController;
    final bool canQueuePreMove = !isLessonMode &&
        !isPreviewOrPeek &&
        play != null &&
        play.isGameActive &&
        play.allowPreMove &&
        displaySnapshot.sideToMove != play.humanColor;
    final Set<String> preMoveSquares =
        (play != null && play.isGameActive && play.queuedPreMove != null)
            ? play.queuedPreMove!.squares
            : const <String>{};
    final AnimationSpeedPreset effectiveSpeed =
        (_isReplaying && _replayPace == ReplayPacePreset.slowMotion)
            ? AnimationSpeedPreset.slowStudy
            : _animationSpeed;

    return ChessBoardView(
      snapshot: displaySnapshot,
      theme: theme,
      flipped: _flipped,
      pieceStyle: _pieceStyle,
      coordinateMode: _coordinateMode,
      allLegalMoves: activeLegalMoves,
      arrows: activeArrows,
      heatmapMode:
          (isLessonMode || !showHeatmap) ? HeatmapMode.none : _heatmapMode,
      xrayReport: isLessonMode ? null : _xrayReport,
      highlightedSquares: activeHighlights,
      preMoveSquares: preMoveSquares,
      allowPreMove: canQueuePreMove,
      preMoveColor: play?.humanColor,
      transition: activeTransition,
      animationSpeed: effectiveSpeed,
      isPreviewMode: isPreviewOrPeek,
      blindfoldHidePieces: _blindfoldHidePieces,
      focusNode: _boardFocusNode,
      onMoveIntent: !canSubmitMoves
          ? null
          : (isLessonMode
                ? _lessonPresentation!.onExerciseMove
                : _handleMoveIntent),
      onPreMoveIntent: canQueuePreMove
          ? (String from, String to, {PieceKindDto? promotion}) =>
                play.queuePreMove(
                  QueuedPreMoveDto(from: from, to: to, promotion: promotion),
                )
          : null,
      onIllegalAttempt: () => _soundService.playIllegalAttempt(),
    );
  }

  Widget _buildSideInspectorPanel(
    StudioBoardTheme theme,
    BoardSnapshotDto snapshot,
  ) {
    final GameSessionController? controller = _activeController;
    final bool hasSession = controller != null && controller.isInitialized;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.panelSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.previewBorder.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              ChoiceChip(
                key: const ValueKey<String>('inspector_tab_controls'),
                label: const Text('Board'),
                selected:
                    !_hasOverlayOpen && _activeTab == _StudioPanelTab.controls,
                onSelected: (_) => setState(() {
                  _clearOverlays();
                  _activeTab = _StudioPanelTab.controls;
                }),
              ),
              ChoiceChip(
                key: const ValueKey<String>('inspector_tab_analysis'),
                label: const Text('Analysis'),
                selected:
                    !_hasOverlayOpen && _activeTab == _StudioPanelTab.analysis,
                onSelected: (_) => setState(() {
                  _clearOverlays();
                  _activeTab = _StudioPanelTab.analysis;
                }),
              ),
              ChoiceChip(
                key: const ValueKey<String>('inspector_tab_xray'),
                label: const Text('X-Ray'),
                selected:
                    !_hasOverlayOpen && _activeTab == _StudioPanelTab.xray,
                onSelected: (_) {
                  setState(() {
                    _clearOverlays();
                    _activeTab = _StudioPanelTab.xray;
                  });
                  _refreshXrayForSnapshot();
                },
              ),
              ChoiceChip(
                key: const ValueKey<String>('inspector_tab_coach'),
                label: const Text('Coach'),
                selected:
                    !_hasOverlayOpen && _activeTab == _StudioPanelTab.coach,
                onSelected: (_) => setState(() {
                  _clearOverlays();
                  _activeTab = _StudioPanelTab.coach;
                }),
              ),
              if (_playController != null)
                ChoiceChip(
                  key: const ValueKey<String>('inspector_tab_play'),
                  label: const Text('Play'),
                  selected:
                      !_hasOverlayOpen && _activeTab == _StudioPanelTab.play,
                  onSelected: (_) => setState(() {
                    _clearOverlays();
                    _activeTab = _StudioPanelTab.play;
                  }),
                ),
              if (hasSession)
                ChoiceChip(
                  key: const ValueKey<String>('inspector_tab_tree'),
                  label: const Text('Tree'),
                  selected:
                      !_hasOverlayOpen && _activeTab == _StudioPanelTab.tree,
                  onSelected: (_) {
                    setState(() {
                      _clearOverlays();
                      _activeTab = _StudioPanelTab.tree;
                    });
                    _refreshXrayForSnapshot();
                    _refreshComparisonForSnapshot();
                  },
                ),
              ChoiceChip(
                key: const ValueKey<String>('inspector_tab_learn'),
                label: const Text('Learn'),
                selected:
                    !_hasOverlayOpen && _activeTab == _StudioPanelTab.learn,
                onSelected: (_) {
                  setState(() {
                    _clearOverlays();
                    _activeTab = _StudioPanelTab.learn;
                  });
                  _ensureCurriculumLoaded();
                },
              ),
              if (hasSession)
                OutlinedButton.icon(
                  key: const ValueKey<String>('open_position_editor_button'),
                  onPressed: _openPositionEditor,
                  icon: const Icon(Icons.edit_location_alt_outlined, size: 16),
                  label: const Text('Edit'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (_showingPerformance3d)
            Performance3dPanel(
              monitor: _ensureFrameMonitor(),
              bridge: _resolveBridge(),
              theme: theme,
              perspective3dMode: _perspective3dMode,
              onTogglePerspective3d: (bool v) {
                setState(() => _perspective3dMode = v);
              },
              onClose: () => setState(() => _showingPerformance3d = false),
            )
          else if (_showingThemeStudio)
            ThemeStudioPanel(
              activeTheme: theme,
              onApplyCustomTheme: (StudioBoardTheme custom) {
                setState(() => _customThemeOverride = custom);
              },
              onResetPreset: () {
                setState(() => _customThemeOverride = null);
              },
              onClose: () => setState(() => _showingThemeStudio = false),
            )
          else if (_showingStorageSync)
            StorageSyncPanel(
              controller: _ensureStorageController(),
              theme: theme,
              onClose: () => setState(() => _showingStorageSync = false),
            )
          else if (_showingAdaptiveDashboard)
            AdaptiveAnalyticsPanel(
              controller: _ensureAdaptiveController(),
              theme: theme,
              onLoadCardFen: controller == null
                  ? null
                  : (String fen) async {
                      await controller.initialize(fen: fen);
                      if (mounted) {
                        setState(() {
                          _showingAdaptiveDashboard = false;
                          _activeTab = _StudioPanelTab.controls;
                        });
                      }
                    },
              onClose: () => setState(() => _showingAdaptiveDashboard = false),
            )
          else if (_showingPrepNotebook)
            PrepNotebookPanel(
              controller: _ensurePrepNotebookController(),
              theme: theme,
              activeBoardFen: snapshot.fen,
              onLoadPgnToBoard: controller == null
                  ? null
                  : (String pgn) async {
                      await controller.loadPgn(pgn);
                      if (mounted) {
                        setState(() {
                          _showingPrepNotebook = false;
                          _activeTab = _StudioPanelTab.tree;
                        });
                      }
                    },
              onLoadFenToBoard: controller == null
                  ? null
                  : (String fen) async {
                      await controller.initialize(fen: fen);
                      if (mounted) {
                        setState(() {
                          _showingPrepNotebook = false;
                          _activeTab = _StudioPanelTab.controls;
                        });
                      }
                    },
              onClose: () => setState(() => _showingPrepNotebook = false),
            )
          else if (_showingMasterGames)
            MasterGamesPanel(
              controller: _ensureMasterGamesController(),
              theme: theme,
              onClose: () => setState(() => _showingMasterGames = false),
              onLoadedIntoSession: () => setState(() {
                _showingMasterGames = false;
                _activeTab = _StudioPanelTab.tree;
              }),
            )
          else if (_showingOpeningRepertoire)
            OpeningRepertoirePanel(
              controller: _ensureRepertoireController(),
              theme: theme,
              onClose: () => setState(() => _showingOpeningRepertoire = false),
            )
          else if (_showingVisualizationLabs)
            VisualizationLabsPanel(
              controller: _ensureLabsController(),
              theme: theme,
              onClose: () => setState(() => _showingVisualizationLabs = false),
            )
          else if (_showingPostGameReview && _ensureReviewController() != null)
            PostGameReviewPanel(
              controller: _ensureReviewController()!,
              theme: theme,
              onClose: () => setState(() => _showingPostGameReview = false),
            )
          else if (_activeTab == _StudioPanelTab.analysis)
            AnalysisPanelWidget(
              engineController: _engineController,
              theme: theme,
              onConnectRequested: _connectEngine,
            )
          else if (_activeTab == _StudioPanelTab.xray)
            XRayPanelWidget(
              report: _xrayReport,
              heatmapMode: _heatmapMode,
              onHeatmapModeChanged: (HeatmapMode mode) =>
                  setState(() => _heatmapMode = mode),
              highlightedSquares: _highlightedSquares,
              onHighlightSquares: (Set<String> squares) =>
                  setState(() => _highlightedSquares = squares),
              theme: theme,
              isLoading: _xrayLoading,
            )
          else if (_activeTab == _StudioPanelTab.coach)
            CoachPanelWidget(
              registry: _coachRegistry,
              bridge: _resolveBridge(),
              snapshot: snapshot,
              legalMoves: controller?.legalMoves ?? const <LegalMoveDto>[],
              engineController: _engineController,
              highlightedSquares: _highlightedSquares,
              onHighlightSquares: (Set<String> squares) =>
                  setState(() => _highlightedSquares = squares),
              theme: theme,
              llmTransport: widget.llmTransport,
              onCommitMove: controller != null
                  ? (String from, String to, PieceKindDto? promotion) =>
                      controller.submitMove(from, to, promotion: promotion)
                  : null,
            )
          else if (_activeTab == _StudioPanelTab.play && _playController != null)
            PlayPanelWidget(
              playController: _playController!,
              engineController: _engineController,
              snapshot: snapshot,
              theme: theme,
              onOpenReview: _openPostGameReview,
            )
          else if (_activeTab == _StudioPanelTab.tree && controller != null)
            VariationTreePanelWidget(
              controller: controller,
              theme: theme,
              isReplaying: _isReplaying,
              replayPace: _replayPace,
              isPeekingBefore: _isPeekingBefore,
              beforeSnapshot: _beforeSnapshot,
              beforeXray: _beforeXray,
              afterXray: _xrayReport,
              beforeLabel: _resolveBeforeTarget().$2,
              afterLabel: _resolveAfterLabel(),
              onToggleReplay: _toggleReplay,
              onReplayFromStart: _replayFromStart,
              onReplayPaceChanged: _onReplayPaceChanged,
              onTogglePeekBefore: () =>
                  setState(() => _isPeekingBefore = !_isPeekingBefore),
              onPinBeforeCurrent: _pinBeforeCurrent,
              onFeedback: (String? msg) =>
                  setState(() => _actionFeedback = msg),
              onOpenReview: _openPostGameReview,
            )
          else if (_activeTab == _StudioPanelTab.learn)
            LessonPlayerWidget(
              modules: _curriculumModules,
              theme: theme,
              bridge: _activeBridge,
              isLoading: _curriculumLoading,
              loadError: _curriculumError,
              onRetryLoad: () => _ensureCurriculumLoaded(force: true),
              onPresentationChanged: (LessonBoardPresentation? presentation) {
                if (mounted) {
                  setState(() => _lessonPresentation = presentation);
                }
              },
            )
          else
            _buildAppearanceControls(theme, snapshot, hasSession),
        ],
      ),
    );
  }

  Widget _buildAppearanceControls(
    StudioBoardTheme theme,
    BoardSnapshotDto snapshot,
    bool hasSession,
  ) {
    final String sideLabel = snapshot.sideToMove == ChessColorDto.white
        ? 'White to move'
        : 'Black to move';
    final String statusLabel = switch (snapshot.gameStatus) {
      GameStatusDto.ongoing => sideLabel,
      GameStatusDto.checkmate => 'Checkmate',
      GameStatusDto.stalemate => 'Stalemate',
      GameStatusDto.draw => snapshot.drawReason ?? 'Draw',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Board & Accessibility Controls',
          style: TextStyle(
            color: theme.panelText,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '$statusLabel • Move ${snapshot.fullmoveNumber} • Epoch ${snapshot.epoch}',
          style: TextStyle(
            color: theme.panelText.withValues(alpha: 0.85),
            fontSize: 13,
          ),
        ),
        if (_actionFeedback != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            _actionFeedback!,
            style: TextStyle(color: theme.checkRing, fontSize: 12),
          ),
        ],
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            OutlinedButton.icon(
              key: const ValueKey<String>('undo_move_button'),
              onPressed: hasSession ? _handleUndo : null,
              icon: const Icon(Icons.undo_rounded, size: 16),
              label: const Text('Undo'),
            ),
            OutlinedButton.icon(
              key: const ValueKey<String>('redo_move_button'),
              onPressed: hasSession ? _handleRedo : null,
              icon: const Icon(Icons.redo_rounded, size: 16),
              label: const Text('Redo'),
            ),
            OutlinedButton.icon(
              key: const ValueKey<String>('reset_board_button'),
              onPressed: hasSession ? _handleReset : null,
              icon: const Icon(Icons.restart_alt_rounded, size: 16),
              label: const Text('Reset'),
            ),
          ],
        ),
        if (hasSession) ...<Widget>[
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  key: const ValueKey<String>('quick_move_input'),
                  focusNode: _quickMoveFocusNode,
                  controller: _quickMoveController,
                  style: TextStyle(color: theme.panelText, fontSize: 13),
                  decoration: InputDecoration(
                    isDense: true,
                    labelText: 'Quick Move (UCI e.g. e2e4)',
                    labelStyle: TextStyle(
                      color: theme.panelText.withValues(alpha: 0.78),
                      fontSize: 12,
                    ),
                    border: const OutlineInputBorder(),
                  ),
                  onSubmitted: _handleQuickMoveSubmit,
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                key: const ValueKey<String>('quick_move_submit'),
                onPressed: () =>
                    _handleQuickMoveSubmit(_quickMoveController.text),
                child: const Text('Play'),
              ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        Text(
          'Board Theme',
          style: TextStyle(
            color: theme.panelText,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: BoardThemeRegistry.all.map((StudioBoardTheme candidate) {
            final bool selected = candidate.preset == _selectedThemePreset;
            return ChoiceChip(
              key: ValueKey<String>('theme_chip_${candidate.preset.name}'),
              label: Text(candidate.preset.label),
              selected: selected,
              selectedColor: theme.previewBorder.withValues(alpha: 0.25),
              labelStyle: TextStyle(
                color: theme.panelText,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
              backgroundColor: theme.workspaceBackground,
              side: BorderSide(
                color: selected
                    ? theme.previewBorder
                    : theme.panelText.withValues(alpha: 0.25),
              ),
              onSelected: (_) {
                setState(() {
                  _selectedThemePreset = candidate.preset;
                  _customThemeOverride = null;
                });
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        Text(
          'Piece Style',
          style: TextStyle(
            color: theme.panelText,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: VectorPieceStyle.values.map((VectorPieceStyle style) {
            final bool selected = style == _pieceStyle;
            return ChoiceChip(
              key: ValueKey<String>('piece_style_${style.name}'),
              label: Text(style.label),
              selected: selected,
              selectedColor: theme.previewBorder.withValues(alpha: 0.25),
              labelStyle: TextStyle(color: theme.panelText),
              backgroundColor: theme.workspaceBackground,
              side: BorderSide(
                color: selected
                    ? theme.previewBorder
                    : theme.panelText.withValues(alpha: 0.25),
              ),
              onSelected: (_) {
                setState(() {
                  _pieceStyle = style;
                });
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        Text(
          'Coordinates',
          style: TextStyle(
            color: theme.panelText,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: CoordinateDisplayMode.values.map((
            CoordinateDisplayMode mode,
          ) {
            final bool selected = mode == _coordinateMode;
            final String label = switch (mode) {
              CoordinateDisplayMode.insideCorners => 'Inside Corners',
              CoordinateDisplayMode.outsideFrame => 'Outside Frame',
              CoordinateDisplayMode.hidden => 'Hidden',
            };
            return ChoiceChip(
              key: ValueKey<String>('coord_mode_${mode.name}'),
              label: Text(label),
              selected: selected,
              selectedColor: theme.previewBorder.withValues(alpha: 0.25),
              labelStyle: TextStyle(color: theme.panelText),
              backgroundColor: theme.workspaceBackground,
              side: BorderSide(
                color: selected
                    ? theme.previewBorder
                    : theme.panelText.withValues(alpha: 0.25),
              ),
              onSelected: (_) {
                setState(() {
                  _coordinateMode = mode;
                });
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        Text(
          'Move Animation Speed',
          style: TextStyle(
            color: theme.panelText,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: AnimationSpeedPreset.values.map((
            AnimationSpeedPreset preset,
          ) {
            final bool selected = preset == _animationSpeed;
            return ChoiceChip(
              key: ValueKey<String>('anim_speed_${preset.name}'),
              label: Text(preset.label),
              selected: selected,
              selectedColor: theme.previewBorder.withValues(alpha: 0.25),
              labelStyle: TextStyle(color: theme.panelText),
              backgroundColor: theme.workspaceBackground,
              side: BorderSide(
                color: selected
                    ? theme.previewBorder
                    : theme.panelText.withValues(alpha: 0.25),
              ),
              onSelected: (_) {
                setState(() {
                  _animationSpeed = preset;
                });
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        Text(
          'Sound Theme',
          style: TextStyle(
            color: theme.panelText,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: SoundThemePreset.values.map((SoundThemePreset preset) {
            final bool selected = preset == _soundService.preset;
            return ChoiceChip(
              key: ValueKey<String>('sound_theme_${preset.name}'),
              label: Text(preset.label),
              selected: selected,
              selectedColor: theme.previewBorder.withValues(alpha: 0.25),
              labelStyle: TextStyle(color: theme.panelText),
              backgroundColor: theme.workspaceBackground,
              side: BorderSide(
                color: selected
                    ? theme.previewBorder
                    : theme.panelText.withValues(alpha: 0.25),
              ),
              onSelected: (_) => _soundService.setPreset(preset),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            OutlinedButton.icon(
              key: const ValueKey<String>('orientation_toggle_button'),
              onPressed: () {
                setState(() {
                  _flipped = !_flipped;
                });
              },
              icon: const Icon(Icons.flip_camera_android_outlined, size: 18),
              label: Text(_flipped ? 'Black at Bottom' : 'White at Bottom'),
            ),
            OutlinedButton.icon(
              key: const ValueKey<String>('panel_clarity_toggle_button'),
              onPressed: _toggleVisualClarity,
              icon: const Icon(Icons.visibility_off_outlined, size: 18),
              label: const Text('Clarity (V)'),
            ),
            OutlinedButton.icon(
              key: const ValueKey<String>('open_labs_button'),
              onPressed: _openVisualizationLabs,
              icon: const Icon(Icons.psychology_alt_outlined, size: 18),
              label: const Text('Visualization & Blindfold Labs'),
            ),
            OutlinedButton.icon(
              key: const ValueKey<String>('open_repertoires_button'),
              onPressed: _openOpeningRepertoire,
              icon: const Icon(Icons.account_tree_outlined, size: 18),
              label: const Text('Opening Repertoire'),
            ),
            OutlinedButton.icon(
              key: const ValueKey<String>('open_master_games_button'),
              onPressed: _openMasterGames,
              icon: const Icon(Icons.menu_book_outlined, size: 18),
              label: const Text('Master Games & Tablebase'),
            ),
            OutlinedButton.icon(
              key: const ValueKey<String>('open_prep_notebook_button'),
              onPressed: _openPrepNotebook,
              icon: const Icon(Icons.edit_note_outlined, size: 18),
              label: const Text('Prep Studio & Notebook'),
            ),
            OutlinedButton.icon(
              key: const ValueKey<String>('open_adaptive_dashboard_button'),
              onPressed: _openAdaptiveDashboard,
              icon: const Icon(Icons.insights_outlined, size: 18),
              label: const Text('Adaptive Queue & Analytics'),
            ),
            OutlinedButton.icon(
              key: const ValueKey<String>('open_storage_sync_button'),
              onPressed: _openStorageSync,
              icon: const Icon(Icons.storage_outlined, size: 18),
              label: const Text('Offline SQLite & Sync'),
            ),
            OutlinedButton.icon(
              key: const ValueKey<String>('open_theme_studio_button'),
              onPressed: _openThemeStudio,
              icon: const Icon(Icons.accessibility_new_outlined, size: 18),
              label: const Text('Accessibility & Theme Studio'),
            ),
            OutlinedButton.icon(
              key: const ValueKey<String>('open_performance_3d_button'),
              onPressed: _openPerformance3d,
              icon: const Icon(Icons.speed_outlined, size: 18),
              label: const Text('Performance & 3D Board'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        SwitchListTile.adaptive(
          key: const ValueKey<String>('blindfold_hide_pieces_toggle'),
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text(
            'Blindfold Mode (Hide Board Pieces)',
            style: TextStyle(
              color: theme.panelText,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          value: _blindfoldHidePieces,
          onChanged: (bool v) => setState(() => _blindfoldHidePieces = v),
        ),
        const SizedBox(height: 12),
        SelectableText(
          'FEN: ${snapshot.fen}',
          style: TextStyle(
            color: theme.panelText.withValues(alpha: 0.78),
            fontSize: 11,
            fontFamily: 'monospace',
          ),
        ),
      ],
    );
  }
}
