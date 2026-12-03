import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../audio/board_sound_service.dart';
import '../board/board_theme.dart';
import '../openings/master_games_models.dart';
import '../state/game_session_controller.dart';
import 'video_encoder.dart';
import 'video_export_controller.dart';
import 'video_models.dart';

/// User-facing **Chess Game-to-Video Studio** panel (`Subphase 8.2.2`).
///
/// Supports picking curated GM classics (preserving legal attribution), pulling
/// the active Studio game session, importing/pasting single or multi-game PGNs,
/// loading local `.pgn` files, previewing authoritative `chess_core` frames,
/// running streaming single/batch MP4 exports with cancellation, and triggering
/// cross-platform save/download sharing.
class GameToVideoStudioPanel extends StatefulWidget {
  const GameToVideoStudioPanel({
    super.key,
    required this.controller,
    required this.theme,
    this.sessionController,
    this.onClose,
  });

  final VideoExportController controller;
  final StudioBoardTheme theme;
  final GameSessionController? sessionController;
  final VoidCallback? onClose;

  @override
  State<GameToVideoStudioPanel> createState() => _GameToVideoStudioPanelState();
}

class _GameToVideoStudioPanelState extends State<GameToVideoStudioPanel> {
  final TextEditingController _pgnController = TextEditingController();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _attributionController = TextEditingController();
  final TextEditingController _pgnFilePathController = TextEditingController();
  final TextEditingController _outputPathController = TextEditingController();

