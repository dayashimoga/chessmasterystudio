import 'dart:async';

import 'package:flutter/foundation.dart';

import '../audio/board_sound_service.dart';
import '../board/board_theme.dart';
import '../bridge/bridge_models.dart';
import '../bridge/studio_bridge.dart';
import '../openings/master_games_models.dart';
import '../state/game_session_controller.dart';
import 'video_encoder.dart';
import 'video_file_sink_native.dart'
    if (dart.library.js_interop) 'video_file_sink_stub.dart' as platform_sink;
import 'video_models.dart';

enum VideoExportState {
  idle,
  planning,
  encoding,
  completed,
  cancelled,
  failed,
}

enum VideoBatchItemStatus {
  queued,
  compiling,
  encoding,
  completed,
  cancelled,
  failed,
}

class VideoBatchQueueItem {
  const VideoBatchQueueItem({
    required this.id,
    required this.title,
    required this.pgn,
    required this.sourceAttribution,
    required this.outputPath,
    this.status = VideoBatchItemStatus.queued,
    this.progressFraction = 0.0,
    this.plan,
    this.result,
    this.errorMessage,
  });

  final String id;
  final String title;
  final String pgn;
  final String sourceAttribution;
  final String outputPath;
  final VideoBatchItemStatus status;
  final double progressFraction;
  final VideoRenderPlanDto? plan;
  final VideoEncodeResult? result;
  final String? errorMessage;

