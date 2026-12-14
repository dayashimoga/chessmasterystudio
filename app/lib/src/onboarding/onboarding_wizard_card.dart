import 'package:flutter/material.dart';

import '../audio/board_sound_service.dart';
import '../board/app_theme_controller.dart';
import '../board/board_theme.dart';
import 'onboarding_models.dart';

/// Compact 3-step first-run onboarding wizard (`Subphase 9.1.1`).
///
/// Persists skill level + completion state cleanly via SQLite (`StudioDatabase`)
/// so returning users are never interrupted again while remaining re-openable
/// anytime from Workspace Hub.
class OnboardingWizardCard extends StatefulWidget {
  const OnboardingWizardCard({
    super.key,
    required this.theme,
    required this.initialSkillLevel,
    required this.appThemeMode,
    required this.boardPreset,
    required this.soundPreset,
    required this.onAppThemeModeChanged,
    required this.onBoardPresetChanged,
    required this.onSoundPresetChanged,
    required this.onComplete,
    required this.onDismiss,
  });

  final StudioBoardTheme theme;
  final OnboardingSkillLevel initialSkillLevel;
  final AppThemeMode appThemeMode;
  final BoardThemePreset boardPreset;
  final SoundThemePreset soundPreset;
  final ValueChanged<AppThemeMode> onAppThemeModeChanged;
  final ValueChanged<BoardThemePreset> onBoardPresetChanged;
  final ValueChanged<SoundThemePreset> onSoundPresetChanged;
  final void Function(OnboardingSkillLevel skillLevel, {required bool launchTrack})
      onComplete;
  final ValueChanged<OnboardingSkillLevel> onDismiss;

  @override
  State<OnboardingWizardCard> createState() => _OnboardingWizardCardState();
}

class _OnboardingWizardCardState extends State<OnboardingWizardCard> {
  int _stepIndex = 0;
  late OnboardingSkillLevel _skillLevel;

  @override
  void initState() {
    super.initState();
    _skillLevel = widget.initialSkillLevel;
  }

  String _recommendedLaunchLabel() {
    return switch (_skillLevel) {
      OnboardingSkillLevel.beginner => 'Launch Guided Learning Track',
      OnboardingSkillLevel.intermediate => 'Launch Opening Repertoire & Drills',
      OnboardingSkillLevel.advanced => 'Launch Opponent Prep & FSRS Studio',
    };
  }

  @override
  Widget build(BuildContext context) {
    final StudioBoardTheme t = widget.theme;
    final Color muted = t.panelText.withValues(alpha: 0.72);
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Container(
      key: const ValueKey<String>('onboarding_wizard_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: t.panelSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Welcome to Chess Mastery Studio',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: t.panelText,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Quick Setup — Step ${_stepIndex + 1} of 3',
                      key: const ValueKey<String>('onboarding_step_label'),
                      style: TextStyle(fontSize: 11.5, color: muted),
                    ),
                  ],
                ),
              ),
              TextButton(
                key: const ValueKey<String>('onboarding_dismiss_button'),
                onPressed: () => widget.onDismiss(_skillLevel),
                child: const Text('Skip'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_stepIndex == 0) _buildStep1(t, muted),
          if (_stepIndex == 1) _buildStep2(t, muted),
          if (_stepIndex == 2) _buildStep3(t, muted, scheme),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            children: <Widget>[
              if (_stepIndex > 0)
                OutlinedButton(
                  key: const ValueKey<String>('onboarding_back_button'),
                  onPressed: () => setState(() => _stepIndex -= 1),
                  child: const Text('Back'),
                ),
              if (_stepIndex < 2)
                FilledButton(
                  key: const ValueKey<String>('onboarding_next_button'),
                  onPressed: () => setState(() => _stepIndex += 1),
                  child: const Text('Next'),
                )
              else ...<Widget>[
                OutlinedButton(
                  key: const ValueKey<String>('onboarding_save_stay_button'),
                  onPressed: () =>
                      widget.onComplete(_skillLevel, launchTrack: false),
                  child: const Text('Finish'),
                ),
                FilledButton.icon(
                  key: const ValueKey<String>('onboarding_finish_button'),
                  onPressed: () =>
                      widget.onComplete(_skillLevel, launchTrack: true),
                  icon: const Icon(Icons.rocket_launch_outlined, size: 16),
                  label: Text(_recommendedLaunchLabel()),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStep1(StudioBoardTheme t, Color muted) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          '1. Pick your current study focus:',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: t.panelText,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: OnboardingSkillLevel.values
              .map(
                (OnboardingSkillLevel level) => ChoiceChip(
                  key: ValueKey<String>('onboarding_skill_${level.wireName}'),
                  label: Text(level.label),
                  selected: _skillLevel == level,
                  onSelected: (_) => setState(() => _skillLevel = level),
                ),
              )
              .toList(growable: false),
        ),
        const SizedBox(height: 8),
        Text(
          _skillLevel.description,
          style: TextStyle(fontSize: 12, color: muted),
        ),
      ],
    );
  }

  Widget _buildStep2(StudioBoardTheme t, Color muted) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          '2. Appearance, Board Theme & Sound:',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: t.panelText,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: AppThemeMode.values
              .map(
                (AppThemeMode mode) => ChoiceChip(
                  key: ValueKey<String>('onboarding_mode_${mode.storageKey}'),
                  label: Text(mode.label),
                  selected: widget.appThemeMode == mode,
                  onSelected: (_) => widget.onAppThemeModeChanged(mode),
                ),
              )
              .toList(growable: false),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: <BoardThemePreset>[
            BoardThemePreset.classic,
            BoardThemePreset.dark,
            BoardThemePreset.colorblindSafe,
          ]
              .map(
                (BoardThemePreset preset) => ChoiceChip(
                  key: ValueKey<String>('onboarding_board_${preset.name}'),
                  label: Text(preset.label),
                  selected: widget.boardPreset == preset,
                  onSelected: (_) => widget.onBoardPresetChanged(preset),
                ),
              )
              .toList(growable: false),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: <Widget>[
            ChoiceChip(
              key: const ValueKey<String>('onboarding_sound_wood'),
              label: const Text('Wood Audio'),
              selected: widget.soundPreset != SoundThemePreset.muted,
              onSelected: (_) =>
                  widget.onSoundPresetChanged(SoundThemePreset.woodThud),
            ),
            ChoiceChip(
              key: const ValueKey<String>('onboarding_sound_muted'),
              label: const Text('Muted'),
              selected: widget.soundPreset == SoundThemePreset.muted,
              onSelected: (_) =>
                  widget.onSoundPresetChanged(SoundThemePreset.muted),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Stockfish engine connection is optional — FIDE board, 27-tier curriculum, GM Classics, Repertoire, Prep & Video Studio run 100% offline.',
          style: TextStyle(fontSize: 11.5, color: muted),
        ),
      ],
    );
  }

  Widget _buildStep3(StudioBoardTheme t, Color muted, ColorScheme scheme) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Ready for ${_skillLevel.label} Training',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: t.panelText,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Your preferences save locally in SQLite and you can reopen this setup wizard anytime from Workspace Hub.',
            style: TextStyle(fontSize: 11.5, color: muted),
          ),
        ],
      ),
    );
  }
}
