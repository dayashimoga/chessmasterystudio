import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../board/board_theme.dart';
import '../bridge/bridge_models.dart';
import '../curriculum/curriculum_models.dart';
import 'adaptive_models.dart';
import 'adaptive_training_controller.dart';

/// Timed Tactical Modes (`3-Min Rush`, `5-Min Rush`, `Survival 3-Strikes`)
/// feeding directly into Rust FSRS v4.5 cards & Mistake DNA (`Subphase 15.1.2`).
class TimedTacticalPanel extends StatefulWidget {
  const TimedTacticalPanel({
    super.key,
    required this.controller,
    required this.theme,
    this.onPresentationChanged,
    this.onViewMistakeDna,
    this.timeBudgetOverride,
  });

  final AdaptiveTrainingController controller;
  final StudioBoardTheme theme;
  final ValueChanged<LessonBoardPresentation?>? onPresentationChanged;
  final VoidCallback? onViewMistakeDna;
  final Duration? timeBudgetOverride;

  @override
  State<TimedTacticalPanel> createState() => _TimedTacticalPanelState();
}

class _TimedTacticalPanelState extends State<TimedTacticalPanel> {
  TimedTacticsModeDto _mode = TimedTacticsModeDto.rush3m;
  List<TacticalLadderPuzzleDto> _ladder = const <TacticalLadderPuzzleDto>[];
  bool _loadingLadder = false;
  String? _error;

  bool _running = false;
  bool _busy = false;
  int _puzzleIndex = 0;
  int _solved = 0;
  int _strikes = 0;
  int _streak = 0;
  int _bestStreak = 0;
  String? _liveStatus;

  Timer? _clockTimer;
  final Stopwatch _runStopwatch = Stopwatch();
  final Stopwatch _puzzleStopwatch = Stopwatch();
  int _remainingMs = 0;

  ExerciseStateDto? _activeExercise;
  CommittedTransitionDto? _transition;
  final List<TimedTacticalAttemptDto> _attempts = <TimedTacticalAttemptDto>[];
  TimedTacticalRunSummaryDto? _lastSummary;

  @override
  void initState() {
    super.initState();
    unawaited(_loadLadder());
  }

  @override
  void dispose() {
    _stopTimers();
    _disposeExerciseQuietly();
    super.dispose();
  }

  void _stopTimers() {
    _clockTimer?.cancel();
    _clockTimer = null;
    _runStopwatch.stop();
    _puzzleStopwatch.stop();
  }

  void _disposeExerciseQuietly() {
    final ExerciseStateDto? ex = _activeExercise;
    _activeExercise = null;
    _transition = null;
    if (ex != null) {
      widget.controller.bridge.destroyExercise(ex.exerciseId).ignore();
    }
  }

  Future<void> _loadLadder() async {
    setState(() {
      _loadingLadder = true;
      _error = null;
    });
    try {
      final List<TacticalLadderPuzzleDto> list =
          await widget.controller.loadTimedTacticalLadder();
      if (!mounted) return;
      setState(() {
        _ladder = list;
        _loadingLadder = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Unable to load tactical ladder: $e';
        _loadingLadder = false;
      });
    }
  }