  VideoBatchQueueItem copyWith({
    VideoBatchItemStatus? status,
    double? progressFraction,
    VideoRenderPlanDto? plan,
    VideoEncodeResult? result,
    String? errorMessage,
  }) {
    return VideoBatchQueueItem(
      id: id,
      title: title,
      pgn: pgn,
      sourceAttribution: sourceAttribution,
      outputPath: outputPath,
      status: status ?? this.status,
      progressFraction: progressFraction ?? this.progressFraction,
      plan: plan ?? this.plan,
      result: result ?? this.result,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}

/// Stateful controller coordinating `chess_core` render planning, frame
/// scrubber preview playback, encoder capability inspection, streaming MP4 +
/// caption export, and mid-flight cancellation (`ADR-0008`).
class VideoExportController extends ChangeNotifier {
  VideoExportController({
    required this.bridge,
    StreamingVideoEncoder? encoder,
    Duration previewStepInterval = const Duration(milliseconds: 1600),
    VideoEncoderCapabilityReport? initialCapabilities,
  })  : _encoder = encoder ?? StreamingVideoEncoder(),
        _previewStepInterval = previewStepInterval,
        _capabilities =
            initialCapabilities ?? VideoEncoderCapabilityProbe.detect();

  static const List<double> supportedPlaybackSpeeds = <double>[
    0.25,
    0.5,
    0.75,
    1.0,
    1.5,
    2.0,
  ];

  final StudioBridge bridge;
  final StreamingVideoEncoder _encoder;
  final Duration _previewStepInterval;

  VideoAspectPresetDto _aspect = VideoAspectPresetDto.landscape16x9;
  VideoResolutionPresetDto _resolution = VideoResolutionPresetDto.hd720p;
  int _fps = 24;
  int _msPerPly = 1800;
  double _playbackSpeed = 1.0;
  bool _loopPlayback = false;
  int _introMs = 1200;
  int _outroMs = 1600;
  bool _includeArrows = true;
  bool _includeAnnotations = true;
  SoundThemePreset _soundPreset = SoundThemePreset.woodThud;
  StudioBoardTheme _theme = BoardThemeRegistry.byPreset(BoardThemePreset.classic);
  VectorPieceStyle _pieceStyle = VectorPieceStyle.classicStaunton;
  CoordinateDisplayMode _coordinateMode = CoordinateDisplayMode.insideCorners;
  bool _flipped = false;
  bool _writeCompanionCaptions = true;

  VideoExportState _state = VideoExportState.idle;
  VideoEncoderCapabilityReport _capabilities;
  VideoRenderPlanDto? _plan;
  int _previewPlyIndex = 0;
  Timer? _previewTimer;
  VideoCancelToken? _activeCancelToken;
  int _planEpoch = 0;
  bool _planStale = false;
  VideoEncodeProgress? _lastProgress;
  VideoEncodeResult? _lastResult;
  String? _lastShareStatus;
  String? _errorMessage;
  String _defaultExportDir = '';
  bool _libraryLoading = false;
  List<MasterGameEntryDto> _libraryGames = const <MasterGameEntryDto>[];
  final List<VideoBatchQueueItem> _batchQueue = <VideoBatchQueueItem>[];
  int _batchIdCounter = 0;
  bool _isBatchRunning = false;
  bool _batchCancelRequested = false;
  bool _disposed = false;

  VideoAspectPresetDto get aspect => _aspect;
  VideoResolutionPresetDto get resolution => _resolution;
  int get fps => _fps;
  int get msPerPly => _msPerPly;
  int get introMs => _introMs;
  int get outroMs => _outroMs;
  bool get includeArrows => _includeArrows;
  bool get includeAnnotations => _includeAnnotations;
  SoundThemePreset get soundPreset => _soundPreset;
  StudioBoardTheme get theme => _theme;
  VectorPieceStyle get pieceStyle => _pieceStyle;
  CoordinateDisplayMode get coordinateMode => _coordinateMode;
  bool get flipped => _flipped;
  bool get writeCompanionCaptions => _writeCompanionCaptions;

  VideoExportState get state => _state;
  VideoEncoderCapabilityReport get capabilities => _capabilities;
  VideoRenderPlanDto? get plan => _plan;
  bool get isPlanStale => _planStale;
  int get previewPlyIndex => _previewPlyIndex;
  double get playbackSpeed => _playbackSpeed;
  bool get loopPlayback => _loopPlayback;
  Duration get effectivePreviewInterval => Duration(
        milliseconds: (_previewStepInterval.inMilliseconds / _playbackSpeed)
            .round()
            .clamp(15, 20000),
      );
  int get currentPreviewElapsedMs {
    final VideoRenderPlanDto? currentPlan = _plan;
    if (currentPlan == null || currentPlan.frames.isEmpty || currentPlan.fps <= 0) {
      return 0;
    }
    final int safeIdx = _previewPlyIndex.clamp(0, currentPlan.frames.length - 1);
    int framesBefore = 0;
    for (int i = 0; i < safeIdx; i++) {
      framesBefore += currentPlan.frames[i].frameCount;
    }
    return ((framesBefore * 1000) / currentPlan.fps).round();
  }
  bool get isPreviewPlaying => _previewTimer?.isActive ?? false;
  bool get isBusy =>
      _state == VideoExportState.planning ||
      _state == VideoExportState.encoding ||
      _isBatchRunning;
  double get progressFraction => _lastProgress?.fraction ?? 0.0;
  VideoEncodeProgress? get lastProgress => _lastProgress;
  VideoEncodeResult? get lastResult => _lastResult;
  String? get lastShareStatus => _lastShareStatus;
  String? get errorMessage => _errorMessage;
  String get defaultExportDir => _defaultExportDir;
  bool get isLibraryLoading => _libraryLoading;
  List<MasterGameEntryDto> get libraryGames => _libraryGames;
  List<VideoBatchQueueItem> get batchQueue =>
      List<VideoBatchQueueItem>.unmodifiable(_batchQueue);
  bool get isBatchRunning => _isBatchRunning;
  int get batchCompletedCount => _batchQueue
      .where((VideoBatchQueueItem item) =>
          item.status == VideoBatchItemStatus.completed)
      .length;

  StreamingVideoEncoder get encoder => _encoder;

  /// Marks any existing compiled render plan as needing revalidation before export.
  void markPlanStale() {
    if (_plan != null && !_planStale) {
      _planStale = true;
    }
  }

  VideoPlyFrameSpecDto? get currentPreviewSpec {
    final VideoRenderPlanDto? currentPlan = _plan;
    if (currentPlan == null || currentPlan.frames.isEmpty) {
      return null;
    }
    final int safeIndex =
        _previewPlyIndex.clamp(0, currentPlan.frames.length - 1);
    return currentPlan.frames[safeIndex];
  }

  BoardSnapshotDto? get previewSnapshot => currentPreviewSpec?.snapshot;

  set aspect(VideoAspectPresetDto value) {
    if (_aspect == value) return;
    _aspect = value;
    _planStale = true;
    _safeNotify();
  }

  set resolution(VideoResolutionPresetDto value) {
    if (_resolution == value) return;
    _resolution = value;
    _planStale = true;
    _safeNotify();
  }

  set fps(int value) {
    final int clamped = value.clamp(1, 60);
    if (_fps == clamped) return;
    _fps = clamped;
    _planStale = true;
    _safeNotify();
  }

  set msPerPly(int value) {
    final int clamped = value.clamp(250, 10000);
    if (_msPerPly == clamped) return;
    _msPerPly = clamped;
    _planStale = true;
    _safeNotify();
  }

  set introMs(int value) {
    final int clamped = value.clamp(0, 10000);
    if (_introMs == clamped) return;
    _introMs = clamped;
    _planStale = true;
    _safeNotify();
  }

  set outroMs(int value) {
    final int clamped = value.clamp(0, 10000);
    if (_outroMs == clamped) return;
    _outroMs = clamped;
    _planStale = true;
    _safeNotify();
  }

  set includeArrows(bool value) {
    if (_includeArrows == value) return;
    _includeArrows = value;
    _planStale = true;
    _safeNotify();
  }

  set includeAnnotations(bool value) {
    if (_includeAnnotations == value) return;
    _includeAnnotations = value;
    _planStale = true;
    _safeNotify();
  }

  set soundPreset(SoundThemePreset value) {
    if (_soundPreset == value) return;
    _soundPreset = value;
    _safeNotify();
  }

  set theme(StudioBoardTheme value) {
    _theme = value;
    _safeNotify();
  }

  set pieceStyle(VectorPieceStyle value) {
    if (_pieceStyle == value) return;
    _pieceStyle = value;
    _safeNotify();
  }

  set coordinateMode(CoordinateDisplayMode value) {
    if (_coordinateMode == value) return;
    _coordinateMode = value;
    _safeNotify();
  }

  set flipped(bool value) {
    if (_flipped == value) return;
    _flipped = value;
    _safeNotify();
  }

  set writeCompanionCaptions(bool value) {
    if (_writeCompanionCaptions == value) return;
    _writeCompanionCaptions = value;
    _safeNotify();
  }

  VideoEncoderCapabilityReport refreshCapabilities({
    String? customExternalEncoderPath,
    bool allowBuiltinSoftwareFallback = true,
  }) {
    _capabilities = VideoEncoderCapabilityProbe.detect(
      customExternalEncoderPath: customExternalEncoderPath,
      allowBuiltinSoftwareFallback: allowBuiltinSoftwareFallback,
    );
    _safeNotify();
    return _capabilities;
  }

  void setPlaybackSpeed(double speed) {
    final double clamped = speed.clamp(0.25, 2.0);
    if ((_playbackSpeed - clamped).abs() < 0.001) return;
    _playbackSpeed = clamped;
    if (isPreviewPlaying) {
      _schedulePreviewTimer();
    }
    _safeNotify();
  }

  void setLoopPlayback(bool enabled) {
    if (_loopPlayback == enabled) return;
    _loopPlayback = enabled;
    _safeNotify();
  }

  void rewindToStart() {
    final VideoRenderPlanDto? currentPlan = _plan;
    if (currentPlan == null || currentPlan.frames.isEmpty) return;
    pausePreviewPlayback();
    if (_previewPlyIndex != 0) {
      _previewPlyIndex = 0;
      _safeNotify();
    }
  }

  void jumpToEnd() {
    final VideoRenderPlanDto? currentPlan = _plan;
    if (currentPlan == null || currentPlan.frames.isEmpty) return;
    pausePreviewPlayback();
    final int last = currentPlan.frames.length - 1;
    if (_previewPlyIndex != last) {
      _previewPlyIndex = last;
      _safeNotify();
    }
  }

  void jumpToPreviewPly(int index) {
    final VideoRenderPlanDto? currentPlan = _plan;
    if (currentPlan == null || currentPlan.frames.isEmpty) {
      return;
    }
    final int clamped = index.clamp(0, currentPlan.frames.length - 1);
    if (_previewPlyIndex == clamped) {
      return;
    }
    _previewPlyIndex = clamped;
    _safeNotify();
  }

  void nextPreviewPly() {
    final VideoRenderPlanDto? currentPlan = _plan;
    if (currentPlan == null || currentPlan.frames.isEmpty) {
      return;
    }
    if (_previewPlyIndex + 1 >= currentPlan.frames.length) {
      if (_loopPlayback) {
        _previewPlyIndex = 0;
        _safeNotify();
      } else {
        pausePreviewPlayback();
      }
      return;
    }
    _previewPlyIndex += 1;
    _safeNotify();
  }

  void previousPreviewPly() {
    final VideoRenderPlanDto? currentPlan = _plan;
    if (currentPlan == null || currentPlan.frames.isEmpty) {
      return;
    }
    if (_previewPlyIndex <= 0) {
      return;
    }
    _previewPlyIndex -= 1;
    _safeNotify();
  }

  void startPreviewPlayback() {
    final VideoRenderPlanDto? currentPlan = _plan;
    if (currentPlan == null || currentPlan.frames.isEmpty || _disposed) {
      return;
    }
    if (_previewPlyIndex >= currentPlan.frames.length - 1) {
      _previewPlyIndex = 0;
    }
    _schedulePreviewTimer();
    _safeNotify();
  }

  void _schedulePreviewTimer() {
    _previewTimer?.cancel();
    _previewTimer = Timer.periodic(effectivePreviewInterval, (_) {
      if (_disposed) {
        _previewTimer?.cancel();
        _previewTimer = null;
        return;
      }
      final VideoRenderPlanDto? activePlan = _plan;
      if (activePlan == null || activePlan.frames.isEmpty) {
        pausePreviewPlayback();
        return;
      }
      if (_previewPlyIndex + 1 >= activePlan.frames.length) {
        if (_loopPlayback) {
          _previewPlyIndex = 0;
          _safeNotify();
        } else {
          pausePreviewPlayback();
        }
        return;
      }
      _previewPlyIndex += 1;
      _safeNotify();
    });
  }

  void pausePreviewPlayback() {
    final bool wasActive = _previewTimer != null;
    _previewTimer?.cancel();
    _previewTimer = null;
    if (wasActive) {
      _safeNotify();
    }
  }

  void togglePreviewPlayback() {
    if (isPreviewPlaying) {
      pausePreviewPlayback();
    } else {
      startPreviewPlayback();
    }
  }

  void clearError() {
    if (_errorMessage == null && _state != VideoExportState.failed) {
      return;
    }
    _errorMessage = null;
    if (_state == VideoExportState.failed) {
      _state = VideoExportState.idle;
    }
    _safeNotify();
  }

  /// Compiles a deterministic [`VideoRenderPlanDto`] from PGN via `chess_core`.
  Future<VideoRenderPlanDto?> buildPlan({
    required String pgn,
    String? title,
    String? sourceAttribution,
  }) async {
    if (_state == VideoExportState.encoding || _disposed) {
      return null;
    }
    final int epoch = ++_planEpoch;
    pausePreviewPlayback();
    _state = VideoExportState.planning;
    _errorMessage = null;
    _lastResult = null;
    _lastProgress = null;
    _safeNotify();

    try {
      final VideoRenderPlanDto built = await bridge.buildVideoRenderPlan(
        VideoRenderRequestDto(
          pgn: pgn,
          aspect: _aspect,
          resolution: _resolution,
          fps: _fps,
          msPerPly: _msPerPly,
          introMs: _introMs,
          outroMs: _outroMs,
          includeArrows: _includeArrows,
          includeAnnotations: _includeAnnotations,
          title: title,
          sourceAttribution: sourceAttribution,
        ),
      );
      if (_disposed || epoch != _planEpoch || _state == VideoExportState.encoding) {
        return null;
      }
      _plan = built;
      _planStale = false;
      _previewPlyIndex = 0;
      _state = VideoExportState.idle;
      _safeNotify();
      return built;
    } catch (error) {
      if (_disposed || epoch != _planEpoch || _state == VideoExportState.encoding) {
        return null;
      }
      _state = VideoExportState.failed;
      _errorMessage = error.toString();
      _safeNotify();
      return null;
    }
  }

  /// Streams the active render plan into a compliant MP4 (+ optional captions).
  Future<VideoEncodeResult?> exportMp4({
    required String outputPath,
    VideoRenderPlanDto? overridePlan,
    bool? writeCompanionCaptions,
    VideoEncoderCapabilityReport? capabilityOverride,
    bool useFrameCache = true,
  }) async {
    final VideoRenderPlanDto? targetPlan = overridePlan ?? _plan;
    if (targetPlan == null) {
      _state = VideoExportState.failed;
      _errorMessage = 'No compiled video render plan available to export.';
      _safeNotify();
      return null;
    }
    if (_state == VideoExportState.encoding) {
      return _lastResult;
    }

    pausePreviewPlayback();
    final VideoCancelToken token = VideoCancelToken();
    _activeCancelToken = token;
    _state = VideoExportState.encoding;
    _errorMessage = null;
    _lastResult = null;
    _lastProgress = VideoEncodeProgress(
      renderedPlies: 0,
      totalPlies: targetPlan.frames.length,
      encodedFrames: 0,
      totalFrames: targetPlan.totalFrames,
      fraction: 0.0,
    );
    _safeNotify();

    try {
      final VideoEncodeResult result = await _encoder.encodePlanToMp4(
        plan: targetPlan,
        outputPath: outputPath,
        theme: _theme,
        pieceStyle: _pieceStyle,
        coordinateMode: _coordinateMode,
        flipped: _flipped,
        soundPreset: _soundPreset,
        writeCompanionCaptions:
            writeCompanionCaptions ?? _writeCompanionCaptions,
        useFrameCache: useFrameCache,
        cancelToken: token,
        capabilityOverride: capabilityOverride ?? _capabilities,
        onProgress: (VideoEncodeProgress progress) {
          _lastProgress = progress;
          _safeNotify();
        },
      );
      if (_disposed) {
        return result;
      }
      _activeCancelToken = null;
      _lastResult = result;
      if (result.cancelled) {
        _state = VideoExportState.cancelled;
        _errorMessage = null;
      } else if (result.succeeded) {
        _state = VideoExportState.completed;
        _errorMessage = null;
      } else {
        _state = VideoExportState.failed;
        _errorMessage = result.errorMessage ?? 'Video export failed.';
      }
      _safeNotify();
      return result;
    } catch (error) {
      if (_disposed) {
        return null;
      }
      _activeCancelToken = null;
      _state = VideoExportState.failed;
      _errorMessage = error.toString();
      _safeNotify();
      return null;
    }
  }

  /// Requests deterministic mid-flight cancellation and temp `.part` cleanup.
  void cancelExport() {
    _batchCancelRequested = true;
    final VideoCancelToken? token = _activeCancelToken;
    if (token != null && !token.isCancelled) {
      token.cancel();
      _safeNotify();
    }
  }

  /// Requests cooperative cancellation across the active batch export queue.
  void cancelBatch() => cancelExport();

  /// Resolves default export directory cleanly on Native/Desktop/Web.
  Future<String> ensureDefaultExportDirectory() async {
    if (_defaultExportDir.isNotEmpty) {
      return _defaultExportDir;
    }
    _defaultExportDir = await platform_sink.defaultVideoExportDirectoryOnPlatform();
    _safeNotify();
    return _defaultExportDir;
  }

  /// Loads curated public-domain classics from Rust `study_core` for library selection.
  Future<void> ensureLibraryLoaded() async {
    if (_libraryGames.isNotEmpty || _libraryLoading) return;
    _libraryLoading = true;
    _safeNotify();
    try {
      _libraryGames = await bridge.listMasterGames();
    } catch (_) {
      // Keep library empty if unavailable without masking editor flows.
    } finally {
      _libraryLoading = false;
      _safeNotify();
    }
  }

  /// Builds a valid PGN string directly from Rust-verified `GameSessionController`
  /// mainline SAN moves without duplicating any chess rules in Dart.
  static String? buildPgnFromSession(GameSessionController session) {
    final List<String> moves = <String>[];
    String? customStartFen;
    final VariationTreeDto? tree = session.variationTree;
    if (tree != null) {
      final Map<int, VariationNodeDto> byId = tree.byId();
      final VariationNodeDto? root = byId[tree.rootId];
      if (root != null &&
          root.fen !=
              'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1') {
        customStartFen = root.fen;
      }
      int? cursor = tree.rootId;
      while (cursor != null) {
        final VariationNodeDto? curNode = byId[cursor];
        if (curNode == null || curNode.childrenIds.isEmpty) break;
        final int nextId = curNode.childrenIds.first;
        final VariationNodeDto? nextNode = byId[nextId];
        if (nextNode == null) break;
        if (nextNode.san != null && nextNode.san!.isNotEmpty) {
          moves.add(nextNode.san!);
        }
        cursor = nextNode.id;
      }
    } else if (session.history.isNotEmpty) {
      for (final CommittedTransitionDto tr in session.history) {
        if (tr.san.isNotEmpty) moves.add(tr.san);
      }
    }
    if (moves.isEmpty) {
      return null;
    }

    final StringBuffer out = StringBuffer()
      ..writeln('[Event "Current Studio Session"]')
      ..writeln('[Site "Chess Mastery Studio"]')
      ..writeln('[Result "*"]');
    if (customStartFen != null) {
      out
        ..writeln('[SetUp "1"]')
        ..writeln('[FEN "$customStartFen"]');
    }
    out.writeln();
    for (int i = 0; i < moves.length; i++) {
      if (i.isEven) {
        out.write('${(i ~/ 2) + 1}. ${moves[i]} ');
      } else {
        out.write('${moves[i]} ');
      }
    }
    out.write('*');
    return out.toString();
  }

  /// Splits raw single or multi-game PGN text strictly at `[Event "` headers
  /// so every entry can be queued and validated individually via Rust `chess_core`.
  static List<String> splitMultiGamePgn(String rawPgnText) {
    final String normalized = rawPgnText.replaceAll('\r\n', '\n').trim();
    if (normalized.isEmpty) return const <String>[];

    final List<String> games = <String>[];
    final StringBuffer current = StringBuffer();
    bool hasMoveOrContent = false;

    for (final String line in normalized.split('\n')) {
      final String trimmed = line.trimLeft();
      if (trimmed.startsWith('[Event ') &&
          current.isNotEmpty &&
          hasMoveOrContent) {
        final String chunk = current.toString().trim();
        if (chunk.isNotEmpty) games.add(chunk);
        current.clear();
        hasMoveOrContent = false;
      }
      current.writeln(line);
      if (trimmed.isNotEmpty && !trimmed.startsWith('[')) {
        hasMoveOrContent = true;
      }
    }
    final String tail = current.toString().trim();
    if (tail.isNotEmpty) {
      games.add(tail);
    }
    return games;
  }

  static ({String title, String? attribution}) extractPgnDisplayMeta(
    String pgn, {
    String fallbackTitle = 'Imported Game',
  }) {
    String? readTag(String tag) {
      final RegExp re = RegExp('^\\[$tag\\s+"([^"]*)"\\]', multiLine: true);
      final String? val = re.firstMatch(pgn)?.group(1)?.trim();
      return (val != null && val.isNotEmpty && val != '?') ? val : null;
    }

    final String? white = readTag('White');
    final String? black = readTag('Black');
    final String? event = readTag('Event');
    final String? source = readTag('Source') ?? readTag('Site');

    final String title;
    if (white != null && black != null) {
      title = '$white vs $black';
    } else if (event != null) {
      title = event;
    } else {
      title = fallbackTitle;
    }
    return (title: title, attribution: source ?? event);
  }

  static String sanitizeFilenameSlug(String raw) {
    final String collapsed = raw
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return collapsed.isEmpty ? 'chess_game' : collapsed;
  }

  /// Loads a UTF-8 `.pgn` text file from disk and builds its render plan via `chess_core`.
  Future<VideoRenderPlanDto?> loadPgnFileFromDisk(
    String filePath, {
    String? title,
    String? sourceAttribution,
  }) async {
    try {
      final String? contents =
          await platform_sink.readLocalTextFileOnPlatform(filePath);
      if (contents == null || contents.trim().isEmpty) {
        _state = VideoExportState.failed;
        _errorMessage = 'PGN file was missing or empty: $filePath';
        _safeNotify();
        return null;
      }
      final ({String title, String? attribution}) meta =
          extractPgnDisplayMeta(contents);
      return await buildPlan(
        pgn: contents,
        title: title ?? meta.title,
        sourceAttribution:
            sourceAttribution ?? meta.attribution ?? 'Local PGN File',
      );
    } catch (e) {
      _state = VideoExportState.failed;
      _errorMessage = e.toString();
      _safeNotify();
      return null;
    }
  }

  /// Parses raw single or multi-game PGN text into batch queue items and returns count added.
  int enqueueRawPgnCollection({
    required String rawPgnText,
    required String outputDirectory,
    String defaultSourceAttribution = 'Imported PGN Collection',
  }) {
    final List<String> chunks = splitMultiGamePgn(rawPgnText);
    if (chunks.isEmpty) return 0;

    final String sep = outputDirectory.endsWith('/') ||
            outputDirectory.endsWith('\\') ||
            outputDirectory.startsWith('memory://')
        ? ''
        : (outputDirectory.contains('\\') ? '\\' : '/');
    int added = 0;
    for (final String chunk in chunks) {
      _batchIdCounter += 1;
      final ({String title, String? attribution}) meta = extractPgnDisplayMeta(
        chunk,
        fallbackTitle: 'Game #$_batchIdCounter',
      );
      final String slug = sanitizeFilenameSlug(meta.title);
      final String outPath =
          '${outputDirectory.startsWith("memory://") ? "$outputDirectory/" : "$outputDirectory$sep"}batch_${_batchIdCounter}_$slug.mp4';
      _batchQueue.add(
        VideoBatchQueueItem(
          id: 'batch_$_batchIdCounter',
          title: meta.title,
          pgn: chunk,
          sourceAttribution: meta.attribution ?? defaultSourceAttribution,
          outputPath: outPath,
        ),
      );
      added += 1;
    }
    _safeNotify();
    return added;
  }

  VideoBatchQueueItem enqueueGame({
    required String title,
    required String pgn,
    required String sourceAttribution,
    required String outputPath,
  }) {
    _batchIdCounter += 1;
    final VideoBatchQueueItem item = VideoBatchQueueItem(
      id: 'batch_$_batchIdCounter',
      title: title.trim().isEmpty ? 'Game #$_batchIdCounter' : title.trim(),
      pgn: pgn,
      sourceAttribution: sourceAttribution.trim().isEmpty
          ? 'Chess Mastery Studio'
          : sourceAttribution.trim(),
      outputPath: outputPath,
    );
    _batchQueue.add(item);
    _safeNotify();
    return item;
  }

  void removeBatchItem(String id) {
    if (_isBatchRunning) return;
    _batchQueue.removeWhere((VideoBatchQueueItem item) => item.id == id);
    _safeNotify();
  }

  void clearBatchQueue() {
    if (_isBatchRunning) return;
    _batchQueue.clear();
    _safeNotify();
  }

  /// Sequentially validates every queued game through Rust `chess_core` and
  /// streams each compliant MP4 cleanly without blocking UI frame scheduling.
  Future<List<VideoBatchQueueItem>> runBatchQueue({
    bool? writeCompanionCaptions,
    VideoEncoderCapabilityReport? capabilityOverride,
  }) async {
    if (_isBatchRunning || _state == VideoExportState.encoding || _disposed) {
      return batchQueue;
    }
    if (_batchQueue.isEmpty) {
      return batchQueue;
    }

    pausePreviewPlayback();
    _isBatchRunning = true;
    _batchCancelRequested = false;
    _errorMessage = null;
    _safeNotify();

    try {
      for (int i = 0; i < _batchQueue.length; i++) {
        if (_disposed) break;
        final VideoBatchQueueItem current = _batchQueue[i];
        if (current.status != VideoBatchItemStatus.queued) {
          continue;
        }
        if (_batchCancelRequested) {
          _batchQueue[i] = current.copyWith(
            status: VideoBatchItemStatus.cancelled,
          );
          _safeNotify();
          continue;
        }

        _batchQueue[i] = current.copyWith(
          status: VideoBatchItemStatus.compiling,
          progressFraction: 0.0,
          errorMessage: null,
        );
        _safeNotify();

        late VideoRenderPlanDto builtPlan;
        try {
          builtPlan = await bridge.buildVideoRenderPlan(
            VideoRenderRequestDto(
              pgn: current.pgn,
              aspect: _aspect,
              resolution: _resolution,
              fps: _fps,
              msPerPly: _msPerPly,
              introMs: _introMs,
              outroMs: _outroMs,
              includeArrows: _includeArrows,
              includeAnnotations: _includeAnnotations,
              title: current.title,
              sourceAttribution: current.sourceAttribution,
            ),
          );
        } catch (e) {
          _batchQueue[i] = _batchQueue[i].copyWith(
            status: VideoBatchItemStatus.failed,
            errorMessage: e.toString(),
          );
          _safeNotify();
          continue;
        }

        if (_batchCancelRequested || _disposed) {
          _batchQueue[i] = _batchQueue[i].copyWith(
            status: VideoBatchItemStatus.cancelled,
            plan: builtPlan,
          );
          _safeNotify();
          continue;
        }

        final VideoCancelToken itemToken = VideoCancelToken();
        _activeCancelToken = itemToken;
        _batchQueue[i] = _batchQueue[i].copyWith(
          status: VideoBatchItemStatus.encoding,
          plan: builtPlan,
          progressFraction: 0.0,
        );
        _safeNotify();

        final VideoEncodeResult encodeResult = await _encoder.encodePlanToMp4(
          plan: builtPlan,
          outputPath: current.outputPath,
          theme: _theme,
          pieceStyle: _pieceStyle,
          coordinateMode: _coordinateMode,
          flipped: _flipped,
          soundPreset: _soundPreset,
          writeCompanionCaptions:
              writeCompanionCaptions ?? _writeCompanionCaptions,
          cancelToken: itemToken,
          capabilityOverride: capabilityOverride ?? _capabilities,
          onProgress: (VideoEncodeProgress p) {
            _lastProgress = p;
            _batchQueue[i] = _batchQueue[i].copyWith(
              progressFraction: p.fraction,
            );
            _safeNotify();
          },
        );
        _activeCancelToken = null;
        if (_disposed) break;

        if (encodeResult.cancelled) {
          _batchQueue[i] = _batchQueue[i].copyWith(
            status: VideoBatchItemStatus.cancelled,
            result: encodeResult,
          );
        } else if (encodeResult.succeeded) {
          _lastResult = encodeResult;
          _batchQueue[i] = _batchQueue[i].copyWith(
            status: VideoBatchItemStatus.completed,
            progressFraction: 1.0,
            result: encodeResult,
          );
        } else {
          _batchQueue[i] = _batchQueue[i].copyWith(
            status: VideoBatchItemStatus.failed,
            result: encodeResult,
            errorMessage: encodeResult.errorMessage ?? 'Encode failed.',
          );
        }
        _safeNotify();
        await Future<void>.delayed(Duration.zero);
      }
    } finally {
      _activeCancelToken = null;
      _isBatchRunning = false;
      _batchCancelRequested = false;
      _safeNotify();
    }
    return batchQueue;
  }

  /// Triggers platform share/download for the latest completed MP4 export.
  Future<String> shareLastExport({VideoEncodeResult? resultOverride}) async {
    final VideoEncodeResult? target = resultOverride ?? _lastResult;
    if (target == null || !target.succeeded) {
      _lastShareStatus = 'No completed MP4 export available to share or save.';
      _safeNotify();
      return _lastShareStatus!;
    }
    final String status = await platform_sink.shareOrDownloadExportOnPlatform(
      webMp4Bytes: target.webMp4Bytes,
      outputPath: target.outputPath,
      suggestedFilename: '${sanitizeFilenameSlug(_plan?.title ?? 'chess_video')}.mp4',
    );
    _lastShareStatus = status;
    _safeNotify();
    return status;
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _batchCancelRequested = true;
    _previewTimer?.cancel();
    _previewTimer = null;
    _activeCancelToken?.cancel();
    _activeCancelToken = null;
    _encoder.clearCache();
    super.dispose();
  }
}
