import 'package:flutter/material.dart';

import '../board/board_theme.dart';
import '../bridge/bridge_models.dart';
import '../curriculum/learning_path_models.dart';
import '../engine/engine_controller.dart';
import 'chess_clock.dart';
import 'play_mode_controller.dart';
import 'play_models.dart';

/// Compact digital chess clock HUD rendered cleanly above/around the board when playing timed games.
class PlayClockBar extends StatelessWidget {
  const PlayClockBar({
    super.key,
    required this.clock,
    required this.humanColor,
    required this.theme,
  });

  final ChessClockController clock;
  final ChessColorDto humanColor;
  final StudioBoardTheme theme;

  @override
  Widget build(BuildContext context) {
    if (!clock.isTimed) {
      return const SizedBox.shrink();
    }
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: clock,
      builder: (BuildContext context, Widget? _) {
        return Row(
          key: const ValueKey<String>('play_clock_bar'),
          children: <Widget>[
            Expanded(
              child: _buildClockTile(
                context,
                keyName: 'play_clock_white',
                label: humanColor == ChessColorDto.white
                    ? 'You (White)'
                    : 'Engine (White)',
                ms: clock.whiteRemainingMs,
                active: clock.activeTurn == ChessColorDto.white,
                flagged: clock.flaggedColor == ChessColorDto.white,
                scheme: scheme,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildClockTile(
                context,
                keyName: 'play_clock_black',
                label: humanColor == ChessColorDto.black
                    ? 'You (Black)'
                    : 'Engine (Black)',
                ms: clock.blackRemainingMs,
                active: clock.activeTurn == ChessColorDto.black,
                flagged: clock.flaggedColor == ChessColorDto.black,
                scheme: scheme,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildClockTile(
    BuildContext context, {
    required String keyName,
    required String label,
    required int ms,
    required bool active,
    required bool flagged,
    required ColorScheme scheme,
  }) {
    final Color bg = flagged
        ? scheme.errorContainer
        : (active ? scheme.primaryContainer : scheme.surfaceContainerLow);
    final Color fg = flagged
        ? scheme.onErrorContainer
        : (active ? scheme.onPrimaryContainer : scheme.onSurface);
    return Container(
      key: ValueKey<String>(keyName),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: active ? scheme.primary : scheme.outlineVariant,
          width: active ? 1.8 : 1.0,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: fg),
            ),
          ),
          Text(
            ChessClockController.formatMs(ms),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

/// Playing Mode controls: opponent Elo/difficulty preset, playing style, time
/// control, color choice, pre-move toggle, match actions, and honest status.
class PlayPanelWidget extends StatelessWidget {
  const PlayPanelWidget({
    super.key,
    required this.playController,
    required this.engineController,
    required this.snapshot,
    required this.theme,
    this.onOpenReview,
    this.onOpenEngineManager,
    this.onLaunchSimulation,
  });

  final PlayModeController playController;
  final EngineController engineController;
  final BoardSnapshotDto? snapshot;
  final StudioBoardTheme theme;
  final VoidCallback? onOpenReview;
  final VoidCallback? onOpenEngineManager;
  final void Function(String fen, String title)? onLaunchSimulation;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        playController,
        engineController,
      ]),
      builder: (BuildContext context, Widget? _) {
        final bool active = playController.isGameActive;
        final String? claimable = snapshot?.claimableDraw;

        return Column(
          key: const ValueKey<String>('play_mode_panel'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'Play vs Calibrated Engine',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: scheme.primary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                ChoiceChip(
                  key: const ValueKey<String>('play_color_white'),
                  label: const Text('Play White'),
                  selected: playController.humanColor == ChessColorDto.white,
                  onSelected: active
                      ? null
                      : (_) =>
                            playController.setHumanColor(ChessColorDto.white),
                ),
                ChoiceChip(
                  key: const ValueKey<String>('play_color_black'),
                  label: const Text('Play Black'),
                  selected: playController.humanColor == ChessColorDto.black,
                  onSelected: active
                      ? null
                      : (_) =>
                            playController.setHumanColor(ChessColorDto.black),
                ),
              ],
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<PlayOpponentMode>(
              key: const ValueKey<String>('play_opponent_mode_dropdown'),
              initialValue: playController.opponentMode,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Opponent Engine Mode',
                isDense: true,
                border: OutlineInputBorder(),
              ),
              items: PlayOpponentMode.values
                  .map(
                    (PlayOpponentMode m) => DropdownMenuItem<PlayOpponentMode>(
                      value: m,
                      child: Text(
                        m.label,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  )
                  .toList(growable: false),
              onChanged: (PlayOpponentMode? v) {
                if (v != null) playController.setOpponentMode(v);
              },
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<OpponentDifficultyPresetDto>(
              key: const ValueKey<String>('play_difficulty_dropdown'),
              initialValue: playController.difficulty,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Opponent Difficulty (UCI_Elo / Skill Level)',
                isDense: true,
                border: OutlineInputBorder(),
              ),
              items: OpponentDifficultyPresetDto.values
                  .map(
                    (OpponentDifficultyPresetDto d) =>
                        DropdownMenuItem<OpponentDifficultyPresetDto>(
                          value: d,
                          child: Text(
                            d.label,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                  )
                  .toList(growable: false),
              onChanged: active
                  ? null
                  : (OpponentDifficultyPresetDto? v) {
                      if (v != null) playController.setDifficulty(v);
                    },
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<OpponentPlayingStyleDto>(
              key: const ValueKey<String>('play_style_dropdown'),
              initialValue: playController.style,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Playing Style (Multi-PV Line Filter)',
                isDense: true,
                border: OutlineInputBorder(),
              ),
              items: OpponentPlayingStyleDto.values
                  .map(
                    (OpponentPlayingStyleDto s) =>
                        DropdownMenuItem<OpponentPlayingStyleDto>(
                          value: s,
                          child: Text(
                            s.label,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                  )
                  .toList(growable: false),
              onChanged: (OpponentPlayingStyleDto? v) {
                if (v != null) playController.setStyle(v);
              },
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<TimeControlPresetDto>(
              key: const ValueKey<String>('play_time_control_dropdown'),
              initialValue: playController.timeControl,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Time Control',
                isDense: true,
                border: OutlineInputBorder(),
              ),
              items: TimeControlPresetDto.values
                  .map(
                    (TimeControlPresetDto t) =>
                        DropdownMenuItem<TimeControlPresetDto>(
                          value: t,
                          child: Text(
                            t.label,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                  )
                  .toList(growable: false),
              onChanged: active
                  ? null
                  : (TimeControlPresetDto? v) {
                      if (v != null) playController.setTimeControl(v);
                    },
            ),
            const SizedBox(height: 6),
            SwitchListTile.adaptive(
              key: const ValueKey<String>('play_premove_switch'),
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text(
                'Enable Pre-Move Queueing',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              value: playController.allowPreMove,
              onChanged: playController.setAllowPreMove,
            ),
            const SizedBox(height: 6),
            FilledButton.icon(
              key: const ValueKey<String>('play_start_button'),
              onPressed: () => playController.startNewGame(),
              icon: const Icon(Icons.play_arrow_rounded, size: 18),
              label: Text(
                playController.isPlayingGame
                    ? 'Restart Engine Match'
                    : 'Start Engine Match',
              ),
            ),
            if (playController.isPlayingGame) ...<Widget>[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  OutlinedButton(
                    key: const ValueKey<String>('play_resign_button'),
                    onPressed: active ? playController.resign : null,
                    child: const Text('Resign'),
                  ),
                  OutlinedButton(
                    key: const ValueKey<String>('play_takeback_button'),
                    onPressed: active ? playController.takeback : null,
                    child: const Text('Takeback'),
                  ),
                  if (claimable != null)
                    FilledButton.tonal(
                      key: const ValueKey<String>('play_claim_draw_button'),
                      onPressed: active ? playController.claimDraw : null,
                      child: const Text('Claim Draw'),
                    ),
                ],
              ),
            ],
            if (onOpenReview != null) ...<Widget>[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const ValueKey<String>('play_open_review_button'),
                onPressed: onOpenReview,
                icon: const Icon(Icons.rate_review_outlined, size: 16),
                label: const Text('Post-Game Review'),
              ),
            ],
            const SizedBox(height: 10),
            Container(
              key: const ValueKey<String>('play_engine_status_banner'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: !playController.hasAnyPlayableOpponent
                    ? scheme.surfaceContainerHighest
                    : (playController.isUsingBuiltInOpponent
                          ? scheme.secondaryContainer
                          : scheme.primaryContainer),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Text(
                !playController.hasAnyPlayableOpponent
                    ? (engineController.unavailableReason ??
                          'Engine Unavailable — connect a Stockfish UCI binary to play against calibrated engine opponents.')
                    : (playController.isUsingBuiltInOpponent
                          ? (playController.engineThinking
                                ? 'Built-In Tactician (Offline — Not Stockfish) thinking (${playController.difficulty.label}, ${playController.style.label})...'
                                : 'Built-In Tactician (Offline — Not Stockfish) active — ${playController.difficulty.label}, ${playController.style.label}. Legal FIDE sparring ready; connect Stockfish in Engine Manager for UCI grandmaster play.')
                          : (playController.engineThinking
                                ? '${engineController.status.engineName ?? "Stockfish"} thinking (depth ${playController.difficulty.searchDepth}, ${playController.style.label})...'
                                : '${engineController.status.engineName ?? "Stockfish"} ready — ${playController.difficulty.label}, ${playController.style.label}')),
                style: TextStyle(
                  fontSize: 12,
                  color: !playController.hasAnyPlayableOpponent
                      ? scheme.onSurface
                      : (playController.isUsingBuiltInOpponent
                            ? scheme.onSecondaryContainer
                            : scheme.onPrimaryContainer),
                ),
              ),
            ),
            if (onOpenEngineManager != null) ...<Widget>[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const ValueKey<String>('open_engine_manager_play_button'),
                onPressed: onOpenEngineManager,
                icon: const Icon(Icons.memory_rounded, size: 16),
                label: Text(
                  engineController.isAvailable
                      ? 'Engine Manager & Strength'
                      : 'Configure Stockfish (Engine Manager)',
                ),
              ),
            ],
            if (playController.queuedPreMove != null) ...<Widget>[
              const SizedBox(height: 8),
              Container(
                key: const ValueKey<String>('play_premove_banner'),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: scheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Pre-Move Queued: ${playController.queuedPreMove!.from} -> ${playController.queuedPreMove!.to}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: scheme.onSecondaryContainer,
                        ),
                      ),
                    ),
                    TextButton(
                      key: const ValueKey<String>('play_clear_premove_button'),
                      onPressed: playController.clearPreMove,
                      child: const Text('Cancel'),
                    ),
                  ],
                ),
              ),
            ],
            if (playController.resultLabel != null) ...<Widget>[
              const SizedBox(height: 8),
              Container(
                key: const ValueKey<String>('play_result_banner'),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.tertiaryContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  playController.resultLabel!,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: scheme.onTertiaryContainer,
                  ),
                ),
              ),
            ],
            if (playController.lastEngineMoveReason != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                playController.lastEngineMoveReason!,
                key: const ValueKey<String>('play_style_reason_text'),
                style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
              ),
            ],
            if (onLaunchSimulation != null) ...<Widget>[
              const SizedBox(height: 12),
              Container(
                key: const ValueKey<String>('play_simulation_card'),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Guided Practice Simulations (vs AI)',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: scheme.primary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Load key endgame & tactical scenarios directly against the engine.',
                      style: TextStyle(
                        fontSize: 11,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: <Widget>[
                        for (final GuidedSimulationPreset sim
                            in GuidedSimulationPreset.presets)
                          ActionChip(
                            key: ValueKey<String>('play_sim_${sim.id}'),
                            avatar: const Icon(
                              Icons.sports_esports_outlined,
                              size: 14,
                            ),
                            label: Text(
                              sim.label,
                              style: const TextStyle(fontSize: 11),
                            ),
                            tooltip: sim.subtitle,
                            onPressed: () =>
                                onLaunchSimulation!(sim.fen, sim.label),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            if (playController.statusMessage != null) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                playController.statusMessage!,
                key: const ValueKey<String>('play_status_message'),
                style: TextStyle(fontSize: 11, color: scheme.tertiary),
              ),
            ],
          ],
        );
      },
    );
  }
}