  Future<void> _startRun() async {
    if (_running || _ladder.isEmpty || _busy) return;
    _stopTimers();
    _disposeExerciseQuietly();

    final int budgetMs = widget.timeBudgetOverride?.inMilliseconds ??
        (_mode.durationSeconds * 1000);
    setState(() {
      _running = true;
      _busy = true;
      _puzzleIndex = 0;
      _solved = 0;
      _strikes = 0;
      _streak = 0;
      _bestStreak = 0;
      _remainingMs = budgetMs;
      _attempts.clear();
      _lastSummary = null;
      _error = null;
      _liveStatus = '${_mode.displayTitle} started — solve cleanly & fast!';
    });

    _runStopwatch
      ..reset()
      ..start();
    _clockTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted || !_running) return;
      if (_mode.isTimed || widget.timeBudgetOverride != null) {
        final int left =
            math.max(0, budgetMs - _runStopwatch.elapsedMilliseconds);
        if (left <= 0) {
          setState(() => _remainingMs = 0);
          unawaited(_finishRun(reason: 'Time expired'));
          return;
        }
        setState(() => _remainingMs = left);
      } else {
        setState(() => _remainingMs = _runStopwatch.elapsedMilliseconds);
      }
    });

    await _loadPuzzleAt(0);
  }

  Future<void> _loadPuzzleAt(int index) async {
    if (!_running) return;
    if (index >= _ladder.length) {
      await _finishRun(reason: 'Ladder completed');
      return;
    }
    _disposeExerciseQuietly();
    final TacticalLadderPuzzleDto p = _ladder[index];
    try {
      final ExerciseStateDto ex = await widget.controller.bridge.startExercise(
        p.moduleId,
        p.itemId,
      );
      if (!mounted || !_running) {
        widget.controller.bridge.destroyExercise(ex.exerciseId).ignore();
        return;
      }
      _puzzleStopwatch
        ..reset()
        ..start();
      setState(() {
        _puzzleIndex = index;
        _activeExercise = ex;
        _transition = null;
        _busy = false;
      });
      _emitBoard();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Puzzle load error: $e';
        _busy = false;
      });
      await _finishRun(reason: 'Aborted on error');
    }
  }

  void _emitBoard() {
    final ExerciseStateDto? ex = _activeExercise;
    if (ex == null) return;
    widget.onPresentationChanged?.call(
      LessonBoardPresentation(
        snapshot: ex.snapshot,
        transition: _transition,
        legalMoves: ex.completed ? const <LegalMoveDto>[] : ex.legalMoves,
        onExerciseMove: ex.completed ? null : _submitPuzzleMove,
      ),
    );
  }

  Future<void> _submitPuzzleMove(
    String from,
    String to, {
    PieceKindDto? promotion,
  }) async {
    final ExerciseStateDto? ex = _activeExercise;
    if (!_running || ex == null || _busy || _puzzleIndex >= _ladder.length) {
      return;
    }
    final TacticalLadderPuzzleDto p = _ladder[_puzzleIndex];
    setState(() => _busy = true);
    try {
      final ExerciseMoveResultDto res =
          await widget.controller.bridge.submitExerciseMove(
        ex.exerciseId,
        from,
        to,
        promotion: promotion,
      );
      if (!mounted || !_running) return;

      if (!res.accepted) {
        _puzzleStopwatch.stop();
        final int elapsedPuzzleMs =
            math.max(100, _puzzleStopwatch.elapsedMilliseconds);
        _attempts.add(
          TimedTacticalAttemptDto(
            moduleId: p.moduleId,
            itemId: p.itemId,
            motif: p.motif,
            phase: p.phase,
            solved: false,
            wrongMoves: 1,
            solveTimeMs: elapsedPuzzleMs,
          ),
        );
        final int nextStrikes = _strikes + 1;
        setState(() {
          _strikes = nextStrikes;
          _streak = 0;
          _liveStatus =
              'Strike $nextStrikes/${_mode.maxStrikes} on ${p.motif.replaceAll("_", " ")} — ${res.state.lastDiagnosis ?? "incorrect tactic"}';
        });
        if (nextStrikes >= _mode.maxStrikes) {
          await _finishRun(reason: '3 strikes reached');
          return;
        }
        await _loadPuzzleAt(_puzzleIndex + 1);
        return;
      }

      setState(() {
        _activeExercise = res.state;
        _transition = res.opponentReplyTransition ?? res.learnerTransition;
      });
      _emitBoard();

      if (res.state.completed) {
        _puzzleStopwatch.stop();
        final int elapsedPuzzleMs =
            math.max(100, _puzzleStopwatch.elapsedMilliseconds);
        _attempts.add(
          TimedTacticalAttemptDto(
            moduleId: p.moduleId,
            itemId: p.itemId,
            motif: p.motif,
            phase: p.phase,
            solved: true,
            wrongMoves: 0,
            solveTimeMs: elapsedPuzzleMs,
          ),
        );
        final int nextStreak = _streak + 1;
        setState(() {
          _solved++;
          _streak = nextStreak;
          _bestStreak = math.max(_bestStreak, nextStreak);
          _liveStatus =
              'Solved ${p.motif.replaceAll("_", " ")}! Streak: $nextStreak';
        });
        await _loadPuzzleAt(_puzzleIndex + 1);
        return;
      }

      if (mounted) {
        setState(() => _busy = false);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Puzzle check error: $e';
        _busy = false;
      });
    }
  }

  Future<void> _finishRun({required String reason}) async {
    if (!_running) return;
    _stopTimers();
    _disposeExerciseQuietly();
    final int totalElapsedMs = math.max(100, _runStopwatch.elapsedMilliseconds);
    setState(() {
      _running = false;
      _busy = true;
      _liveStatus = reason;
    });
    widget.onPresentationChanged?.call(null);

    try {
      final TimedTacticalRunSummaryDto summary =
          await widget.controller.ingestTimedTacticalRun(
        mode: _mode,
        elapsedMs: totalElapsedMs,
        attempts: List<TimedTacticalAttemptDto>.of(_attempts),
        puzzleCatalog: _ladder,
      );
      if (!mounted) return;
      setState(() {
        _lastSummary = summary;
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Failed to record run: $e';
        _busy = false;
      });
    }
  }

  String _formatClock(int ms) {
    final int totalSec = (ms / 1000).ceil().clamp(0, 36000);
    final int mins = totalSec ~/ 60;
    final int secs = totalSec % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final StudioBoardTheme theme = widget.theme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color muted = theme.panelText.withValues(alpha: 0.72);
    final TacticalLadderPuzzleDto? currentPuzzle =
        (_running && _puzzleIndex < _ladder.length)
            ? _ladder[_puzzleIndex]
            : null;

    return Container(
      key: const ValueKey<String>('timed_tactical_panel'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: theme.workspaceBackground.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.previewBorder.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.bolt_rounded, size: 18, color: scheme.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Timed Tactical Modes (${_ladder.length} FIDE Puzzles)',
                  style: TextStyle(
                    color: theme.panelText,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (_loadingLadder)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Every solved or missed tactic automatically updates FSRS v4.5 spacing and your Mistake DNA profile.',
            style: TextStyle(color: muted, fontSize: 11.5),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final TimedTacticsModeDto mode in TimedTacticsModeDto.values)
                ChoiceChip(
                  key: ValueKey<String>('tactics_mode_${mode.wireName}'),
                  label: Text(
                    mode.displayTitle,
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  selected: _mode == mode,
                  onSelected: _running
                      ? null
                      : (_) => setState(() => _mode = mode),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: FilledButton.icon(
                  key: const ValueKey<String>('tactics_start_button'),
                  onPressed: (_running || _loadingLadder || _ladder.isEmpty)
                      ? null
                      : _startRun,
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: Text('Start ${_mode.displayTitle}'),
                ),
              ),
              if (_running) ...<Widget>[
                const SizedBox(width: 8),
                OutlinedButton(
                  key: const ValueKey<String>('tactics_end_run_button'),
                  onPressed: _busy
                      ? null
                      : () => unawaited(_finishRun(reason: 'Ended by player')),
                  child: const Text('End Run'),
                ),
              ],
            ],
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: TextStyle(color: theme.checkRing, fontSize: 12),
            ),
          ],
          if (_running) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              key: const ValueKey<String>('tactics_live_hud'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: scheme.primary.withValues(alpha: 0.45)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    children: <Widget>[
                      Text(
                        _mode.isTimed
                            ? 'Clock: ${_formatClock(_remainingMs)}'
                            : 'Elapsed: ${_formatClock(_remainingMs)}',
                        key: const ValueKey<String>('tactics_clock_text'),
                        style: TextStyle(
                          color: theme.panelText,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'Solved: $_solved',
                        key: const ValueKey<String>('tactics_solved_text'),
                        style: TextStyle(
                          color: Colors.green.shade400,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'Strikes: $_strikes/${_mode.maxStrikes}',
                        key: const ValueKey<String>('tactics_strikes_text'),
                        style: TextStyle(
                          color: _strikes > 0
                              ? theme.checkRing
                              : theme.panelText,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'Streak: $_streak',
                        style: TextStyle(color: theme.panelText, fontSize: 12),
                      ),
                    ],
                  ),
                  if (currentPuzzle != null) ...<Widget>[
                    const SizedBox(height: 6),
                    Text(
                      'Puzzle #${_puzzleIndex + 1} · Tier ${currentPuzzle.tier} · Theme: ${currentPuzzle.motif.replaceAll('_', ' ')} (${currentPuzzle.title})',
                      style: TextStyle(color: muted, fontSize: 11.5),
                    ),
                  ],
                  if (_liveStatus != null) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(
                      _liveStatus!,
                      style: TextStyle(color: theme.panelText, fontSize: 11.5),
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (_lastSummary != null) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              key: const ValueKey<String>('tactics_run_summary_card'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: scheme.secondaryContainer.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: scheme.secondary.withValues(alpha: 0.5),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    _lastSummary!.summary,
                    style: TextStyle(
                      color: theme.panelText,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Pace: ${_lastSummary!.puzzlesPerMinute.toStringAsFixed(1)} puzzles/min · Best streak: ${_lastSummary!.bestStreak} · Synced ${_lastSummary!.recordedEvents.length} event(s) into FSRS & Mistake DNA.',
                    style: TextStyle(color: muted, fontSize: 11.5),
                  ),
                  if (widget.onViewMistakeDna != null) ...<Widget>[
                    const SizedBox(height: 8),
                    FilledButton.tonalIcon(
                      key: const ValueKey<String>('tactics_view_dna_button'),
                      onPressed: widget.onViewMistakeDna,
                      icon: const Icon(Icons.analytics_outlined, size: 16),
                      label: const Text('Inspect Updated Mistake DNA'),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