  String? _selectedLibraryId;
  String? _localFeedback;
  bool _outputEditedByUser = false;
  bool _titleEditedByUser = false;
  bool _attributionEditedByUser = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
    unawaited(_initStudioDefaults());
  }

  Future<void> _initStudioDefaults() async {
    final String dir = await widget.controller.ensureDefaultExportDirectory();
    if (!_outputEditedByUser && _outputPathController.text.trim().isEmpty) {
      _outputPathController.text = _joinOutputPath(dir, 'chess_mastery_clip.mp4');
    }
    await widget.controller.ensureLibraryLoaded();
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _pgnController.dispose();
    _titleController.dispose();
    _attributionController.dispose();
    _pgnFilePathController.dispose();
    _outputPathController.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  String _joinOutputPath(String dir, String filename) {
    if (dir.startsWith('memory://')) {
      return '$dir/$filename';
    }
    final String sep = !kIsWeb && Platform.isWindows ? '\\' : '/';
    return dir.endsWith('/') || dir.endsWith('\\')
        ? '$dir$filename'
        : '$dir$sep$filename';
  }

  String _resolveExportDirectory() {
    if (widget.controller.defaultExportDir.isNotEmpty) {
      return widget.controller.defaultExportDir;
    }
    final String currentOut = _outputPathController.text.trim();
    if (currentOut.startsWith('memory://')) {
      return 'memory://chess_mastery_studio';
    }
    final int lastSlash = currentOut.lastIndexOf('/');
    final int lastBack = currentOut.lastIndexOf('\\');
    final int sep = lastSlash > lastBack ? lastSlash : lastBack;
    if (sep > 0) {
      return currentOut.substring(0, sep);
    }
    return 'memory://chess_mastery_studio';
  }

  void _suggestOutputFilename(String title) {
    if (_outputEditedByUser) return;
    final String dir = _resolveExportDirectory();
    final String slug = VideoExportController.sanitizeFilenameSlug(title);
    _outputPathController.text = _joinOutputPath(dir, '$slug.mp4');
  }

  Future<void> _handleLoadCurrentSession() async {
    final GameSessionController? session = widget.sessionController;
    if (session == null || !session.isInitialized) {
      setState(() {
        _localFeedback = 'No active Studio game session initialized.';
      });
      return;
    }
    final String? sessionPgn = VideoExportController.buildPgnFromSession(session);
    if (sessionPgn == null) {
      setState(() {
        _localFeedback =
            'Active board has no moves yet — play or load a PGN first.';
      });
      return;
    }
    _pgnController.text = sessionPgn;
    _titleController.text = 'Current Studio Game';
    _attributionController.text = 'Chess Mastery Studio Session';
    _titleEditedByUser = false;
    _attributionEditedByUser = false;
    _selectedLibraryId = null;
    _suggestOutputFilename(_titleController.text);
    setState(() {
      _localFeedback = 'Loaded mainline moves from current Studio board.';
    });
    await _handleBuildPlan();
  }

  Future<void> _handleSelectLibraryGame(String? gameId) async {
    if (gameId == null) return;
    MasterGameEntryDto? selected;
    for (final MasterGameEntryDto g in widget.controller.libraryGames) {
      if (g.id == gameId) {
        selected = g;
        break;
      }
    }
    if (selected == null) return;
    final MasterGameEntryDto chosen = selected;
    _selectedLibraryId = chosen.id;
    _pgnController.text = chosen.pgn;
    _titleController.text = '${chosen.white} vs ${chosen.black} (${chosen.year})';
    final String attr = chosen.sourceAttribution.trim().isNotEmpty
        ? chosen.sourceAttribution.trim()
        : (chosen.copyrightNotice.trim().isNotEmpty
            ? chosen.copyrightNotice.trim()
            : '${chosen.white} vs ${chosen.black} (${chosen.year})');
    _attributionController.text = attr;
    _titleEditedByUser = false;
    _attributionEditedByUser = false;
    _suggestOutputFilename(chosen.title);
    setState(() {
      _localFeedback = 'Loaded "${chosen.title}" from GM Classics Library.';
    });
    await _handleBuildPlan();
  }

  Future<void> _handleLoadPgnFile() async {
    final String path = _pgnFilePathController.text.trim();
    if (path.isEmpty) {
      setState(() {
        _localFeedback = 'Enter a local .pgn file path to load.';
      });
      return;
    }
    final VideoRenderPlanDto? plan =
        await widget.controller.loadPgnFileFromDisk(
      path,
      title: (_titleEditedByUser && _titleController.text.trim().isNotEmpty)
          ? _titleController.text.trim()
          : null,
      sourceAttribution: (_attributionEditedByUser &&
              _attributionController.text.trim().isNotEmpty)
          ? _attributionController.text.trim()
          : null,
    );
    if (!mounted) return;
    if (plan != null) {
      _titleController.text = plan.title;
      _attributionController.text = plan.sourceAttribution;
      _titleEditedByUser = false;
      _attributionEditedByUser = false;
      _suggestOutputFilename(plan.title);
      setState(() {
        _localFeedback =
            'Compiled ${plan.frames.length} plies from file "$path".';
      });
    }
  }

  Future<void> _handleBuildPlan() async {
    final String rawPgn = _pgnController.text.trim();
    if (rawPgn.isEmpty) {
      setState(() {
        _localFeedback = 'Paste PGN text or select a game source first.';
      });
      return;
    }
    // Compile the first game if multiple were pasted cleanly.
    final List<String> games = VideoExportController.splitMultiGamePgn(rawPgn);
    final String firstGame = games.isNotEmpty ? games.first : rawPgn;
    final ({String title, String? attribution}) meta =
        VideoExportController.extractPgnDisplayMeta(firstGame);

    final String effectiveTitle =
        (_titleEditedByUser && _titleController.text.trim().isNotEmpty)
            ? _titleController.text.trim()
            : (meta.title.isNotEmpty
                ? meta.title
                : _titleController.text.trim());
    final String effectiveAttr = (_attributionEditedByUser &&
            _attributionController.text.trim().isNotEmpty)
        ? _attributionController.text.trim()
        : (meta.attribution ??
            (_attributionController.text.trim().isNotEmpty
                ? _attributionController.text.trim()
                : 'Public Domain / User PGN'));

    final VideoRenderPlanDto? built = await widget.controller.buildPlan(
      pgn: firstGame,
      title: effectiveTitle,
      sourceAttribution: effectiveAttr,
    );
    if (!mounted) return;
    if (built != null) {
      _suggestOutputFilename(built.title);
      setState(() {
        _localFeedback =
            'Validated ${built.frames.length} plies (${built.totalFrames} frames @ ${built.fps} fps).';
      });
    }
  }

  void _handleAddToBatch() {
    final String rawPgn = _pgnController.text.trim();
    if (rawPgn.isEmpty) {
      setState(() {
        _localFeedback = 'Paste PGN text before adding to batch queue.';
      });
      return;
    }
    final String dir = _resolveExportDirectory();
    final List<String> chunks = VideoExportController.splitMultiGamePgn(rawPgn);
    if (chunks.length == 1 && _titleController.text.trim().isNotEmpty) {
      final String title = _titleController.text.trim();
      final String attr = _attributionController.text.trim().isNotEmpty
          ? _attributionController.text.trim()
          : 'Imported PGN';
      final String outPath = _joinOutputPath(
        dir,
        'batch_${widget.controller.batchQueue.length + 1}_${VideoExportController.sanitizeFilenameSlug(title)}.mp4',
      );
      widget.controller.enqueueGame(
        title: title,
        pgn: chunks.first,
        sourceAttribution: attr,
        outputPath: outPath,
      );
      setState(() {
        _localFeedback = 'Queued "$title" in batch queue.';
      });
      return;
    }
    final int added = widget.controller.enqueueRawPgnCollection(
      rawPgnText: rawPgn,
      outputDirectory: dir,
      defaultSourceAttribution: _attributionController.text.trim().isEmpty
          ? 'Imported PGN Collection'
          : _attributionController.text.trim(),
    );
    setState(() {
      _localFeedback = 'Queued $added game(s) into batch queue.';
    });
  }

  Future<void> _handleExportSingle() async {
    if (widget.controller.plan == null || widget.controller.isPlanStale) {
      await _handleBuildPlan();
      if (widget.controller.plan == null) return;
    }
    final String dir = _resolveExportDirectory();
    final String targetPath = _outputPathController.text.trim().isNotEmpty
        ? _outputPathController.text.trim()
        : _joinOutputPath(
            dir,
            '${VideoExportController.sanitizeFilenameSlug(widget.controller.plan!.title)}.mp4',
          );
    _outputPathController.text = targetPath;
    await widget.controller.exportMp4(outputPath: targetPath);
  }

  Future<void> _handleShareLastExport() async {
    final String status = await widget.controller.shareLastExport();
    if (mounted) {
      setState(() {
        _localFeedback = status;
      });
    }
  }

  Future<void> _handleCopyOutputPath() async {
    final String path =
        widget.controller.lastResult?.outputPath ?? _outputPathController.text;
    await Clipboard.setData(ClipboardData(text: path));
    if (mounted) {
      setState(() {
        _localFeedback = 'Copied export path to clipboard.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final StudioBoardTheme t = widget.theme;
    final VideoExportController c = widget.controller;
    final VideoRenderPlanDto? plan = c.plan;
    final VideoPlyFrameSpecDto? previewSpec = c.currentPreviewSpec;

    return Column(
      key: const ValueKey<String>('video_studio_panel'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _buildHeader(t, c),
        const SizedBox(height: 10),
        if (c.errorMessage != null) ...<Widget>[
          _buildErrorBanner(t, c),
          const SizedBox(height: 8),
        ],
        if (_localFeedback != null) ...<Widget>[
          Text(
            _localFeedback!,
            key: const ValueKey<String>('video_local_feedback_text'),
            style: TextStyle(
              fontSize: 11.5,
              color: t.previewBorder,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
        ],
        _buildSourceCard(t, c),
        const SizedBox(height: 10),
        _buildFormatControlsCard(t, c),
        if (plan != null) ...<Widget>[
          const SizedBox(height: 10),
          _buildPreviewCard(t, c, plan, previewSpec),
        ],
        const SizedBox(height: 10),
        _buildExportCard(t, c),
        const SizedBox(height: 10),
        _buildBatchQueueCard(t, c),
      ],
    );
  }

  Widget _buildHeader(StudioBoardTheme t, VideoExportController c) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Game-to-Video Studio',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: t.panelText,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                c.capabilities.summary,
                key: const ValueKey<String>('video_capability_chip'),
                style: TextStyle(
                  fontSize: 11,
                  color: t.panelText.withValues(alpha: 0.72),
                ),
              ),
            ],
          ),
        ),
        if (widget.onClose != null)
          IconButton(
            key: const ValueKey<String>('video_studio_close_button'),
            tooltip: 'Close Video Studio',
            onPressed: widget.onClose,
            icon: Icon(Icons.close, color: t.panelText.withValues(alpha: 0.72)),
          ),
      ],
    );
  }

  Widget _buildErrorBanner(StudioBoardTheme t, VideoExportController c) {
    return Container(
      key: const ValueKey<String>('video_studio_error_banner'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.red.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.65)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(Icons.error_outline, size: 16, color: Colors.redAccent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              c.errorMessage!,
              style: TextStyle(fontSize: 12, color: t.panelText),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            onPressed: c.clearError,
            icon: Icon(Icons.close, size: 15, color: t.panelText.withValues(alpha: 0.72)),
          ),
        ],
      ),
    );
  }

  Widget _buildCardContainer(StudioBoardTheme t, {required Widget child, Key? key}) {
    return Container(
      key: key,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: t.panelSurface.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: t.previewBorder.withValues(alpha: 0.35)),
      ),
      child: child,
    );
  }

  Widget _buildSourceCard(StudioBoardTheme t, VideoExportController c) {
    return _buildCardContainer(
      t,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            '1. Game Source & Attribution',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: t.panelText,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              OutlinedButton.icon(
                key: const ValueKey<String>('video_source_current_session_button'),
                onPressed: c.isBusy ? null : _handleLoadCurrentSession,
                icon: const Icon(Icons.sports_esports_outlined, size: 16),
                label: const Text('Use Board Game'),
              ),
              OutlinedButton.icon(
                key: const ValueKey<String>('video_sample_miniature_button'),
                onPressed: c.isBusy
                    ? null
                    : () async {
                        _pgnController.text =
                            '[Event "Morphy Opera Box"]\n'
                            '[White "Paul Morphy"]\n'
                            '[Black "Duke Karl"]\n'
                            '[Source "Public Domain (1858)"]\n'
                            '[Result "1-0"]\n\n'
                            '1. e4 e5 {Open king symmetry} 2. Nf3 d6 3. d4 Bg4 '
                            '4. dxe5 Bxf3 5. Qxf3 dxe5 6. Bc4 Nf6 7. Qb3 Qe7 '
                            '8. Nc3 c6 9. Bg5 b5 10. Nxb5 cxb5 11. Bxb5+ Nbd7 1-0';
                        _titleController.text = 'Opera Miniature (1858)';
                        _attributionController.text =
                            'Public Domain — Paris Opera (1858)';
                        _titleEditedByUser = false;
                        _attributionEditedByUser = false;
                        await _handleBuildPlan();
                      },
                icon: const Icon(Icons.auto_awesome_outlined, size: 16),
                label: const Text('Sample PGN'),
              ),
            ],
          ),
          if (c.libraryGames.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              key: const ValueKey<String>('video_source_library_dropdown'),
              initialValue: _selectedLibraryId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Pick From GM Classics Library',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: c.libraryGames
                  .map(
                    (MasterGameEntryDto g) => DropdownMenuItem<String>(
                      value: g.id,
                      child: Text(
                        '${g.title} (${g.year})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(growable: false),
              onChanged: c.isBusy ? null : _handleSelectLibraryGame,
            ),
          ],
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey<String>('video_pgn_input_field'),
            controller: _pgnController,
            enabled: !c.isBusy,
            minLines: 2,
            maxLines: 4,
            onChanged: (_) => c.markPlanStale(),
            decoration: const InputDecoration(
              labelText: 'PGN Input (Single or Multi-Game Batch)',
              hintText: '[Event "..."]\n1. e4 e5 2. Nf3 Nc6 *',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  key: const ValueKey<String>('video_pgn_file_path_field'),
                  controller: _pgnFilePathController,
                  enabled: !c.isBusy,
                  decoration: const InputDecoration(
                    labelText: 'Or Local .pgn Path',
                    hintText: 'C:\\games\\match.pgn',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                key: const ValueKey<String>('video_load_pgn_file_button'),
                onPressed: c.isBusy ? null : _handleLoadPgnFile,
                child: const Text('Load File'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey<String>('video_title_input_field'),
            controller: _titleController,
            enabled: !c.isBusy,
            onChanged: (_) {
              _titleEditedByUser = true;
              c.markPlanStale();
            },
            decoration: const InputDecoration(
              labelText: 'Video Title',
              hintText: 'e.g. Morphy Opera Game',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey<String>('video_attribution_input_field'),
            controller: _attributionController,
            enabled: !c.isBusy,
            onChanged: (_) {
              _attributionEditedByUser = true;
              c.markPlanStale();
            },
            decoration: const InputDecoration(
              labelText: 'Legal Source Attribution (Rendered in Footer)',
              hintText: 'Auto-detected from PGN or Public Domain / User PGN',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              FilledButton.icon(
                key: const ValueKey<String>('video_build_plan_button'),
                onPressed: c.isBusy ? null : _handleBuildPlan,
                icon: const Icon(Icons.fact_check_outlined, size: 16),
                label: const Text('Validate & Preview'),
              ),
              OutlinedButton.icon(
                key: const ValueKey<String>('video_add_batch_button'),
                onPressed: c.isBusy ? null : _handleAddToBatch,
                icon: const Icon(Icons.playlist_add, size: 16),
                label: const Text('Add to Batch'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFormatControlsCard(StudioBoardTheme t, VideoExportController c) {
    return _buildCardContainer(
      t,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            '2. Aspect, Resolution, Audio & Overlays',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: t.panelText,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              ChoiceChip(
                key: const ValueKey<String>('video_aspect_16x9'),
                label: const Text('16:9'),
                selected: c.aspect == VideoAspectPresetDto.landscape16x9,
                onSelected: c.isBusy
                    ? null
                    : (_) => c.aspect = VideoAspectPresetDto.landscape16x9,
              ),
              ChoiceChip(
                key: const ValueKey<String>('video_aspect_9x16'),
                label: const Text('9:16'),
                selected: c.aspect == VideoAspectPresetDto.portrait9x16,
                onSelected: c.isBusy
                    ? null
                    : (_) => c.aspect = VideoAspectPresetDto.portrait9x16,
              ),
              ChoiceChip(
                key: const ValueKey<String>('video_aspect_1x1'),
                label: const Text('1:1'),
                selected: c.aspect == VideoAspectPresetDto.square1x1,
                onSelected: c.isBusy
                    ? null
                    : (_) => c.aspect = VideoAspectPresetDto.square1x1,
              ),
              ChoiceChip(
                key: const ValueKey<String>('video_res_720p'),
                label: const Text('720p'),
                selected: c.resolution == VideoResolutionPresetDto.hd720p,
                onSelected: c.isBusy
                    ? null
                    : (_) => c.resolution = VideoResolutionPresetDto.hd720p,
              ),
              ChoiceChip(
                key: const ValueKey<String>('video_res_1080p'),
                label: const Text('1080p'),
                selected: c.resolution == VideoResolutionPresetDto.fullHd1080p,
                onSelected: c.isBusy
                    ? null
                    : (_) =>
                        c.resolution = VideoResolutionPresetDto.fullHd1080p,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              ChoiceChip(
                key: const ValueKey<String>('video_fps_12'),
                label: const Text('12 fps'),
                selected: c.fps == 12,
                onSelected: c.isBusy ? null : (_) => c.fps = 12,
              ),
              ChoiceChip(
                key: const ValueKey<String>('video_fps_24'),
                label: const Text('24 fps'),
                selected: c.fps == 24,
                onSelected: c.isBusy ? null : (_) => c.fps = 24,
              ),
              ChoiceChip(
                key: const ValueKey<String>('video_fps_30'),
                label: const Text('30 fps'),
                selected: c.fps == 30,
                onSelected: c.isBusy ? null : (_) => c.fps = 30,
              ),
              ChoiceChip(
                label: const Text('Wood Audio'),
                selected: c.soundPreset == SoundThemePreset.woodThud,
                onSelected: c.isBusy
                    ? null
                    : (_) => c.soundPreset = SoundThemePreset.woodThud,
              ),
              ChoiceChip(
                label: const Text('Muted'),
                selected: c.soundPreset == SoundThemePreset.muted,
                onSelected: c.isBusy
                    ? null
                    : (_) => c.soundPreset = SoundThemePreset.muted,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              FilterChip(
                key: const ValueKey<String>('video_toggle_arrows'),
                label: const Text('Arrows'),
                selected: c.includeArrows,
                onSelected: c.isBusy ? null : (bool v) => c.includeArrows = v,
              ),
              FilterChip(
                key: const ValueKey<String>('video_toggle_annotations'),
                label: const Text('Comments'),
                selected: c.includeAnnotations,
                onSelected:
                    c.isBusy ? null : (bool v) => c.includeAnnotations = v,
              ),
              FilterChip(
                key: const ValueKey<String>('video_toggle_captions'),
                label: const Text('SRT/VTT'),
                selected: c.writeCompanionCaptions,
                onSelected: c.isBusy
                    ? null
                    : (bool v) => c.writeCompanionCaptions = v,
              ),
              FilterChip(
                key: const ValueKey<String>('video_toggle_flip'),
                label: const Text('Flip Board'),
                selected: c.flipped,
                onSelected: c.isBusy ? null : (bool v) => c.flipped = v,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Export Move Pace (Seconds per Move)',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: t.panelText.withValues(alpha: 0.78),
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <int>[800, 1200, 1800, 2500, 3500]
                .map(
                  (int ms) => ChoiceChip(
                    key: ValueKey<String>('video_pace_$ms'),
                    label: Text('${(ms / 1000).toStringAsFixed(1)}s/move'),
                    selected: c.msPerPly == ms,
                    onSelected: c.isBusy ? null : (_) => c.msPerPly = ms,
                  ),
                )
                .toList(growable: false),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewCard(
    StudioBoardTheme t,
    VideoExportController c,
    VideoRenderPlanDto plan,
    VideoPlyFrameSpecDto? spec,
  ) {
    final int maxIdx = (plan.frames.length - 1).clamp(0, 999999);
    final String elapsedSec =
        (c.currentPreviewElapsedMs / 1000).toStringAsFixed(1);
    final String totalSec = (plan.totalDurationMs / 1000).toStringAsFixed(1);
    final String annotationText =
        (spec?.comment != null && spec!.comment!.trim().isNotEmpty)
            ? spec.comment!.trim()
            : (spec == null || spec.ply == 0
                  ? 'Initial position — press Play or Step Forward to walk through the game.'
                  : 'Move ${spec.moveNumberLabel} (${spec.fromSquare ?? ""} -> ${spec.toSquare ?? ""})');

    return _buildCardContainer(
      t,
      key: const ValueKey<String>('video_preview_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            '3. Storyboard Preview (${plan.width}x${plan.height} @ ${plan.fps} fps)',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: t.panelText,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Attribution: ${plan.sourceAttribution}',
            key: const ValueKey<String>('video_preview_attribution_banner'),
            style: TextStyle(
              fontSize: 11,
              color: t.panelText.withValues(alpha: 0.72),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  spec == null
                      ? 'Ready'
                      : 'Ply ${spec.ply}/$maxIdx: ${spec.moveNumberLabel}',
                  key: const ValueKey<String>('video_preview_move_label'),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: t.panelText,
                  ),
                ),
              ),
              Text(
                '${elapsedSec}s / ${totalSec}s',
                key: const ValueKey<String>('video_preview_time_label'),
                style: TextStyle(
                  fontSize: 11.5,
                  color: t.panelText.withValues(alpha: 0.78),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Container(
            key: const ValueKey<String>('video_preview_annotation_card'),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: t.workspaceBackground.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: t.previewBorder.withValues(alpha: 0.35),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: 14,
                      color: t.previewBorder,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Move Annotation',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: t.previewBorder,
                      ),
                    ),
                    if (spec?.checkingKingSquare != null) ...<Widget>[
                      const SizedBox(width: 8),
                      Text(
                        'CHECK',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: t.checkRing,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  annotationText,
                  style: TextStyle(fontSize: 11.5, color: t.panelText),
                ),
              ],
            ),
          ),
          if (maxIdx > 0)
            Slider(
              key: const ValueKey<String>('video_preview_scrubber'),
              min: 0,
              max: maxIdx.toDouble(),
              divisions: maxIdx,
              value: c.previewPlyIndex.clamp(0, maxIdx).toDouble(),
              onChanged: (double v) => c.jumpToPreviewPly(v.round()),
            ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              OutlinedButton.icon(
                key: const ValueKey<String>('video_preview_rewind_button'),
                onPressed: c.previewPlyIndex > 0 ? c.rewindToStart : null,
                icon: const Icon(Icons.fast_rewind_rounded, size: 16),
                label: const Text('Rewind'),
              ),
              OutlinedButton.icon(
                key: const ValueKey<String>('video_preview_prev_button'),
                onPressed: c.previewPlyIndex > 0 ? c.previousPreviewPly : null,
                icon: const Icon(Icons.skip_previous_rounded, size: 16),
                label: const Text('Prev'),
              ),
              FilledButton.icon(
                key: const ValueKey<String>('video_preview_play_button'),
                onPressed: c.togglePreviewPlayback,
                icon: Icon(
                  c.isPreviewPlaying
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                  size: 16,
                ),
                label: Text(c.isPreviewPlaying ? 'Pause' : 'Play'),
              ),
              OutlinedButton.icon(
                key: const ValueKey<String>('video_preview_next_button'),
                onPressed: c.previewPlyIndex < maxIdx ? c.nextPreviewPly : null,
                icon: const Icon(Icons.skip_next_rounded, size: 16),
                label: const Text('Next'),
              ),
              OutlinedButton.icon(
                key: const ValueKey<String>('video_preview_end_button'),
                onPressed: c.previewPlyIndex < maxIdx ? c.jumpToEnd : null,
                icon: const Icon(Icons.fast_forward_rounded, size: 16),
                label: const Text('End'),
              ),
              FilterChip(
                key: const ValueKey<String>('video_preview_loop_toggle'),
                label: const Text('Loop'),
                selected: c.loopPlayback,
                onSelected: c.setLoopPlayback,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Playback Speed (${c.playbackSpeed}x)',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: t.panelText.withValues(alpha: 0.78),
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: VideoExportController.supportedPlaybackSpeeds
                .map(
                  (double spd) => ChoiceChip(
                    key: ValueKey<String>(
                      'video_speed_${spd.toString().replaceAll('.', '_')}',
                    ),
                    label: Text('${spd}x'),
                    selected: (c.playbackSpeed - spd).abs() < 0.001,
                    onSelected: (_) => c.setPlaybackSpeed(spd),
                  ),
                )
                .toList(growable: false),
          ),
          if (plan.frames.length > 1) ...<Widget>[
            const SizedBox(height: 8),
            SizedBox(
              key: const ValueKey<String>('video_preview_move_chips'),
              height: 32,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: plan.frames.length,
                separatorBuilder: (BuildContext _, int _) =>
                    const SizedBox(width: 4),
                itemBuilder: (BuildContext context, int i) {
                  final VideoPlyFrameSpecDto f = plan.frames[i];
                  final bool selected = i == c.previewPlyIndex;
                  final bool annotated =
                      f.comment != null && f.comment!.trim().isNotEmpty;
                  return ActionChip(
                    visualDensity: VisualDensity.compact,
                    backgroundColor: selected
                        ? t.selectedSquareTint.withValues(alpha: 0.6)
                        : null,
                    label: Text(
                      annotated && f.ply > 0
                          ? '${f.moveNumberLabel}*'
                          : f.moveNumberLabel,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                    onPressed: () => c.jumpToPreviewPly(i),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildExportCard(StudioBoardTheme t, VideoExportController c) {
    final bool encoding = c.state == VideoExportState.encoding;
    final VideoEncodeResult? res = c.lastResult;
    return _buildCardContainer(
      t,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            '4. Export & Share MP4',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: t.panelText,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey<String>('video_output_path_field'),
            controller: _outputPathController,
            enabled: !c.isBusy,
            onChanged: (_) => _outputEditedByUser = true,
            decoration: const InputDecoration(
              labelText: 'Output MP4 Path',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 8),
          if (encoding) ...<Widget>[
            LinearProgressIndicator(
              key: const ValueKey<String>('video_export_progress_bar'),
              value: c.progressFraction,
            ),
            const SizedBox(height: 4),
            Text(
              'Encoding ${(c.progressFraction * 100).toStringAsFixed(0)}% '
              '(${c.lastProgress?.encodedFrames ?? 0}/${c.lastProgress?.totalFrames ?? 0} frames)',
              style: TextStyle(fontSize: 11.5, color: t.panelText.withValues(alpha: 0.72)),
            ),
            const SizedBox(height: 6),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              if (!encoding)
                FilledButton.icon(
                  key: const ValueKey<String>('video_export_mp4_button'),
                  onPressed: c.isBatchRunning ? null : _handleExportSingle,
                  icon: const Icon(Icons.movie_creation_outlined, size: 16),
                  label: const Text('Export MP4'),
                )
              else
                OutlinedButton.icon(
                  key: const ValueKey<String>('video_cancel_export_button'),
                  onPressed: c.cancelExport,
                  icon: const Icon(Icons.cancel_outlined, size: 16),
                  label: const Text('Cancel Export'),
                ),
              if (res != null && res.succeeded) ...<Widget>[
                OutlinedButton.icon(
                  key: const ValueKey<String>('video_share_export_button'),
                  onPressed: _handleShareLastExport,
                  icon: const Icon(Icons.download_outlined, size: 16),
                  label: Text(kIsWeb ? 'Download MP4' : 'Save / Share'),
                ),
                OutlinedButton.icon(
                  key: const ValueKey<String>('video_copy_path_button'),
                  onPressed: _handleCopyOutputPath,
                  icon: const Icon(Icons.copy, size: 15),
                  label: const Text('Copy Path'),
                ),
              ],
            ],
          ),
          if (res != null && res.succeeded) ...<Widget>[
            const SizedBox(height: 8),
            Container(
              key: const ValueKey<String>('video_export_result_card'),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: Colors.greenAccent.withValues(alpha: 0.45),
                ),
              ),
              child: Text(
                'Exported ${res.encodedFrames} frames • '
                '${(res.fileSizeBytes / 1024).toStringAsFixed(1)} KB • '
                'Backend: ${res.provenanceTag}'
                '${res.mp4Inspection != null ? " • MP4 atoms: ftyp/moov/mdat" : ""}',
                style: TextStyle(fontSize: 11.5, color: t.panelText),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBatchQueueCard(StudioBoardTheme t, VideoExportController c) {
    return _buildCardContainer(
      t,
      key: const ValueKey<String>('video_batch_queue_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '5. Batch Queue (${c.batchCompletedCount}/${c.batchQueue.length})',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: t.panelText,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              if (!c.isBatchRunning)
                FilledButton.icon(
                  key: const ValueKey<String>('video_run_batch_button'),
                  onPressed: c.batchQueue.any(
                    (VideoBatchQueueItem i) =>
                        i.status == VideoBatchItemStatus.queued,
                  )
                      ? () => unawaited(c.runBatchQueue())
                      : null,
                  icon: const Icon(Icons.playlist_play, size: 16),
                  label: const Text('Run Batch'),
                )
              else
                OutlinedButton.icon(
                  key: const ValueKey<String>('video_cancel_batch_button'),
                  onPressed: c.cancelBatch,
                  icon: const Icon(Icons.stop_circle_outlined, size: 16),
                  label: const Text('Cancel Batch'),
                ),
              OutlinedButton.icon(
                key: const ValueKey<String>('video_clear_batch_button'),
                onPressed: (!c.isBatchRunning && c.batchQueue.isNotEmpty)
                    ? c.clearBatchQueue
                    : null,
                icon: const Icon(Icons.delete_sweep_outlined, size: 16),
                label: const Text('Clear'),
              ),
            ],
          ),
          if (c.batchQueue.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            for (final VideoBatchQueueItem item in c.batchQueue)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  key: ValueKey<String>('video_batch_item_${item.id}'),
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            item.title,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: t.panelText,
                            ),
                          ),
                          Text(
                            item.errorMessage != null
                                ? '${item.status.name}: ${item.errorMessage}'
                                : '${item.status.name} • ${(item.progressFraction * 100).toStringAsFixed(0)}%',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: item.status == VideoBatchItemStatus.failed
                                  ? Colors.redAccent
                                  : t.panelText.withValues(alpha: 0.72),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!c.isBatchRunning)
                      IconButton(
                        key: ValueKey<String>('video_batch_remove_${item.id}'),
                        visualDensity: VisualDensity.compact,
                        onPressed: () => c.removeBatchItem(item.id),
                        icon: Icon(
                          Icons.close,
                          size: 16,
                          color: t.panelText.withValues(alpha: 0.72),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
