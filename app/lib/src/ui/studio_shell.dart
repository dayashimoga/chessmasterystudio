import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'workspace_window_helper.dart';
export 'workspace_window_helper.dart' show StudioWindowRole;

import '../adaptive/adaptive_analytics_panel.dart';
import '../adaptive/adaptive_models.dart';
import '../adaptive/adaptive_training_controller.dart';
import '../analysis/analysis_panel_widget.dart';
import '../analysis/eval_bar_widget.dart';
import '../analysis/position_editor_sheet.dart';
import '../analysis/variation_tree_panel.dart';
import '../analysis/xray_models.dart';
import '../analysis/xray_panel_widget.dart';
import '../audio/board_sound_service.dart';
import '../board/app_theme_controller.dart';
import '../board/board_animation_state.dart';
import '../board/board_arrows.dart';
import '../board/board_heatmap.dart';
import '../board/board_theme.dart';
import '../board/board_theme_picker.dart';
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
import '../engine/engine_manager_panel.dart';
import '../engine/engine_models.dart';
import '../engine/engine_service.dart';
import '../labs/visualization_labs_controller.dart';
import '../labs/visualization_labs_panel.dart';
import '../onboarding/onboarding_models.dart';
import '../onboarding/onboarding_wizard_card.dart';
import '../openings/master_games_controller.dart';
import '../openings/master_games_panel.dart';
import '../openings/opening_repertoire_controller.dart';
import '../openings/opening_repertoire_panel.dart';
import '../openings/prep_notebook_controller.dart';
import '../openings/prep_notebook_models.dart';
import '../openings/prep_notebook_panel.dart';
import '../openings/repertoire_models.dart';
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
import '../storage/studio_database.dart';
import '../video/game_to_video_studio_panel.dart';
import '../video/video_export_controller.dart';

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
    this.videoController,
    this.themeController,
    this.database,
    this.llmTransport,
    this.initialSnapshot,
    this.initialTheme = BoardThemePreset.classic,
    this.initialPieceStyle = VectorPieceStyle.classicStaunton,
    this.initialCoordinateMode = CoordinateDisplayMode.insideCorners,
    this.initialAnimationSpeed = AnimationSpeedPreset.normal,
    this.initialVisualClarity = false,
    this.showOnboardingOnLaunch,
    this.initialWindowRole,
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
  final VideoExportController? videoController;
  final AppThemeController? themeController;
  final StudioDatabase? database;
  final LlmJsonTransport? llmTransport;
  final BoardSnapshotDto? initialSnapshot;

  final BoardThemePreset initialTheme;
  final VectorPieceStyle initialPieceStyle;
  final CoordinateDisplayMode initialCoordinateMode;
  final AnimationSpeedPreset initialAnimationSpeed;
  final bool initialVisualClarity;
  final bool? showOnboardingOnLaunch;
  final StudioWindowRole? initialWindowRole;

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
  VideoExportController? _ownedVideoController;
  FrameBudgetMonitor? _ownedFrameMonitor;
  AppThemeController? _ownedThemeController;
  bool _showingPostGameReview = false;
  bool _showingVisualizationLabs = false;
  bool _showingOpeningRepertoire = false;
  bool _showingMasterGames = false;
  bool _showingPrepNotebook = false;
  bool _showingAdaptiveDashboard = false;
  bool _showingStorageSync = false;
  bool _showingVideoStudio = false;
  bool _showingOnboarding = false;
  bool _showingOnboardingBanner = false;
  OnboardingSkillLevel _onboardingSkillLevel =
      OnboardingSkillLevel.intermediate;
  bool _showingThemeStudio = false;
  bool _showingPerformance3d = false;
  bool _showingEngineManager = false;
  bool _showingWorkspaceHub = false;
  bool _fullscreenBoardMode = false;
  bool _detachedWorkspaceMode = false;
  bool _detachedWorkspaceMinimized = false;
  Offset? _detachedWindowOffset;
  Size _detachedWindowSize = const Size(430, 560);
  double? _desktopPanelFraction;
  double? _tabletPanelFraction;
  bool _draggingSplitDivider = false;
  late StudioWindowRole _windowRole;
  String? _companionInitialFen;
  late final String _windowSyncSenderId = 'shell_${identityHashCode(this)}';
  String? _lastBroadcastFen;
  void Function()? _windowSyncUnsub;
  bool _autoWebEngineAttempted = false;
  bool _blindfoldHidePieces = false;
  bool _perspective3dMode = false;
  final Map<String, double> _workspaceScrollOffsets = <String, double>{};
  double _mobileBoardFraction = 0.44;
  bool _mobileBoardCompact = false;

  String _activeWorkspaceViewKey() {
    if (_showingWorkspaceHub) return 'overlay_hub';
    if (_showingOnboarding) return 'overlay_onboarding';
    if (_showingEngineManager) return 'overlay_engine';
    if (_showingPerformance3d) return 'overlay_perf3d';
    if (_showingThemeStudio) return 'overlay_theme';
    if (_showingStorageSync) return 'overlay_storage';
    if (_showingVideoStudio) return 'overlay_video';
    if (_showingAdaptiveDashboard) return 'overlay_adaptive';
    if (_showingPrepNotebook) return 'overlay_prep';
    if (_showingMasterGames) return 'overlay_masters';
    if (_showingOpeningRepertoire) return 'overlay_repertoire';
    if (_showingVisualizationLabs) return 'overlay_labs';
    if (_showingPostGameReview) return 'overlay_review';
    return 'tab_${_activeTab.name}';
  }

  bool get _hasOverlayOpen =>
      _showingPostGameReview ||
      _showingVisualizationLabs ||
      _showingOpeningRepertoire ||
      _showingMasterGames ||
      _showingPrepNotebook ||
      _showingAdaptiveDashboard ||
      _showingStorageSync ||
      _showingVideoStudio ||
      _showingOnboarding ||
      _showingThemeStudio ||
      _showingPerformance3d ||
      _showingEngineManager ||
      _showingWorkspaceHub;

  void _clearOverlays() {
    _ownedVideoController?.pausePreviewPlayback();
    widget.videoController?.pausePreviewPlayback();
    _showingPostGameReview = false;
    _showingVisualizationLabs = false;
    _showingOpeningRepertoire = false;
    _showingMasterGames = false;
    _showingPrepNotebook = false;
    _showingAdaptiveDashboard = false;
    _showingStorageSync = false;
    _showingVideoStudio = false;
    _showingOnboarding = false;
    _showingThemeStudio = false;
    _showingPerformance3d = false;
    _showingEngineManager = false;
    _showingWorkspaceHub = false;
    _adaptivePresentation = null;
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
  LessonBoardPresentation? _adaptivePresentation;
  String? _requestedLessonModuleId;
  List<BoardArrowSpec> _coachArrows = const <BoardArrowSpec>[];
  String? _lastCoachArrowsFen;
  int? _lastCoachArrowsEpoch;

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
        database: widget.database,
      )..addListener(_onServiceChanged));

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
    _playController?.stopPlayingMode();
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
      database: widget.database,
      engineController: _engineController,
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

  Future<void> _openRecommendedGmGame(String gameId) async {
    final MasterGamesController mg = _ensureMasterGamesController();
    setState(() {
      _clearOverlays();
      _showingMasterGames = true;
    });
    await mg.ensureLoaded();
    if (!mounted) return;
    await mg.selectGameById(gameId);
  }

  void _openAcademyTab({String? moduleId}) {
    setState(() {
      _clearOverlays();
      _activeTab = _StudioPanelTab.learn;
      _requestedLessonModuleId = moduleId;
    });
    unawaited(_ensureCurriculumLoaded());
  }

  void _openCoachTab() {
    setState(() {
      _clearOverlays();
      _activeTab = _StudioPanelTab.coach;
    });
  }

  void _openPlayTab() {
    setState(() {
      _clearOverlays();
      _activeTab = _playController != null
          ? _StudioPanelTab.play
          : _StudioPanelTab.controls;
    });
  }

  Future<void> _launchGuidedSimulation(String fen, String title) async {
    final GameSessionController? controller = _activeController;
    final PlayModeController? play = _playController;
    if (controller == null) return;
    setState(() {
      _clearOverlays();
      _coachArrows = const <BoardArrowSpec>[];
      _activeTab = play != null
          ? _StudioPanelTab.play
          : _StudioPanelTab.controls;
      _actionFeedback = 'Simulation active: $title';
    });
    if (play != null) {
      await play.startNewGame(fen: fen);
    } else {
      await controller.initialize(fen: fen);
    }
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
      database: widget.database,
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
      database: widget.database,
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

  VideoExportController _ensureVideoController() {
    if (widget.videoController != null) {
      return widget.videoController!;
    }
    return _ownedVideoController ??= (VideoExportController(
      bridge: _resolveBridge(),
    )
      ..theme = _theme
      ..pieceStyle = _pieceStyle
      ..coordinateMode = _coordinateMode
      ..soundPreset = _soundService.preset
      ..flipped = _flipped
      ..addListener(_onServiceChanged));
  }

  void _openVideoStudio() {
    final VideoExportController video = _ensureVideoController();
    setState(() {
      _clearOverlays();
      _showingVideoStudio = true;
    });
    unawaited(video.ensureDefaultExportDirectory());
    unawaited(video.ensureLibraryLoaded());
  }

  void _openOnboarding() {
    setState(() {
      _clearOverlays();
      _showingOnboarding = true;
    });
  }

  Future<void> _loadOnboardingPreference() async {
    if (widget.showOnboardingOnLaunch == true) {
      if (mounted) {
        setState(() {
          _showingOnboardingBanner = true;
        });
      }
      return;
    }
    if (widget.showOnboardingOnLaunch == false) {
      return;
    }
    final db = widget.database;
    if (db == null) return;
    try {
      final OnboardingStateDto state = await db.loadOnboardingState();
      if (!mounted) return;
      setState(() {
        _onboardingSkillLevel = state.skillLevel;
        if (!state.completed) {
          _showingOnboardingBanner = true;
        }
      });
    } catch (_) {}
  }

  Future<void> _completeOnboarding(
    OnboardingSkillLevel skill, {
    required bool launchTrack,
  }) async {
    _onboardingSkillLevel = skill;
    final db = widget.database;
    if (db != null) {
      try {
        await db.saveOnboardingState(
          OnboardingStateDto(
            completed: true,
            skillLevel: skill,
            updatedAtEpochMs: DateTime.now().millisecondsSinceEpoch,
          ),
        );
      } catch (_) {}
    }
    if (!mounted) return;
    if (!launchTrack) {
      setState(() {
        _showingOnboarding = false;
        _showingOnboardingBanner = false;
      });
      return;
    }
    _showingOnboardingBanner = false;
    switch (skill) {
      case OnboardingSkillLevel.beginner:
        setState(() {
          _clearOverlays();
          _activeTab = _StudioPanelTab.learn;
        });
      case OnboardingSkillLevel.intermediate:
        _openOpeningRepertoire();
      case OnboardingSkillLevel.advanced:
        _openPrepNotebook();
    }
  }

  Future<String?> _fenForSamplePgn(String pgn) async {
    final StudioBridge bridge = _resolveBridge();
    final PgnSessionCreatedDto created = await bridge.parsePgn(pgn);
    try {
      return created.snapshot.fen;
    } finally {
      await bridge.destroySession(created.sessionId);
    }
  }

  Future<void> _exportPrepOpeningToFsrs(
    String targetOpponent,
    OpponentOpeningStatDto stat,
  ) async {
    final String? fen = await _fenForSamplePgn(stat.samplePgn);
    if (fen == null || !mounted) return;
    final AdaptiveTrainingController adaptive = _ensureAdaptiveController();
    final String slug = targetOpponent
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final String cardId =
        'prep:${slug.isEmpty ? "opponent" : slug}_${stat.lineSan.hashCode.abs()}';
    await adaptive.upsertCustomDrillCard(
      cardId: cardId,
      title: 'Prep vs $targetOpponent: ${stat.lineSan}',
      prompt:
          'Practice against $targetOpponent (${stat.gamesCount}g, score ${stat.scorePct.toStringAsFixed(1)}%).',
      fen: fen,
      phase: GamePhaseBucketDto.opening,
      motif: 'opponent_prep',
    );
    if (mounted) {
      setState(() {
        _actionFeedback = 'Exported "${stat.lineSan}" to FSRS Drills.';
      });
    }
  }

  Future<void> _exportAllPrepOpeningsToFsrs(
    OpponentPgnDossierDto dossier,
  ) async {
    int count = 0;
    for (final OpponentOpeningStatDto stat in dossier.topOpenings) {
      final String? fen = await _fenForSamplePgn(stat.samplePgn);
      if (fen == null || !mounted) continue;
      final AdaptiveTrainingController adaptive = _ensureAdaptiveController();
      final String slug = dossier.targetOpponent
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
          .replaceAll(RegExp(r'^_+|_+$'), '');
      final String cardId =
          'prep:${slug.isEmpty ? "opponent" : slug}_${stat.lineSan.hashCode.abs()}';
      await adaptive.upsertCustomDrillCard(
        cardId: cardId,
        title: 'Prep vs ${dossier.targetOpponent}: ${stat.lineSan}',
        prompt:
            'Practice against ${dossier.targetOpponent} (${stat.gamesCount}g, ${stat.scorePct.toStringAsFixed(1)}%).',
        fen: fen,
        phase: GamePhaseBucketDto.opening,
        motif: 'opponent_prep',
      );
      count += 1;
    }
    if (mounted && count > 0) {
      _openAdaptiveDashboard();
    }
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

  void _openEngineManager() {
    setState(() {
      _clearOverlays();
      _showingEngineManager = true;
    });
  }

  void _openWorkspaceHub() {
    setState(() {
      final bool wasOpen = _showingWorkspaceHub;
      _clearOverlays();
      _showingWorkspaceHub = !wasOpen;
    });
  }

  Future<void> _openQuickThemePicker() async {
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setDialogState) {
            final StudioBoardTheme theme = _theme;
            return AlertDialog(
              key: const ValueKey<String>('quick_theme_picker_dialog'),
              backgroundColor: theme.panelSurface,
              title: Row(
                children: <Widget>[
                  Icon(Icons.palette_outlined, color: theme.previewBorder, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Board Themes & Piece Styles',
                      style: TextStyle(
                        color: theme.panelText,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey<String>('quick_theme_picker_close'),
                    icon: Icon(Icons.close, color: theme.panelText, size: 18),
                    onPressed: () => Navigator.of(dialogContext).pop(),
                  ),
                ],
              ),
              content: SizedBox(
                width: 520,
                child: SingleChildScrollView(
                  child: BoardThemePicker(
                    activeTheme: theme,
                    selectedPreset: _selectedThemePreset,
                    selectedPieceStyle: _pieceStyle,
                    onPresetSelected: (BoardThemePreset preset) {
                      setState(() {
                        _selectedThemePreset = preset;
                      });
                      setDialogState(() {});
                      unawaited(_themeController.setBoardPreset(preset));
                    },
                    onPieceStyleSelected: (VectorPieceStyle style) {
                      setState(() {
                        _pieceStyle = style;
                      });
                      setDialogState(() {});
                      unawaited(_themeController.setPieceStyle(style));
                    },
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  AppThemeController get _themeController =>
      widget.themeController ??
      (_ownedThemeController ??= AppThemeController(
        database: widget.database,
        initialBoardPreset: widget.initialTheme,
        initialPieceStyle: widget.initialPieceStyle,
        initialCoordinateMode: widget.initialCoordinateMode,
        initialAnimationSpeed: widget.initialAnimationSpeed,
        initialVisualClarity: widget.initialVisualClarity,
      ));

  void _syncFromThemeController() {
    final AppThemeController tc = _themeController;
    _selectedThemePreset = tc.boardPreset;
    _pieceStyle = tc.pieceStyle;
    _coordinateMode = tc.coordinateMode;
    _animationSpeed = tc.animationSpeed;
    _visualClarityMode = tc.visualClarityMode;
    _blindfoldHidePieces = tc.blindfoldHidePieces;
    _soundService.setPreset(tc.soundTheme);
  }

  void _onThemeControllerChanged() {
    if (!mounted) return;
    setState(_syncFromThemeController);
  }

  @override
  void initState() {
    super.initState();
    final WorkspaceWindowConfig winCfg = readInitialWorkspaceWindowConfig();
    _windowRole = widget.initialWindowRole ?? winCfg.role;
    _companionInitialFen = winCfg.initialFen;
    _ownedSoundService ??= widget.soundService == null
        ? BoardSoundService()
        : null;
    _syncFromThemeController();
    _themeController.addListener(_onThemeControllerChanged);
    _soundService.addListener(_onServiceChanged);
    widget.engineController?.addListener(_onServiceChanged);
    widget.playController?.addListener(_onServiceChanged);
    widget.labsController?.addListener(_onServiceChanged);
    widget.repertoireController?.addListener(_onServiceChanged);
    widget.masterGamesController?.addListener(_onServiceChanged);
    widget.prepNotebookController?.addListener(_onServiceChanged);
    widget.adaptiveController?.addListener(_onServiceChanged);
    widget.storageController?.addListener(_onServiceChanged);
    widget.videoController?.addListener(_onServiceChanged);
    if (widget.database != null && widget.engineController == null) {
      unawaited(_engineController.loadSavedConfig());
    }
    _windowSyncUnsub = subscribeCompanionFen(_handleCompanionFenSync);
    unawaited(_loadOnboardingPreference());
    _initSession();
  }

  @override
  void didUpdateWidget(covariant StudioShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialWindowRole != null &&
        widget.initialWindowRole != oldWidget.initialWindowRole) {
      _windowRole = widget.initialWindowRole!;
      _fullscreenBoardMode = false;
      _detachedWorkspaceMode = false;
    }
    if (widget.initialSnapshot?.fen != oldWidget.initialSnapshot?.fen) {
      _coachArrows = const <BoardArrowSpec>[];
      _lastCoachArrowsFen = widget.initialSnapshot?.fen;
      _lastCoachArrowsEpoch = widget.initialSnapshot?.epoch;
    }
  }

  Future<void> _handleCompanionFenSync(String fen, String senderId) async {
    if (!mounted || senderId == _windowSyncSenderId) return;
    final String cleanFen = fen.trim();
    if (cleanFen.isEmpty || cleanFen == _snapshot?.fen) return;
    final GameSessionController? ctrl = _activeController;
    if (ctrl == null) return;
    _lastBroadcastFen = cleanFen;
    try {
      await ctrl.initialize(fen: cleanFen);
    } catch (_) {}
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
      unawaited(_autoConnectWebEngine());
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
      await controller.initialize(fen: _companionInitialFen);
      _scheduleEngineForCurrentSnapshot();
      unawaited(_autoConnectWebEngine());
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

  Future<void> _autoConnectWebEngine() async {
    if (!kIsWeb ||
        _autoWebEngineAttempted ||
        widget.engineController != null ||
        widget.initialSnapshot != null) {
      return;
    }
    _autoWebEngineAttempted = true;
    if (widget.database != null) {
      await _engineController.loadSavedConfig();
    }
    if (!mounted || _engineController.isAvailable) return;
    final bool ok = await _engineController.connect();
    if (ok && mounted) {
      _scheduleEngineForCurrentSnapshot();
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
    final BoardSnapshotDto? snap = _snapshot;
    if (snap?.fen != _lastCoachArrowsFen || snap?.epoch != _lastCoachArrowsEpoch) {
      _lastCoachArrowsFen = snap?.fen;
      _lastCoachArrowsEpoch = snap?.epoch;
      _coachArrows = const <BoardArrowSpec>[];
    }
    if (snap != null && snap.fen != _lastBroadcastFen) {
      _lastBroadcastFen = snap.fen;
      broadcastCompanionFen(snap.fen, _windowSyncSenderId);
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
        _coachArrows = const <BoardArrowSpec>[];
        _lastCoachArrowsFen = requestedFen;
        _lastCoachArrowsEpoch = snap.epoch;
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
        limit: kIsWeb ? const MoveTimeLimitDto(750) : const DepthLimitDto(14),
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
    widget.videoController?.removeListener(_onServiceChanged);
    _ownedVideoController?.removeListener(_onServiceChanged);
    _ownedVideoController?.dispose();
    widget.themeController?.removeListener(_onThemeControllerChanged);
    _ownedThemeController?.removeListener(_onThemeControllerChanged);
    _ownedThemeController?.dispose();
    _ownedFrameMonitor?.dispose();
    _windowSyncUnsub?.call();
    _windowSyncUnsub = null;
    _boardFocusNode.dispose();
    _quickMoveFocusNode.dispose();
    _quickMoveController.dispose();
    super.dispose();
  }

  StudioBoardTheme get _theme => _themeController.resolvedBoardTheme();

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

  Future<void> _previewEngineLine(PvLineDto line) async {
    final GameSessionController? ctrl = _activeController;
    if (!mounted || ctrl == null || line.uciMoves.isEmpty) return;
    _stopReplay();
    final List<PreviewMoveIntentDto> intents = <PreviewMoveIntentDto>[];
    for (final String uci in line.uciMoves.take(6)) {
      if (uci.length < 4) break;
      PieceKindDto? promo;
      if (uci.length >= 5) {
        promo = switch (uci[4]) {
          'q' => PieceKindDto.queen,
          'r' => PieceKindDto.rook,
          'b' => PieceKindDto.bishop,
          'n' => PieceKindDto.knight,
          _ => null,
        };
      }
      intents.add(
        PreviewMoveIntentDto(
          from: uci.substring(0, 2),
          to: uci.substring(2, 4),
          promotion: promo,
        ),
      );
    }
    if (intents.isEmpty) return;
    try {
      await ctrl.enterPreview(intents);
      if (mounted) {
        setState(() {
          _actionFeedback = null;
          _isPeekingBefore = false;
        });
      }
    } on BridgeException catch (e) {
      if (mounted) {
        setState(() {
          _actionFeedback = e.message;
        });
      }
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
    final bool next = !_visualClarityMode;
    setState(() {
      _visualClarityMode = next;
      if (next) {
        _fullscreenBoardMode = false;
        _detachedWorkspaceMode = false;
      }
    });
    unawaited(_themeController.setVisualClarityMode(next));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _boardFocusNode.requestFocus();
    });
  }

  void _toggleFullscreenBoard() {
    setState(() {
      _fullscreenBoardMode = !_fullscreenBoardMode;
      if (_fullscreenBoardMode) {
        _detachedWorkspaceMode = false;
        if (_visualClarityMode) {
          _visualClarityMode = false;
          unawaited(_themeController.setVisualClarityMode(false));
        }
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _boardFocusNode.requestFocus();
    });
  }

  void _toggleDetachedWorkspace() {
    setState(() {
      _detachedWorkspaceMode = !_detachedWorkspaceMode;
      _detachedWorkspaceMinimized = false;
      if (_detachedWorkspaceMode) {
        _fullscreenBoardMode = false;
        _windowRole = StudioWindowRole.studio;
        if (_visualClarityMode) {
          _visualClarityMode = false;
          unawaited(_themeController.setVisualClarityMode(false));
        }
      }
    });
  }

  void _resetSplitPaneFraction() {
    setState(() {
      _desktopPanelFraction = null;
      _tabletPanelFraction = null;
      _draggingSplitDivider = false;
    });
  }

  void _handleWorkspaceLayoutSelection(String choice) {
    switch (choice) {
      case 'split_default':
        setState(() {
          _windowRole = StudioWindowRole.studio;
          _fullscreenBoardMode = false;
          _detachedWorkspaceMode = false;
          _desktopPanelFraction = null;
          _tabletPanelFraction = null;
        });
      case 'split_compact':
        setState(() {
          _windowRole = StudioWindowRole.studio;
          _fullscreenBoardMode = false;
          _detachedWorkspaceMode = false;
          _desktopPanelFraction = 0.32;
          _tabletPanelFraction = 0.34;
        });
      case 'split_wide':
        setState(() {
          _windowRole = StudioWindowRole.studio;
          _fullscreenBoardMode = false;
          _detachedWorkspaceMode = false;
          _desktopPanelFraction = 0.54;
          _tabletPanelFraction = 0.52;
        });
      case 'detach_floating':
        _toggleDetachedWorkspace();
      case 'popout_inspector':
        _launchCompanionWindow(StudioWindowRole.inspectorOnly);
      case 'popout_board':
        _launchCompanionWindow(StudioWindowRole.boardOnly);
      case 'fullscreen':
        _toggleFullscreenBoard();
    }
  }

  void _launchCompanionWindow(StudioWindowRole role) {
    final String? fen = _snapshot?.fen;
    if (supportsBrowserPopoutWindow) {
      final bool opened = openBrowserCompanionWindow(role: role, fen: fen);
      if (opened) {
        setState(() {
          if (role == StudioWindowRole.inspectorOnly) {
            _windowRole = StudioWindowRole.boardOnly;
          }
          _actionFeedback =
              'Companion window launched for second display (live synced).';
        });
        return;
      }
    }
    setState(() {
      _fullscreenBoardMode = false;
      _detachedWorkspaceMode = true;
      _detachedWorkspaceMinimized = false;
      _actionFeedback = role == StudioWindowRole.inspectorOnly
          ? 'Browser popup blocked or desktop host: switched to Detached Floating Workspace.'
          : 'Switched to Detached Multi-Pane Overlay.';
    });
  }

  KeyEventResult _handleShellKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (_quickMoveFocusNode.hasFocus) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.keyV) {
      _toggleVisualClarity();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.keyF) {
      _toggleFullscreenBoard();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.escape &&
        (_fullscreenBoardMode ||
            _visualClarityMode ||
            _detachedWorkspaceMode)) {
      setState(() {
        _fullscreenBoardMode = false;
        _detachedWorkspaceMode = false;
        if (_visualClarityMode) {
          _visualClarityMode = false;
          unawaited(_themeController.setVisualClarityMode(false));
        }
      });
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
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints shellConstraints) {
            final bool isWideShell = shellConstraints.maxWidth >= 600.0;
            return Scaffold(
              backgroundColor: theme.workspaceBackground,
              appBar: (_visualClarityMode || _fullscreenBoardMode)
                  ? null
                  : AppBar(
                  backgroundColor: theme.panelSurface,
                  foregroundColor: theme.panelText,
                  elevation: 0,
                  titleSpacing: 12,
                  title: Text(
                    switch (_windowRole) {
                      StudioWindowRole.boardOnly =>
                        'Chess Mastery Studio — Board Window',
                      StudioWindowRole.inspectorOnly =>
                        'Chess Mastery Studio — Workspace Window',
                      StudioWindowRole.studio => 'Chess Mastery Studio',
                    },
                    overflow: TextOverflow.ellipsis,
                  ),
                  actions: <Widget>[
                    if (_windowRole != StudioWindowRole.studio)
                      IconButton(
                        key: const ValueKey<String>(
                          'restore_studio_window_button',
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 44,
                          minHeight: 44,
                        ),
                        style: const ButtonStyle(
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        padding: const EdgeInsets.all(8),
                        tooltip: 'Dock Back to Split Studio',
                        onPressed: () => setState(() {
                          _windowRole = StudioWindowRole.studio;
                        }),
                        icon: Icon(
                          Icons.view_column_rounded,
                          color: theme.previewBorder,
                        ),
                      ),
                    IconButton(
                      key: const ValueKey<String>(
                        'quick_theme_picker_button',
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 44,
                      ),
                      style: const ButtonStyle(
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      padding: const EdgeInsets.all(8),
                      tooltip: 'Quick Board Theme & Piece Style (36 Themes)',
                      onPressed: _openQuickThemePicker,
                      icon: Icon(
                        Icons.palette_outlined,
                        color: theme.previewBorder,
                      ),
                    ),
                    IconButton(
                      key: const ValueKey<String>(
                        'open_workspace_hub_appbar_button',
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 44,
                      ),
                      style: const ButtonStyle(
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      padding: const EdgeInsets.all(8),
                      tooltip: 'Workspace Hub — All Studios',
                      onPressed: _openWorkspaceHub,
                      icon: Icon(
                        Icons.grid_view_rounded,
                        color: _showingWorkspaceHub
                            ? theme.previewBorder
                            : theme.panelText,
                      ),
                    ),
                    IconButton(
                      key: const ValueKey<String>(
                        'open_engine_manager_appbar_button',
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 44,
                      ),
                      style: const ButtonStyle(
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      padding: const EdgeInsets.all(8),
                      tooltip: _engineController.isAvailable
                          ? 'Engine Online — Open Engine Manager'
                          : 'Engine Offline — Configure Stockfish',
                      onPressed: _openEngineManager,
                      icon: Icon(
                        Icons.memory_rounded,
                        color: _engineController.isAvailable
                            ? Colors.greenAccent
                            : theme.panelText,
                      ),
                    ),
                    if (_windowRole == StudioWindowRole.studio &&
                        isWideShell) ...<Widget>[
                      IconButton(
                        key: const ValueKey<String>('detach_workspace_button'),
                        constraints: const BoxConstraints(
                          minWidth: 44,
                          minHeight: 44,
                        ),
                        style: const ButtonStyle(
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        padding: const EdgeInsets.all(8),
                        tooltip: _detachedWorkspaceMode
                            ? 'Dock Workspace Panel (Esc)'
                            : 'Detach Floating Workspace Panel',
                        onPressed: _toggleDetachedWorkspace,
                        icon: Icon(
                          _detachedWorkspaceMode
                              ? Icons.dock_rounded
                              : Icons.picture_in_picture_alt_rounded,
                          color: _detachedWorkspaceMode
                              ? theme.previewBorder
                              : theme.panelText,
                        ),
                      ),
                      PopupMenuButton<String>(
                        key: const ValueKey<String>(
                          'workspace_layout_menu_button',
                        ),
                        tooltip: 'Split-Pane & Multi-Monitor Layouts',
                        padding: const EdgeInsets.all(8),
                        constraints: const BoxConstraints(
                          minWidth: 44,
                          minHeight: 44,
                        ),
                        icon: Icon(
                          Icons.view_sidebar_outlined,
                          color: (_desktopPanelFraction != null ||
                                  _tabletPanelFraction != null)
                              ? theme.previewBorder
                              : theme.panelText,
                        ),
                        onSelected: _handleWorkspaceLayoutSelection,
                        itemBuilder: (BuildContext context) =>
                            <PopupMenuEntry<String>>[
                          const PopupMenuItem<String>(
                            value: 'split_default',
                            child: Text('Split Studio: Balanced (Reset)'),
                          ),
                          const PopupMenuItem<String>(
                            value: 'split_compact',
                            child: Text('Split Studio: Focus Board (32% Panel)'),
                          ),
                          const PopupMenuItem<String>(
                            value: 'split_wide',
                            child: Text('Split Studio: Wide Workspace (54% Panel)'),
                          ),
                          const PopupMenuDivider(),
                          PopupMenuItem<String>(
                            value: 'detach_floating',
                            child: Text(
                              _detachedWorkspaceMode
                                  ? 'Dock Floating Panel'
                                  : 'Detach Floating Workspace Panel',
                            ),
                          ),
                          const PopupMenuItem<String>(
                            value: 'popout_inspector',
                            child: Text('Pop Out Workspace (Second Monitor)'),
                          ),
                          const PopupMenuItem<String>(
                            value: 'popout_board',
                            child: Text('Pop Out Companion Board Window'),
                          ),
                          const PopupMenuItem<String>(
                            value: 'fullscreen',
                            child: Text('Fullscreen Board (F)'),
                          ),
                        ],
                      ),
                    ],
                    IconButton(
                      key: const ValueKey<String>('fullscreen_board_toggle'),
                      constraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 44,
                      ),
                      style: const ButtonStyle(
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      padding: const EdgeInsets.all(8),
                      tooltip: 'Fullscreen Board (F)',
                      onPressed: _toggleFullscreenBoard,
                      icon: const Icon(Icons.fullscreen_rounded),
                    ),
                    IconButton(
                      key: const ValueKey<String>('visual_clarity_toggle'),
                      constraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 44,
                      ),
                      style: const ButtonStyle(
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      padding: const EdgeInsets.all(8),
                      tooltip: 'Visual Clarity Mode (V)',
                      onPressed: _toggleVisualClarity,
                      icon: const Icon(Icons.visibility_off_outlined),
                    ),
                    IconButton(
                      key: const ValueKey<String>('flip_board_button'),
                      constraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 44,
                      ),
                      style: const ButtonStyle(
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      padding: const EdgeInsets.all(8),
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
                    const SizedBox(width: 8),
                  ],
                ),
                  body: SafeArea(
                    child: LayoutBuilder(
                      builder:
                          (BuildContext context, BoxConstraints constraints) {
                        final StudioBreakpoint breakpoint =
                            StudioBreakpoint.fromWidth(
                          constraints.maxWidth,
                        );
                        return _buildBody(
                          context,
                          constraints,
                          breakpoint,
                          theme,
                        );
                      },
                    ),
                  ),
                );
              },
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

    if (_fullscreenBoardMode) {
      return _buildFullscreenBoardLayout(constraints, theme, snapshot);
    }

    if (_windowRole == StudioWindowRole.boardOnly) {
      return _buildCompanionBoardOnlyLayout(constraints, theme, snapshot);
    }

    if (_windowRole == StudioWindowRole.inspectorOnly) {
      return _buildCompanionInspectorOnlyLayout(constraints, theme, snapshot);
    }

    if (_detachedWorkspaceMode && breakpoint != StudioBreakpoint.mobile) {
      return _buildDetachedWorkspaceLayout(constraints, theme, snapshot);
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
              style: FilledButton.styleFrom(
                minimumSize: const Size(44, 44),
              ),
              onPressed: _toggleVisualClarity,
              icon: const Icon(Icons.visibility_outlined, size: 18),
              label: const Text('Clarity (V)'),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFullscreenBoardLayout(
    BoxConstraints constraints,
    StudioBoardTheme theme,
    BoardSnapshotDto snapshot,
  ) {
    final PlayModeController? play = _playController;
    final bool showClock =
        play != null && play.isPlayingGame && play.clock.isTimed;
    return Padding(
      key: const ValueKey<String>('studio_fullscreen_board_view'),
      padding: const EdgeInsets.all(10),
      child: Column(
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Flexible(
                child: Text(
                  _fullscreenBoardMode ? 'Fullscreen Board' : '',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: theme.panelText,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
              Wrap(
                spacing: 8,
                children: <Widget>[
                  IconButton(
                    key: const ValueKey<String>('fullscreen_flip_button'),
                    constraints: const BoxConstraints(
                      minWidth: 44,
                      minHeight: 44,
                    ),
                    tooltip: 'Flip Board',
                    onPressed: () => setState(() => _flipped = !_flipped),
                    icon: Icon(Icons.swap_vert_rounded, color: theme.panelText),
                  ),
                  FilledButton.tonalIcon(
                    key: const ValueKey<String>('exit_fullscreen_board_button'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(44, 44),
                    ),
                    onPressed: _toggleFullscreenBoard,
                    icon: const Icon(Icons.fullscreen_exit_rounded, size: 18),
                    label: const Text('Exit (F)'),
                  ),
                ],
              ),
            ],
          ),
          if (showClock) ...<Widget>[
            const SizedBox(height: 4),
            SizedBox(
              width: math.max(0.0, math.min(constraints.maxWidth - 20.0, 720.0)),
              child: PlayClockBar(
                clock: play.clock,
                humanColor: play.humanColor,
                theme: theme,
              ),
            ),
          ],
          const SizedBox(height: 6),
          Expanded(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints inner) {
                const double evalReserve = 36.0;
                final double boardExtent = math.max(
                  0.0,
                  math.min(inner.maxWidth - evalReserve, inner.maxHeight),
                );
                return Center(
                  child: Row(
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
                      const SizedBox(width: 8),
                      SizedBox.square(
                        dimension: boardExtent,
                        child: _buildBoard(theme, snapshot),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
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
    final GameSessionController? controller = _activeController;
    final bool hasSession = controller != null && controller.isInitialized;
    final bool isLandscapeOrientation =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final bool isLandscapeShort =
        (isLandscapeOrientation || constraints.maxHeight < 360.0) &&
        constraints.maxHeight < 460.0 &&
        constraints.maxWidth > constraints.maxHeight;

    if (isLandscapeShort) {
      final double landscapeBoard = math.max(
        112.0,
        math.min(
          constraints.maxHeight - (showClock ? 92.0 : 44.0),
          constraints.maxWidth * 0.44,
        ),
      );
      return Padding(
        key: const ValueKey<String>('studio_layout_mobile'),
        padding: const EdgeInsets.all(10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (showClock) ...<Widget>[
                  SizedBox(
                    width: landscapeBoard + 34,
                    child: PlayClockBar(
                      clock: play.clock,
                      humanColor: play.humanColor,
                      theme: theme,
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SizedBox(
                      height: landscapeBoard,
                      child: EvalBarWidget(
                        evaluation: _engineController.latestEvaluation,
                        status: _engineController.status,
                        theme: theme,
                        flipped: _flipped,
                      ),
                    ),
                    const SizedBox(width: 6),
                    SizedBox.square(
                      key: const ValueKey<String>('mobile_pinned_board_box'),
                      dimension: landscapeBoard,
                      child: _buildBoard(theme, snapshot),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildMobileScrollableWorkspace(
                theme,
                snapshot,
                hasSession,
              ),
            ),
          ],
        ),
      );
    }

    final double headerChrome = showClock ? 128.0 : 80.0;
    const double minWorkspaceReserve = 190.0;
    final double availableForBoard = math.max(
      112.0,
      constraints.maxHeight - headerChrome - minWorkspaceReserve,
    );
    final double maxBoardExtent = math.min(
      constraints.maxWidth - 24.0,
      availableForBoard,
    );
    final double minBoardExtent = math.min(132.0, maxBoardExtent);
    final double compactCeiling = math.min(maxBoardExtent, 180.0);
    final double boardExtent = _mobileBoardCompact
        ? compactCeiling.clamp(minBoardExtent, maxBoardExtent)
        : (constraints.maxHeight * _mobileBoardFraction).clamp(
            minBoardExtent,
            maxBoardExtent,
          );

    return Column(
      key: const ValueKey<String>('studio_layout_mobile'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (showClock) ...<Widget>[
                PlayClockBar(
                  clock: play.clock,
                  humanColor: play.humanColor,
                  theme: theme,
                ),
                const SizedBox(height: 6),
              ],
              EvalBarWidget(
                evaluation: _engineController.latestEvaluation,
                status: _engineController.status,
                theme: theme,
                flipped: _flipped,
                horizontal: true,
              ),
              const SizedBox(height: 6),
              Center(
                child: SizedBox.square(
                  key: const ValueKey<String>('mobile_pinned_board_box'),
                  dimension: boardExtent,
                  child: _buildBoard(theme, snapshot),
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: <Widget>[
                  Expanded(
                    child: GestureDetector(
                      key: const ValueKey<String>('mobile_board_resize_handle'),
                      behavior: HitTestBehavior.opaque,
                      onVerticalDragUpdate: (DragUpdateDetails details) {
                        if (constraints.maxHeight <= 0) return;
                        setState(() {
                          _mobileBoardCompact = false;
                          _mobileBoardFraction =
                              (_mobileBoardFraction +
                                      (details.delta.dy / constraints.maxHeight))
                                  .clamp(0.24, 0.56);
                        });
                      },
                      child: Container(
                        height: 44,
                        alignment: Alignment.center,
                        child: Container(
                          width: 44,
                          height: 4,
                          decoration: BoxDecoration(
                            color: theme.panelText.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ),
                  ),
                  TextButton.icon(
                    key: const ValueKey<String>('mobile_board_compact_toggle'),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(44, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () {
                      setState(() {
                        _mobileBoardCompact = !_mobileBoardCompact;
                      });
                    },
                    icon: Icon(
                      _mobileBoardCompact
                          ? Icons.open_in_full_rounded
                          : Icons.close_fullscreen_rounded,
                      size: 16,
                    ),
                    label: Text(
                      _mobileBoardCompact ? 'Expand' : 'Compact',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 2, 12, 10),
            child: _buildMobileScrollableWorkspace(
              theme,
              snapshot,
              hasSession,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTrackedScrollBox({
    required String scrollKey,
    required Widget child,
  }) {
    return _WorkspaceScrollBox(
      key: ValueKey<String>('tracked_scroll_$scrollKey'),
      initialOffset: _workspaceScrollOffsets[scrollKey] ?? 0.0,
      onOffsetChanged: (double offset) {
        _workspaceScrollOffsets[scrollKey] = offset;
      },
      child: child,
    );
  }

  Widget _buildMobileScrollableWorkspace(
    StudioBoardTheme theme,
    BoardSnapshotDto snapshot,
    bool hasSession,
  ) {
    final List<Widget> navItems = _buildUnifiedPrimaryNavItems(
      theme,
      hasSession,
    );
    return Container(
      key: const ValueKey<String>('mobile_workspace_container'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.panelSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.previewBorder.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SingleChildScrollView(
            key: const ValueKey<String>('mobile_pinned_tab_strip'),
            scrollDirection: Axis.horizontal,
            child: Row(
              key: const ValueKey<String>('primary_nav_bar'),
              children: <Widget>[
                for (int i = 0; i < navItems.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(width: 8),
                  navItems[i],
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: _buildTrackedScrollBox(
              scrollKey: 'mobile_${_activeWorkspaceViewKey()}',
              child: _buildInspectorActiveContent(theme, snapshot),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVerticalSplitDivider({
    required double width,
    required double availableSpan,
    required StudioBoardTheme theme,
    required String keyPrefix,
    required void Function(double deltaPanelFraction) onDeltaFraction,
  }) {
    return MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      child: Semantics(
        label: 'Drag to resize chessboard and workspace panels, double-tap to reset',
        slider: true,
        child: GestureDetector(
          key: ValueKey<String>('${keyPrefix}_split_divider'),
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (_) =>
              setState(() => _draggingSplitDivider = true),
          onHorizontalDragEnd: (_) =>
              setState(() => _draggingSplitDivider = false),
          onHorizontalDragCancel: () =>
              setState(() => _draggingSplitDivider = false),
          onHorizontalDragUpdate: (DragUpdateDetails details) {
            if (availableSpan <= 0) return;
            onDeltaFraction(-details.delta.dx / availableSpan);
          },
          onDoubleTap: _resetSplitPaneFraction,
          child: SizedBox(
            width: width,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                width: _draggingSplitDivider ? 5 : 4,
                height: _draggingSplitDivider ? 68 : 52,
                decoration: BoxDecoration(
                  color: _draggingSplitDivider
                      ? theme.previewBorder
                      : theme.panelText.withValues(alpha: 0.28),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCompanionBoardOnlyLayout(
    BoxConstraints constraints,
    StudioBoardTheme theme,
    BoardSnapshotDto snapshot,
  ) {
    final PlayModeController? play = _playController;
    final bool showClock =
        play != null && play.isPlayingGame && play.clock.isTimed;
    return Padding(
      key: const ValueKey<String>('studio_companion_board_view'),
      padding: const EdgeInsets.all(16),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints inner) {
          final double clockReserve = showClock ? 58.0 : 0.0;
          const double evalReserve = 40.0;
          final double boardExtent = math.max(
            200.0,
            math.min(inner.maxWidth - evalReserve, inner.maxHeight - clockReserve),
          );
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (showClock) ...<Widget>[
                  SizedBox(
                    width: boardExtent + 38,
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
          );
        },
      ),
    );
  }

  Widget _buildCompanionInspectorOnlyLayout(
    BoxConstraints constraints,
    StudioBoardTheme theme,
    BoardSnapshotDto snapshot,
  ) {
    return Padding(
      key: const ValueKey<String>('studio_companion_inspector_view'),
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: _buildSideInspectorPanel(
            theme,
            snapshot,
            scrollPrefix: 'companion',
          ),
        ),
      ),
    );
  }

  Widget _buildDetachedWorkspaceLayout(
    BoxConstraints constraints,
    StudioBoardTheme theme,
    BoardSnapshotDto snapshot,
  ) {
    final double maxW = math.max(320.0, constraints.maxWidth - 24.0);
    final double maxH = math.max(240.0, constraints.maxHeight - 24.0);
    final double targetW = _detachedWindowSize.width.clamp(320.0, maxW);
    final double targetH = _detachedWorkspaceMinimized
        ? 46.0
        : _detachedWindowSize.height.clamp(240.0, maxH);
    final Offset defaultOrigin = Offset(
      math.max(12.0, constraints.maxWidth - targetW - 16.0),
      16.0,
    );
    final Offset rawOffset = _detachedWindowOffset ?? defaultOrigin;
    final double safeLeft = rawOffset.dx.clamp(
      8.0,
      math.max(8.0, constraints.maxWidth - targetW - 8.0),
    );
    final double safeTop = rawOffset.dy.clamp(
      8.0,
      math.max(8.0, constraints.maxHeight - targetH - 8.0),
    );

    return Stack(
      key: const ValueKey<String>('studio_layout_detached'),
      children: <Widget>[
        _buildCompanionBoardOnlyLayout(constraints, theme, snapshot),
        Positioned(
          left: safeLeft,
          top: safeTop,
          width: targetW,
          height: targetH,
          child: Material(
            key: const ValueKey<String>('detached_workspace_window'),
            elevation: 14,
            borderRadius: BorderRadius.circular(14),
            color: theme.panelSurface,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: theme.previewBorder.withValues(alpha: 0.7),
                  width: 1.4,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  MouseRegion(
                    cursor: SystemMouseCursors.move,
                    child: GestureDetector(
                      key: const ValueKey<String>('detached_workspace_drag_bar'),
                      behavior: HitTestBehavior.opaque,
                      onPanUpdate: (DragUpdateDetails details) {
                        setState(() {
                          final Offset current =
                              _detachedWindowOffset ?? Offset(safeLeft, safeTop);
                          _detachedWindowOffset = Offset(
                            (current.dx + details.delta.dx).clamp(
                              8.0,
                              math.max(8.0, constraints.maxWidth - targetW - 8.0),
                            ),
                            (current.dy + details.delta.dy).clamp(
                              8.0,
                              math.max(8.0, constraints.maxHeight - targetH - 8.0),
                            ),
                          );
                        });
                      },
                      child: Container(
                        height: 42,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: theme.workspaceBackground.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.vertical(
                            top: const Radius.circular(13),
                            bottom: _detachedWorkspaceMinimized
                                ? const Radius.circular(13)
                                : Radius.zero,
                          ),
                        ),
                        child: Row(
                          children: <Widget>[
                            Icon(
                              Icons.drag_indicator_rounded,
                              size: 16,
                              color: theme.panelText.withValues(alpha: 0.75),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Workspace Studio (Detached)',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: theme.panelText,
                                ),
                              ),
                            ),
                            IconButton(
                              key: const ValueKey<String>(
                                'detached_workspace_minimize_button',
                              ),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 32,
                                minHeight: 32,
                              ),
                              tooltip: _detachedWorkspaceMinimized
                                  ? 'Expand Floating Panel'
                                  : 'Minimize Floating Panel',
                              onPressed: () => setState(() {
                                _detachedWorkspaceMinimized =
                                    !_detachedWorkspaceMinimized;
                              }),
                              icon: Icon(
                                _detachedWorkspaceMinimized
                                    ? Icons.open_in_full_rounded
                                    : Icons.minimize_rounded,
                                size: 16,
                                color: theme.panelText,
                              ),
                            ),
                            TextButton.icon(
                              key: const ValueKey<String>(
                                'dock_workspace_button',
                              ),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                minimumSize: const Size(44, 32),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: () => setState(() {
                                _detachedWorkspaceMode = false;
                                _detachedWorkspaceMinimized = false;
                              }),
                              icon: Icon(
                                Icons.dock_rounded,
                                size: 15,
                                color: theme.previewBorder,
                              ),
                              label: Text(
                                'Dock',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: theme.previewBorder,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (!_detachedWorkspaceMinimized)
                    Expanded(
                      child: Stack(
                        children: <Widget>[
                          _buildSideInspectorPanel(
                            theme,
                            snapshot,
                            scrollPrefix: 'detached',
                          ),
                          Positioned(
                            right: 4,
                            bottom: 4,
                            child: MouseRegion(
                              cursor: SystemMouseCursors.resizeUpLeftDownRight,
                              child: GestureDetector(
                                key: const ValueKey<String>(
                                  'detached_workspace_resize_grip',
                                ),
                                behavior: HitTestBehavior.opaque,
                                onPanUpdate: (DragUpdateDetails details) {
                                  setState(() {
                                    _detachedWindowSize = Size(
                                      (_detachedWindowSize.width +
                                              details.delta.dx)
                                          .clamp(320.0, maxW),
                                      (_detachedWindowSize.height +
                                              details.delta.dy)
                                          .clamp(240.0, maxH),
                                    );
                                  });
                                },
                                child: SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: Icon(
                                    Icons.south_east_rounded,
                                    size: 15,
                                    color: theme.panelText.withValues(
                                      alpha: 0.55,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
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
    const double horizontalPadding = 32.0;
    const double dividerWidth = 16.0;
    const double evalAndSpacerWidth = 44.0;
    final double availableSpan = math.max(
      240.0,
      constraints.maxWidth - horizontalPadding - dividerWidth - evalAndSpacerWidth,
    );
    final double defaultBoardRatio = constraints.maxWidth >= 720.0 ? 0.48 : 0.44;
    final double targetBoardCap = _tabletPanelFraction != null
        ? (availableSpan * (1.0 - _tabletPanelFraction!)).clamp(
            220.0,
            math.max(220.0, availableSpan - 260.0),
          )
        : constraints.maxWidth * defaultBoardRatio;
    final double boardExtent = math.max(
      220.0,
      math.min(
        constraints.maxHeight - (showClock ? 84 : 32),
        targetBoardCap,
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
                  width: boardExtent + 36,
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
          _buildVerticalSplitDivider(
            width: dividerWidth,
            availableSpan: availableSpan,
            theme: theme,
            keyPrefix: 'tablet',
            onDeltaFraction: (double deltaPanelFraction) {
              setState(() {
                final double base =
                    _tabletPanelFraction ?? (1.0 - defaultBoardRatio);
                _tabletPanelFraction =
                    (base + deltaPanelFraction).clamp(0.32, 0.56);
              });
            },
          ),
          Expanded(
            key: const ValueKey<String>('tablet_inspector_container'),
            child: _buildSideInspectorPanel(
              theme,
              snapshot,
              scrollPrefix: 'tablet',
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
    const double horizontalPadding = 40.0;
    const double evalAndSpacerWidth = 44.0;
    const double middleGap = 24.0;
    final double innerMaxWidth = math.min(
      math.max(0.0, constraints.maxWidth - horizontalPadding),
      1680.0,
    );
    final double minPanel = 340.0;
    final double maxPanel = math.max(minPanel, innerMaxWidth - 320.0);
    final double targetPanelWidth = _desktopPanelFraction != null
        ? (innerMaxWidth * _desktopPanelFraction!).clamp(minPanel, maxPanel)
        : (constraints.maxWidth * 0.36).clamp(420.0, 620.0);
    final double maxBoardWidth = math.max(
      240.0,
      innerMaxWidth - targetPanelWidth - evalAndSpacerWidth - middleGap,
    );
    final double boardExtent = math.max(
      240.0,
      math.min(
        constraints.maxHeight - (showClock ? 92.0 : 36.0),
        maxBoardWidth,
      ),
    );
    final double maxSafePanelWidth = math.max(
      320.0,
      innerMaxWidth - boardExtent - evalAndSpacerWidth - middleGap,
    );
    final double effectivePanelWidth = _desktopPanelFraction != null
        ? targetPanelWidth.clamp(320.0, maxSafePanelWidth)
        : math
            .min(640.0, math.max(targetPanelWidth, maxSafePanelWidth))
            .clamp(320.0, maxSafePanelWidth);
    return Padding(
      key: const ValueKey<String>('studio_layout_desktop'),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1680),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (showClock) ...<Widget>[
                      SizedBox(
                        width: boardExtent + 38,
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
              _buildVerticalSplitDivider(
                width: middleGap,
                availableSpan: innerMaxWidth,
                theme: theme,
                keyPrefix: 'desktop',
                onDeltaFraction: (double deltaPanelFraction) {
                  setState(() {
                    final double base = _desktopPanelFraction ??
                        (effectivePanelWidth / math.max(1.0, innerMaxWidth));
                    _desktopPanelFraction =
                        (base + deltaPanelFraction).clamp(0.28, 0.58);
                  });
                },
              ),
              SizedBox(
                key: const ValueKey<String>('desktop_inspector_container'),
                width: effectivePanelWidth,
                child: _buildSideInspectorPanel(
                  theme,
                  snapshot,
                  scrollPrefix: 'desktop',
                ),
              ),
            ],
          ),
        ),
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
    if (_showingVideoStudio) {
      final VideoExportController video = _ensureVideoController();
      final spec = video.currentPreviewSpec;
      final List<BoardArrowSpec> videoArrows = <BoardArrowSpec>[
        if (showArrows &&
            video.includeArrows &&
            spec?.arrowFrom != null &&
            spec?.arrowTo != null)
          BoardArrowSpec(
            from: spec!.arrowFrom!,
            to: spec.arrowTo!,
            layer: BoardArrowLayer.instructional,
            label: spec.san,
          ),
      ];
      return ChessBoardView(
        snapshot: video.previewSnapshot ?? snapshot,
        theme: theme,
        flipped: video.flipped,
        pieceStyle: _pieceStyle,
        coordinateMode: _coordinateMode,
        arrows: videoArrows,
        lastMoveFrom: spec?.fromSquare,
        lastMoveTo: spec?.toSquare,
        blindfoldHidePieces: _blindfoldHidePieces,
        animationSpeed: _animationSpeed,
        isPreviewMode: true,
        focusNode: _boardFocusNode,
      );
    }

    if (_showingMasterGames) {
      final MasterGamesController mg = _ensureMasterGamesController();
      final String? uci = mg.activeLastMoveUci;
      final String? fromSq =
          (uci != null && uci.length >= 4) ? uci.substring(0, 2) : null;
      final String? toSq =
          (uci != null && uci.length >= 4) ? uci.substring(2, 4) : null;
      return ChessBoardView(
        snapshot: mg.boardSnapshot ?? snapshot,
        theme: theme,
        flipped: _flipped,
        pieceStyle: _pieceStyle,
        coordinateMode: _coordinateMode,
        allLegalMoves:
            mg.canMakeBoardMove ? mg.legalMoves : const <LegalMoveDto>[],
        arrows: showArrows ? mg.boardArrows : const <BoardArrowSpec>[],
        transition: mg.currentTransition,
        lastMoveFrom: fromSq,
        lastMoveTo: toSq,
        blindfoldHidePieces: _blindfoldHidePieces,
        animationSpeed: _animationSpeed,
        isPreviewMode: mg.isWhatIfActive,
        focusNode: _boardFocusNode,
        onMoveIntent: mg.canMakeBoardMove ? mg.handleBoardMove : null,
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
    final LessonBoardPresentation? externalPresentation =
        (_showingAdaptiveDashboard && _adaptivePresentation != null)
            ? _adaptivePresentation
            : (_activeTab == _StudioPanelTab.learn &&
                    _lessonPresentation != null)
                ? _lessonPresentation
                : null;
    final bool isLessonMode = externalPresentation != null;
    final bool isPreviewOrPeek =
        !isLessonMode && ((controller?.preview.isActive ?? false) || _isPeekingBefore);
    final BoardSnapshotDto displaySnapshot = isLessonMode
        ? externalPresentation.snapshot
        : ((_isPeekingBefore && _beforeSnapshot != null)
              ? _beforeSnapshot!
              : snapshot);
    final bool canSubmitMoves = isLessonMode
        ? (externalPresentation.onExerciseMove != null)
        : (controller != null &&
              controller.isInitialized &&
              !_isPeekingBefore &&
              !_isReplaying);
    final List<LegalMoveDto> activeLegalMoves = isLessonMode
        ? externalPresentation.legalMoves
        : (_isPeekingBefore
              ? const <LegalMoveDto>[]
              : ((controller?.preview.isActive ?? false)
                    ? controller!.preview.activeLegalMoves
                    : (controller?.legalMoves ?? const <LegalMoveDto>[])));
    final CommittedTransitionDto? activeTransition = isLessonMode
        ? externalPresentation.transition
        : (_isPeekingBefore
              ? null
              : ((controller?.preview.isActive ?? false)
                    ? controller!.preview.lastTransition
                    : controller?.lastTransition));
    final List<BoardArrowSpec> activeArrows = !showArrows
        ? const <BoardArrowSpec>[]
        : (isLessonMode
              ? externalPresentation.arrows
              : (_activeTab == _StudioPanelTab.coach &&
                      _coachArrows.isNotEmpty)
                  ? _coachArrows
                  : _engineController.computeArrows());
    final Set<String> activeHighlights = !showHeatmap
        ? const <String>{}
        : (isLessonMode
              ? externalPresentation.highlights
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
                ? externalPresentation.onExerciseMove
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

  /// Consolidated primary navigation tier unifying workspace views and studios
  /// without duplicate `Play AI`/`Play`, `Academy`/`Learn`, or `AI Coach`/`Coach` rows.
  List<Widget> _buildUnifiedPrimaryNavItems(
    StudioBoardTheme theme,
    bool hasSession,
  ) {
    Widget studioPill({
      required String key,
      required IconData icon,
      required String label,
      required bool selected,
      required VoidCallback onTap,
    }) {
      return ActionChip(
        key: ValueKey<String>(key),
        visualDensity: VisualDensity.compact,
        avatar: Icon(
          icon,
          size: 15,
          color: selected ? theme.previewBorder : theme.panelText,
        ),
        label: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: theme.panelText,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        backgroundColor: selected
            ? theme.previewBorder.withValues(alpha: 0.22)
            : theme.workspaceBackground.withValues(alpha: 0.45),
        side: BorderSide(
          color: selected
              ? theme.previewBorder
              : theme.panelText.withValues(alpha: 0.22),
        ),
        onPressed: onTap,
      );
    }

    return <Widget>[
      ChoiceChip(
        key: const ValueKey<String>('inspector_tab_controls'),
        visualDensity: VisualDensity.compact,
        label: const Text('Board'),
        selected: !_hasOverlayOpen && _activeTab == _StudioPanelTab.controls,
        onSelected: (_) => setState(() {
          _clearOverlays();
          _activeTab = _StudioPanelTab.controls;
        }),
      ),
      ChoiceChip(
        key: const ValueKey<String>('inspector_tab_analysis'),
        visualDensity: VisualDensity.compact,
        label: const Text('Analysis'),
        selected: !_hasOverlayOpen && _activeTab == _StudioPanelTab.analysis,
        onSelected: (_) => setState(() {
          _clearOverlays();
          _activeTab = _StudioPanelTab.analysis;
        }),
      ),
      if (_playController != null)
        ChoiceChip(
          key: const ValueKey<String>('inspector_tab_play'),
          visualDensity: VisualDensity.compact,
          label: const Text('Play AI'),
          selected: !_hasOverlayOpen && _activeTab == _StudioPanelTab.play,
          onSelected: (_) => _openPlayTab(),
        ),
      ChoiceChip(
        key: const ValueKey<String>('inspector_tab_learn'),
        visualDensity: VisualDensity.compact,
        label: const Text('Academy'),
        selected: !_hasOverlayOpen && _activeTab == _StudioPanelTab.learn,
        onSelected: (_) => _openAcademyTab(),
      ),
      ChoiceChip(
        key: const ValueKey<String>('inspector_tab_coach'),
        visualDensity: VisualDensity.compact,
        label: const Text('Coach'),
        selected: !_hasOverlayOpen && _activeTab == _StudioPanelTab.coach,
        onSelected: (_) => _openCoachTab(),
      ),
      ChoiceChip(
        key: const ValueKey<String>('inspector_tab_xray'),
        visualDensity: VisualDensity.compact,
        label: const Text('X-Ray'),
        selected: !_hasOverlayOpen && _activeTab == _StudioPanelTab.xray,
        onSelected: (_) {
          setState(() {
            _clearOverlays();
            _activeTab = _StudioPanelTab.xray;
          });
          _refreshXrayForSnapshot();
        },
      ),
      if (hasSession)
        ChoiceChip(
          key: const ValueKey<String>('inspector_tab_tree'),
          visualDensity: VisualDensity.compact,
          label: const Text('Tree'),
          selected: !_hasOverlayOpen && _activeTab == _StudioPanelTab.tree,
          onSelected: (_) {
            setState(() {
              _clearOverlays();
              _activeTab = _StudioPanelTab.tree;
            });
            _refreshXrayForSnapshot();
            _refreshComparisonForSnapshot();
          },
        ),
      studioPill(
        key: 'quick_nav_gm_games',
        icon: Icons.menu_book_outlined,
        label: 'GM Classics',
        selected: _showingMasterGames,
        onTap: _openMasterGames,
      ),
      studioPill(
        key: 'quick_nav_puzzles',
        icon: Icons.insights_outlined,
        label: 'Puzzles & DNA',
        selected: _showingAdaptiveDashboard,
        onTap: _openAdaptiveDashboard,
      ),
      studioPill(
        key: 'quick_nav_video',
        icon: Icons.movie_creation_outlined,
        label: 'Video',
        selected: _showingVideoStudio,
        onTap: _openVideoStudio,
      ),
      if (hasSession)
        OutlinedButton.icon(
          key: const ValueKey<String>('open_position_editor_button'),
          style: OutlinedButton.styleFrom(
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          ),
          onPressed: _openPositionEditor,
          icon: const Icon(Icons.edit_location_alt_outlined, size: 15),
          label: const Text('Edit'),
        ),
    ];
  }

  Widget _buildSideInspectorPanel(
    StudioBoardTheme theme,
    BoardSnapshotDto snapshot, {
    required String scrollPrefix,
  }) {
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
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            key: const ValueKey<String>('primary_nav_bar'),
            spacing: 6,
            runSpacing: 6,
            children: _buildUnifiedPrimaryNavItems(theme, hasSession),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _buildTrackedScrollBox(
              scrollKey: '${scrollPrefix}_${_activeWorkspaceViewKey()}',
              child: _buildInspectorActiveContent(theme, snapshot),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInspectorActiveContent(
    StudioBoardTheme theme,
    BoardSnapshotDto snapshot,
  ) {
    final GameSessionController? controller = _activeController;
    final bool hasSession = controller != null && controller.isInitialized;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (_showingWorkspaceHub)
          _buildWorkspaceHubPanel(theme, showCloseHeader: true)
        else if (_showingOnboarding)
          _buildOnboardingWizardWidget(theme)
        else if (_showingEngineManager)
            EngineManagerPanel(
              controller: _engineController,
              theme: theme,
              onClose: () => setState(() => _showingEngineManager = false),
              onConnectedChanged: (bool connected) {
                if (connected) {
                  _scheduleEngineForCurrentSnapshot();
                }
              },
            )
          else if (_showingPerformance3d)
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
              appThemeMode: _themeController.appThemeMode,
              onAppThemeModeChanged: (AppThemeMode mode) {
                unawaited(_themeController.setAppThemeMode(mode));
              },
              onApplyCustomTheme: (StudioBoardTheme custom) {
                unawaited(_themeController.setCustomThemeOverride(custom));
                setState(() {});
              },
              onResetPreset: () {
                unawaited(_themeController.resetCustomTheme());
                setState(() {});
              },
              onClose: () => setState(() => _showingThemeStudio = false),
            )
          else if (_showingStorageSync)
            StorageSyncPanel(
              controller: _ensureStorageController(),
              theme: theme,
              onClose: () => setState(() => _showingStorageSync = false),
            )
          else if (_showingVideoStudio)
            GameToVideoStudioPanel(
              controller: _ensureVideoController(),
              theme: theme,
              sessionController: controller,
              onClose: () {
                _ensureVideoController().pausePreviewPlayback();
                setState(() => _showingVideoStudio = false);
              },
            )
          else if (_showingAdaptiveDashboard)
            AdaptiveAnalyticsPanel(
              controller: _ensureAdaptiveController(),
              theme: theme,
              onPresentationChanged: (LessonBoardPresentation? presentation) {
                if (mounted) {
                  setState(() => _adaptivePresentation = presentation);
                }
              },
              onLoadCardFen: controller == null
                  ? null
                  : (String fen) async {
                      await controller.initialize(fen: fen);
                      if (mounted) {
                        setState(() {
                          _adaptivePresentation = null;
                          _showingAdaptiveDashboard = false;
                          _activeTab = _StudioPanelTab.controls;
                        });
                      }
                    },
              onClose: () => setState(() {
                _adaptivePresentation = null;
                _showingAdaptiveDashboard = false;
              }),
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
              onImportToRepertoire: (String name, String pgn) async {
                final OpeningRepertoireController rep =
                    _ensureRepertoireController();
                await rep.ensureLoaded();
                await rep.importFromPgn(
                  name: name,
                  side: RepertoireSideDto.white,
                  pgn: pgn,
                );
                if (mounted) {
                  setState(() {
                    _clearOverlays();
                    _showingOpeningRepertoire = true;
                  });
                }
              },
              onExportOpeningToFsrs: _exportPrepOpeningToFsrs,
              onExportAllOpeningsToFsrs: _exportAllPrepOpeningsToFsrs,
              onClose: () => setState(() => _showingPrepNotebook = false),
            )
          else if (_showingMasterGames)
            MasterGamesPanel(
              controller: _ensureMasterGamesController(),
              theme: theme,
              onClose: () {
                _ownedMasterGamesController?.stopAutoPlay(notify: false);
                widget.masterGamesController?.stopAutoPlay(notify: false);
                setState(() => _showingMasterGames = false);
              },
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
              onOpenEngineManager: _openEngineManager,
              onPreviewLine: _previewEngineLine,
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
              onArrowsChanged: (List<BoardArrowSpec> arrows) => setState(() {
                _coachArrows = arrows;
                _lastCoachArrowsFen = _snapshot?.fen;
                _lastCoachArrowsEpoch = _snapshot?.epoch;
              }),
              recommendedWeakMotif:
                  (widget.adaptiveController ?? _ownedAdaptiveController)
                      ?.profile
                      ?.dominantWeaknessMotif,
              dueAdaptiveCount:
                  (widget.adaptiveController ?? _ownedAdaptiveController)
                          ?.queue
                          .length ??
                      0,
              onOpenRecommendedLesson: (String moduleId) =>
                  _openAcademyTab(moduleId: moduleId),
              onOpenRecommendedDrills: _openAdaptiveDashboard,
              onOpenRecommendedGmGame: (String gameId) =>
                  unawaited(_openRecommendedGmGame(gameId)),
              onLaunchSimulation: (String fen, String title) =>
                  unawaited(_launchGuidedSimulation(fen, title)),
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
              onOpenEngineManager: _openEngineManager,
              onLaunchSimulation: (String fen, String title) =>
                  unawaited(_launchGuidedSimulation(fen, title)),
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
              database: widget.database,
              isLoading: _curriculumLoading,
              loadError: _curriculumError,
              requestedModuleId: _requestedLessonModuleId,
              onRetryLoad: () => _ensureCurriculumLoaded(force: true),
              onOpenAdaptiveDrills: _openAdaptiveDashboard,
              onOpenRecommendedGmGame: (String gameId) =>
                  unawaited(_openRecommendedGmGame(gameId)),
              onLaunchSimulation: (String fen, String title) =>
                  unawaited(_launchGuidedSimulation(fen, title)),
              onPresentationChanged: (LessonBoardPresentation? presentation) {
                if (mounted) {
                  setState(() => _lessonPresentation = presentation);
                }
              },
            )
          else
            _buildAppearanceControls(theme, snapshot, hasSession),
        ],
      );
  }

  Widget _buildOnboardingWizardWidget(StudioBoardTheme theme) {
    return OnboardingWizardCard(
      theme: theme,
      initialSkillLevel: _onboardingSkillLevel,
      appThemeMode: _themeController.appThemeMode,
      boardPreset: _themeController.boardPreset,
      soundPreset: _soundService.preset,
      onAppThemeModeChanged: (AppThemeMode mode) {
        unawaited(_themeController.setAppThemeMode(mode));
      },
      onBoardPresetChanged: (BoardThemePreset preset) {
        unawaited(_themeController.setBoardPreset(preset));
      },
      onSoundPresetChanged: (SoundThemePreset sound) {
        unawaited(_themeController.setSoundTheme(sound));
      },
      onComplete: (OnboardingSkillLevel skill, {required bool launchTrack}) {
        unawaited(_completeOnboarding(skill, launchTrack: launchTrack));
      },
      onDismiss: (OnboardingSkillLevel skill) {
        unawaited(_completeOnboarding(skill, launchTrack: false));
      },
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
        if (_showingOnboardingBanner) ...<Widget>[
          _buildOnboardingWizardWidget(theme),
          const SizedBox(height: 12),
        ],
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
          'App Appearance Mode',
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
          children: AppThemeMode.values.map((AppThemeMode mode) {
            final bool selected = mode == _themeController.appThemeMode;
            return ChoiceChip(
              key: ValueKey<String>('app_theme_mode_${mode.name}'),
              label: Text(mode.label),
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
                unawaited(_themeController.setAppThemeMode(mode));
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        BoardThemePicker(
          activeTheme: theme,
          selectedPreset: _selectedThemePreset,
          selectedPieceStyle: _pieceStyle,
          compact: true,
          onPresetSelected: (BoardThemePreset preset) {
            setState(() {
              _selectedThemePreset = preset;
            });
            unawaited(_themeController.setBoardPreset(preset));
          },
          onPieceStyleSelected: (VectorPieceStyle style) {
            setState(() {
              _pieceStyle = style;
            });
            unawaited(_themeController.setPieceStyle(style));
          },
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
                unawaited(_themeController.setCoordinateMode(mode));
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
                unawaited(_themeController.setAnimationSpeed(preset));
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
              onSelected: (_) {
                _soundService.setPreset(preset);
                unawaited(_themeController.setSoundTheme(preset));
              },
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
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(44, 44),
              ),
              onPressed: () {
                setState(() {
                  _flipped = !_flipped;
                });
              },
              icon: const Icon(Icons.flip_camera_android_outlined, size: 18),
              label: Text(_flipped ? 'Black at Bottom' : 'White at Bottom'),
            ),
            OutlinedButton.icon(
              key: const ValueKey<String>('panel_fullscreen_toggle_button'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(44, 44),
              ),
              onPressed: _toggleFullscreenBoard,
              icon: const Icon(Icons.fullscreen_rounded, size: 18),
              label: const Text('Fullscreen (F)'),
            ),
            OutlinedButton.icon(
              key: const ValueKey<String>('panel_clarity_toggle_button'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(44, 44),
              ),
              onPressed: _toggleVisualClarity,
              icon: const Icon(Icons.visibility_off_outlined, size: 18),
              label: const Text('Clarity (V)'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _buildWorkspaceHubPanel(theme, showCloseHeader: false),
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
          onChanged: (bool v) {
            setState(() => _blindfoldHidePieces = v);
            unawaited(_themeController.setBlindfoldHidePieces(v));
          },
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

  Widget _buildWorkspaceHubPanel(
    StudioBoardTheme theme, {
    required bool showCloseHeader,
  }) {
    final List<({String cardKey, String title, List<({String key, IconData icon, String label, VoidCallback onTap})> items})>
        groups = <({
          String cardKey,
          String title,
          List<({String key, IconData icon, String label, VoidCallback onTap})>
              items,
        })>[
          (
            cardKey: 'workspace_hub_card_training',
            title: 'Training & Memory',
            items: <({
              String key,
              IconData icon,
              String label,
              VoidCallback onTap,
            })>[
              (
                key: 'open_labs_button',
                icon: Icons.psychology_alt_outlined,
                label: 'Visualization & Blindfold Labs',
                onTap: _openVisualizationLabs,
              ),
              (
                key: 'open_adaptive_dashboard_button',
                icon: Icons.insights_outlined,
                label: 'Adaptive Queue & Analytics',
                onTap: _openAdaptiveDashboard,
              ),
              (
                key: 'open_onboarding_button',
                icon: Icons.rocket_launch_outlined,
                label: 'Setup & Onboarding Wizard',
                onTap: _openOnboarding,
              ),
            ],
          ),
          (
            cardKey: 'workspace_hub_card_openings',
            title: 'Openings & Master Study',
            items: <({
              String key,
              IconData icon,
              String label,
              VoidCallback onTap,
            })>[
              (
                key: 'open_repertoires_button',
                icon: Icons.account_tree_outlined,
                label: 'Opening Repertoire',
                onTap: _openOpeningRepertoire,
              ),
              (
                key: 'open_master_games_button',
                icon: Icons.menu_book_outlined,
                label: 'Master Games & Tablebase',
                onTap: _openMasterGames,
              ),
              (
                key: 'open_prep_notebook_button',
                icon: Icons.edit_note_outlined,
                label: 'Prep Studio & Notebook',
                onTap: _openPrepNotebook,
              ),
              (
                key: 'open_video_studio_button',
                icon: Icons.movie_creation_outlined,
                label: 'Game-to-Video Studio',
                onTap: _openVideoStudio,
              ),
            ],
          ),
          (
            cardKey: 'workspace_hub_card_system',
            title: 'Engine, Sync & Display',
            items: <({
              String key,
              IconData icon,
              String label,
              VoidCallback onTap,
            })>[
              (
                key: 'open_engine_manager_button',
                icon: Icons.memory_rounded,
                label: 'Engine Manager & UCI',
                onTap: _openEngineManager,
              ),
              (
                key: 'open_theme_studio_button',
                icon: Icons.accessibility_new_outlined,
                label: 'Accessibility & Theme Studio',
                onTap: _openThemeStudio,
              ),
              (
                key: 'open_storage_sync_button',
                icon: Icons.storage_outlined,
                label: 'Offline SQLite & Sync',
                onTap: _openStorageSync,
              ),
              (
                key: 'open_performance_3d_button',
                icon: Icons.speed_outlined,
                label: 'Performance & 3D Board',
                onTap: _openPerformance3d,
              ),
            ],
          ),
        ];

    return Column(
      key: showCloseHeader
          ? const ValueKey<String>('studio_workspace_hub')
          : const ValueKey<String>('studio_workspace_hub_inline'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (showCloseHeader) ...<Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Studio Workspace Hub',
                  style: TextStyle(
                    color: theme.panelText,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
              IconButton(
                key: const ValueKey<String>('workspace_hub_close_button'),
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                tooltip: 'Close Workspace Hub',
                onPressed: () => setState(() => _showingWorkspaceHub = false),
                icon: Icon(Icons.close_rounded, color: theme.panelText),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        for (final group in groups) ...<Widget>[
          Container(
            key: ValueKey<String>(group.cardKey),
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: theme.workspaceBackground,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: theme.panelText.withValues(alpha: 0.16),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  group.title,
                  style: TextStyle(
                    color: theme.panelText,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: group.items.map((item) {
                    return OutlinedButton.icon(
                      key: ValueKey<String>(item.key),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(44, 44),
                      ),
                      onPressed: item.onTap,
                      icon: Icon(item.icon, size: 18),
                      label: Text(item.label),
                    );
                  }).toList(growable: false),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _WorkspaceScrollBox extends StatefulWidget {
  const _WorkspaceScrollBox({
    super.key,
    required this.initialOffset,
    required this.onOffsetChanged,
    required this.child,
  });

  final double initialOffset;
  final ValueChanged<double> onOffsetChanged;
  final Widget child;

  @override
  State<_WorkspaceScrollBox> createState() => _WorkspaceScrollBoxState();
}

class _WorkspaceScrollBoxState extends State<_WorkspaceScrollBox> {
  late ScrollController _controller;

  @override
  void initState() {
    super.initState();
    _controller = ScrollController(
      initialScrollOffset: widget.initialOffset,
      keepScrollOffset: false,
    )..addListener(_handleScroll);
  }

  void _handleScroll() {
    if (_controller.hasClients) {
      widget.onOffsetChanged(_controller.offset);
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_handleScroll);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      controller: _controller,
      primary: false,
      child: widget.child,
    );
  }
}
