import 'package:flutter/material.dart';

import '../board/board_theme.dart';
import '../bridge/bridge_models.dart';
import 'labs_models.dart';
import 'visualization_labs_controller.dart';

/// Stage 8.3 Visualization, Blindfold Chess, Knight-Tour & Memory Recall Labs panel.
class VisualizationLabsPanel extends StatelessWidget {
  const VisualizationLabsPanel({
    super.key,
    required this.controller,
    required this.theme,
    required this.onClose,
  });

  final VisualizationLabsController controller;
  final StudioBoardTheme theme;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext context, Widget? _) {
        return Column(
          key: const ValueKey<String>('visualization_labs_panel'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Visualization & Blindfold Labs',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: theme.panelText,
                    ),
                  ),
                ),
                TextButton.icon(
                  key: const ValueKey<String>('labs_close_button'),
                  onPressed: onClose,
                  icon: const Icon(Icons.arrow_back, size: 16),
                  label: const Text('Back'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: VisualizationLabMode.values.map((VisualizationLabMode m) {
                return ChoiceChip(
                  key: ValueKey<String>('labs_mode_${m.name}'),
                  label: Text(m.label, style: const TextStyle(fontSize: 11)),
                  selected: controller.mode == m,
                  onSelected: (_) => controller.setMode(m),
                );
              }).toList(growable: false),
            ),
            const SizedBox(height: 10),
            if (controller.isLoading)
              const LinearProgressIndicator(
                key: ValueKey<String>('labs_loading_bar'),
              )
            else if (controller.errorMessage != null)
              Text(
                controller.errorMessage!,
                style: TextStyle(fontSize: 12, color: scheme.error),
              )
            else if (controller.bundle == null)
              const Text('Loading lab drills...')
            else
              switch (controller.mode) {
                VisualizationLabMode.coordinates => _buildCoordinatesView(scheme),
                VisualizationLabMode.knightPath => _buildKnightPathView(scheme),
                VisualizationLabMode.memoryRecall => _buildMemoryRecallView(scheme),
                VisualizationLabMode.blindfold => _buildBlindfoldView(scheme),
              },
          ],
        );
      },
    );
  }

  Widget _buildCoordinatesView(ColorScheme scheme) {
    final CoordinateDrillPromptDto? prompt = controller.currentCoordPrompt;
    if (prompt == null) return const SizedBox.shrink();
    return Column(
      key: const ValueKey<String>('labs_coordinates_view'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          'Find square on board OR identify color:',
          style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: scheme.primaryContainer,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: <Widget>[
              Text(
                prompt.square.toUpperCase(),
                key: const ValueKey<String>('labs_coord_target_label'),
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: scheme.onPrimaryContainer,
                ),
              ),
              const Spacer(),
              Text(
                'Score: ${controller.coordCorrect}/${controller.coordAttempts}',
                key: const ValueKey<String>('labs_coord_score_label'),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: scheme.onPrimaryContainer,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            Expanded(
              child: OutlinedButton(
                key: const ValueKey<String>('labs_coord_guess_light'),
                onPressed: () => controller.submitCoordinateColorGuess(true),
                child: const Text('Light Square'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                key: const ValueKey<String>('labs_coord_guess_dark'),
                onPressed: () => controller.submitCoordinateColorGuess(false),
                child: const Text('Dark Square'),
              ),
            ),
          ],
        ),
        if (controller.coordFeedback != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            controller.coordFeedback!,
            key: const ValueKey<String>('labs_coord_feedback'),
            style: TextStyle(fontSize: 12, color: theme.panelText),
          ),
        ],
      ],
    );
  }

  Widget _buildKnightPathView(ColorScheme scheme) {
    final KnightPathChallengeDto? k = controller.currentKnightChallenge;
    final list = controller.bundle?.knightChallenges ?? const <KnightPathChallengeDto>[];
    if (k == null) return const SizedBox.shrink();
    return Column(
      key: const ValueKey<String>('labs_knight_view'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: <Widget>[
            for (int i = 0; i < list.length; i++)
              ChoiceChip(
                key: ValueKey<String>('labs_knight_puzzle_$i'),
                label: Text('#${i + 1} (${list[i].difficulty})',
                    style: const TextStyle(fontSize: 10.5)),
                selected: list[i].id == k.id,
                onSelected: (_) => controller.selectKnightChallenge(i),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          k.title,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: theme.panelText,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Tap squares on the board to guide Knight from ${controller.knightCurrentSquare} -> ${k.targetSquare} (Optimal: ${k.optimalHops} hops, Taken: ${controller.knightHops}). Avoid blocked Pawns!',
          style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          key: const ValueKey<String>('labs_knight_reset_button'),
          onPressed: controller.resetKnightChallenge,
          icon: const Icon(Icons.refresh_rounded, size: 16),
          label: const Text('Reset Knight Path'),
        ),
        if (controller.knightFeedback != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            controller.knightFeedback!,
            key: const ValueKey<String>('labs_knight_feedback'),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: controller.knightArrived ? Colors.green.shade700 : theme.panelText,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildMemoryRecallView(ColorScheme scheme) {
    final MemoryPuzzleSpecDto? puzzle = controller.currentMemoryPuzzle;
    final list = controller.bundle?.memoryPuzzles ?? const <MemoryPuzzleSpecDto>[];
    if (puzzle == null) return const SizedBox.shrink();
    final MemoryGradeReportDto? grade = controller.memoryGrade;

    return Column(
      key: const ValueKey<String>('labs_memory_view'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: <Widget>[
            for (int i = 0; i < list.length; i++)
              ChoiceChip(
                key: ValueKey<String>('labs_memory_puzzle_$i'),
                label: Text('#${i + 1} (${list[i].difficulty})',
                    style: const TextStyle(fontSize: 10.5)),
                selected: list[i].id == puzzle.id,
                onSelected: (_) => controller.selectMemoryPuzzle(i),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          puzzle.title,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: theme.panelText,
          ),
        ),
        const SizedBox(height: 6),
        if (controller.memoryPeeking) ...<Widget>[
          Text(
            'Memorize the piece coordinates (~${puzzle.peekSeconds}s), then hide the position and reconstruct it on the empty board.',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            key: const ValueKey<String>('labs_memory_hide_button'),
            onPressed: controller.beginMemoryReconstruction,
            icon: const Icon(Icons.visibility_off_outlined, size: 16),
            label: const Text('Hide & Reconstruct'),
          ),
        ] else ...<Widget>[
          Text(
            'Select piece brush, tap squares on the board to place (${controller.placedMemoryPieces.length} placed), then grade:',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: <Widget>[
              ChoiceChip(
                key: const ValueKey<String>('labs_brush_white'),
                label: const Text('White', style: TextStyle(fontSize: 11)),
                selected:
                    controller.selectedPlacementColor == ChessColorDto.white,
                onSelected: (_) =>
                    controller.setPlacementBrush(color: ChessColorDto.white),
              ),
              ChoiceChip(
                key: const ValueKey<String>('labs_brush_black'),
                label: const Text('Black', style: TextStyle(fontSize: 11)),
                selected:
                    controller.selectedPlacementColor == ChessColorDto.black,
                onSelected: (_) =>
                    controller.setPlacementBrush(color: ChessColorDto.black),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: PieceKindDto.values.map((PieceKindDto kind) {
              return ChoiceChip(
                key: ValueKey<String>('labs_brush_${kind.name}'),
                label: Text(kind.name, style: const TextStyle(fontSize: 10.5)),
                selected: controller.selectedPlacementKind == kind,
                onSelected: (_) => controller.setPlacementBrush(kind: kind),
              );
            }).toList(growable: false),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              FilledButton(
                key: const ValueKey<String>('labs_memory_grade_button'),
                onPressed: controller.submitMemoryGrade,
                child: const Text('Check Recall'),
              ),
              OutlinedButton(
                key: const ValueKey<String>('labs_memory_peek_again_button'),
                onPressed: controller.showMemoryPeekAgain,
                child: const Text('Peek Again'),
              ),
            ],
          ),
        ],
        if (grade != null) ...<Widget>[
          const SizedBox(height: 8),
          Container(
            key: const ValueKey<String>('labs_memory_grade_card'),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: grade.perfect
                  ? scheme.primaryContainer
                  : scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              grade.summary,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: grade.perfect ? scheme.onPrimaryContainer : scheme.onSurface,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildBlindfoldView(ColorScheme scheme) {
    final BlindfoldLineChallengeDto? bf = controller.currentBlindfoldChallenge;
    final list =
        controller.bundle?.blindfoldChallenges ?? const <BlindfoldLineChallengeDto>[];
    if (bf == null) return const SizedBox.shrink();

    return Column(
      key: const ValueKey<String>('labs_blindfold_view'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: <Widget>[
            for (int i = 0; i < list.length; i++)
              ChoiceChip(
                key: ValueKey<String>('labs_blindfold_puzzle_$i'),
                label: Text('#${i + 1} (${list[i].difficulty})',
                    style: const TextStyle(fontSize: 10.5)),
                selected: list[i].id == bf.id,
                onSelected: (_) => controller.selectBlindfoldChallenge(i),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          bf.title,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: theme.panelText,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: scheme.secondaryContainer,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            'Sequence: ${bf.sequenceSan.join('  ')}',
            key: const ValueKey<String>('labs_blindfold_sequence'),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: scheme.onSecondaryContainer,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${bf.prompt} (Tap the destination square on the blindfold board!)',
          style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          key: const ValueKey<String>('labs_blindfold_peek_toggle'),
          onPressed: controller.toggleBlindfoldPeekStart,
          icon: Icon(
            controller.blindfoldShowStartPieces
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
            size: 16,
          ),
          label: Text(
            controller.blindfoldShowStartPieces
                ? 'Hide Starting Pieces'
                : 'Peek Starting Board',
          ),
        ),
        if (controller.blindfoldFeedback != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            controller.blindfoldFeedback!,
            key: const ValueKey<String>('labs_blindfold_feedback'),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: controller.blindfoldSolved
                  ? Colors.green.shade700
                  : theme.panelText,
            ),
          ),
        ],
      ],
    );
  }
}
