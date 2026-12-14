import 'package:flutter/material.dart';

import 'app_theme_controller.dart';
import 'board_theme.dart';

/// Stage 11.2 Accessibility Audit (WCAG Contrast / Keyboard / Screen-Reader)
/// & Custom Theme Customization Studio Panel (`UI_UX_GUIDELINES.md` §5–6).
class ThemeStudioPanel extends StatefulWidget {
  const ThemeStudioPanel({
    super.key,
    required this.activeTheme,
    required this.onApplyCustomTheme,
    required this.onResetPreset,
    this.appThemeMode,
    this.onAppThemeModeChanged,
    this.onClose,
  });

  final StudioBoardTheme activeTheme;
  final ValueChanged<StudioBoardTheme> onApplyCustomTheme;
  final VoidCallback onResetPreset;
  final AppThemeMode? appThemeMode;
  final ValueChanged<AppThemeMode>? onAppThemeModeChanged;
  final VoidCallback? onClose;

  @override
  State<ThemeStudioPanel> createState() => _ThemeStudioPanelState();
}

class _ThemeStudioPanelState extends State<ThemeStudioPanel> {
  late StudioBoardTheme _draft;

  static const List<(String, Color)> _lightSquareSwatches = <(String, Color)>[
    ('Cream', Color(0xFFEEEED2)),
    ('Parchment', Color(0xFFF5EFE0)),
    ('Snow', Color(0xFFFFFFFF)),
    ('Slate Ice', Color(0xFFE6ECF2)),
  ];

  static const List<(String, Color)> _darkSquareSwatches = <(String, Color)>[
    ('Tournament Green', Color(0xFF537538)),
    ('Walnut', Color(0xFF8C582F)),
    ('Deep Navy', Color(0xFF1B365D)),
    ('Okabe Steel', Color(0xFF4B79A1)),
    ('Charcoal', Color(0xFF333840)),
  ];

  static const List<(String, Color, Color, Color)> _surfaceSchemes =
      <(String, Color, Color, Color)>[
    ('Daylight White', Color(0xFFF5F5F2), Color(0xFFFFFFFF), Color(0xFF1C2119)),
    ('Warm Paper', Color(0xFFF4EDE4), Color(0xFFFAF6F0), Color(0xFF28190E)),
    ('Studio Slate', Color(0xFF13161B), Color(0xFF1E232B), Color(0xFFF1F5F9)),
    ('High-Contrast Ink', Color(0xFF0A0A0A), Color(0xFF141414), Color(0xFFFFFFFF)),
  ];

  @override
  void initState() {
    super.initState();
    _draft = widget.activeTheme;
  }

  @override
  void didUpdateWidget(covariant ThemeStudioPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.activeTheme, _draft) &&
        oldWidget.activeTheme != widget.activeTheme) {
      _draft = widget.activeTheme;
    }
  }

  void _updateDraft(StudioBoardTheme next, {bool autoApply = true}) {
    final StudioBoardTheme safe = next.withWcagSafeForegrounds();
    setState(() {
      _draft = safe;
    });
    if (autoApply) {
      widget.onApplyCustomTheme(safe);
    }
  }

  @override
  Widget build(BuildContext context) {
    final StudioBoardTheme theme = widget.activeTheme;
    final Color mutedText = theme.panelText.withValues(alpha: 0.72);
    final StudioThemeContrastAudit audit = _draft.auditContrast();

    return Column(
      key: const ValueKey<String>('theme_studio_panel'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                'Accessibility & Theme Studio',
                style: TextStyle(
                  color: theme.panelText,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (widget.onClose != null)
              IconButton(
                key: const ValueKey<String>('theme_studio_close_button'),
                onPressed: widget.onClose,
                icon: Icon(Icons.close, color: mutedText),
                tooltip: 'Close Accessibility & Theme Studio',
              ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          key: const ValueKey<String>('wcag_audit_card'),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: theme.panelSurface.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: (audit.passesWcagAa ? Colors.green : Colors.orange)
                  .withValues(alpha: 0.55),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                audit.passesWcagAa
                    ? 'WCAG 2.1 AA+ Contrast Audit: PASS'
                    : 'WCAG 2.1 AA+ Contrast Audit: NEEDS ADJUSTMENT',
                style: TextStyle(
                  color: audit.passesWcagAa ? Colors.green : Colors.orange,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Panel Text: ${audit.panelTextRatio.toStringAsFixed(1)}:1  •  '
                'Frame Text: ${audit.frameTextRatio.toStringAsFixed(1)}:1\n'
                'Light Coord: ${audit.coordOnLightRatio.toStringAsFixed(1)}:1  •  '
                'Dark Coord: ${audit.coordOnDarkRatio.toStringAsFixed(1)}:1\n'
                'Piece/Square Min: ${audit.minOppositePieceContrastRatio.toStringAsFixed(1)}:1  •  '
                'Preview Badge: ${audit.previewBadgeRatio.toStringAsFixed(1)}:1',
                style: TextStyle(color: theme.panelText, fontSize: 11.5),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (widget.appThemeMode != null &&
            widget.onAppThemeModeChanged != null) ...<Widget>[
          Text(
            'App Appearance Mode',
            style: TextStyle(
              color: theme.panelText,
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: AppThemeMode.values.map((AppThemeMode mode) {
              return ChoiceChip(
                key: ValueKey<String>('studio_app_theme_mode_${mode.name}'),
                label: Text(mode.label),
                selected: widget.appThemeMode == mode,
                onSelected: (_) => widget.onAppThemeModeChanged!(mode),
              );
            }).toList(growable: false),
          ),
          const SizedBox(height: 10),
        ],
        Text(
          'Light Square Palette',
          style: TextStyle(
            color: theme.panelText,
            fontWeight: FontWeight.w700,
            fontSize: 12.5,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: <Widget>[
            for (final (String name, Color c) in _lightSquareSwatches)
              ChoiceChip(
                key: ValueKey<String>('custom_light_square_$name'),
                label: Text(name),
                avatar: CircleAvatar(backgroundColor: c),
                selected: _draft.lightSquare == c,
                onSelected: (_) =>
                    _updateDraft(_draft.copyWith(lightSquare: c)),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'Dark Square Palette',
          style: TextStyle(
            color: theme.panelText,
            fontWeight: FontWeight.w700,
            fontSize: 12.5,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: <Widget>[
            for (final (String name, Color c) in _darkSquareSwatches)
              ChoiceChip(
                key: ValueKey<String>('custom_dark_square_$name'),
                label: Text(name),
                avatar: CircleAvatar(backgroundColor: c),
                selected: _draft.darkSquare == c,
                onSelected: (_) =>
                    _updateDraft(_draft.copyWith(darkSquare: c)),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'Workspace Surface & Contrast Mode',
          style: TextStyle(
            color: theme.panelText,
            fontWeight: FontWeight.w700,
            fontSize: 12.5,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: <Widget>[
            for (final (String name, Color bg, Color surf, Color txt)
                in _surfaceSchemes)
              ChoiceChip(
                key: ValueKey<String>('custom_surface_$name'),
                label: Text(name),
                selected: _draft.panelSurface == surf,
                onSelected: (_) => _updateDraft(
                  _draft.copyWith(
                    workspaceBackground: bg,
                    panelSurface: surf,
                    panelText: txt,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        SwitchListTile.adaptive(
          key: const ValueKey<String>('custom_colorblind_switch'),
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text(
            'Okabe-Ito Colorblind-Safe Overlays',
            style: TextStyle(color: theme.panelText, fontSize: 12.5),
          ),
          value: _draft.isColorblindSafe,
          onChanged: (bool v) => _updateDraft(
            _draft.copyWith(
              isColorblindSafe: v,
              lastMoveTint: v
                  ? const Color(0x88E69F00)
                  : BoardThemeRegistry.byPreset(_draft.preset).lastMoveTint,
              selectedSquareTint: v
                  ? const Color(0x8856B4E9)
                  : BoardThemeRegistry.byPreset(_draft.preset)
                      .selectedSquareTint,
              legalIndicator: v
                  ? const Color(0x88009E73)
                  : BoardThemeRegistry.byPreset(_draft.preset).legalIndicator,
              checkRing: v
                  ? const Color(0xFFD55E00)
                  : BoardThemeRegistry.byPreset(_draft.preset).checkRing,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Board Texture & Piece Stroke (${_draft.pieceStrokeWidth.toStringAsFixed(1)}px)',
          style: TextStyle(
            color: theme.panelText,
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
        ),
        Slider(
          key: const ValueKey<String>('custom_stroke_slider'),
          min: 1.2,
          max: 2.6,
          divisions: 7,
          value: _draft.pieceStrokeWidth.clamp(1.2, 2.6),
          onChanged: (double v) =>
              _updateDraft(_draft.copyWith(pieceStrokeWidth: v)),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            OutlinedButton.icon(
              key: const ValueKey<String>('theme_studio_reset_button'),
              onPressed: widget.onResetPreset,
              icon: const Icon(Icons.restart_alt, size: 18),
              label: const Text('Reset to Preset'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          key: const ValueKey<String>('keyboard_a11y_cheatsheet'),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: theme.panelSurface.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: mutedText.withValues(alpha: 0.3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Keyboard & Screen-Reader Accessibility',
                style: TextStyle(
                  color: theme.panelText,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '• Arrow keys: move square cursor & announce occupant/check\n'
                '• Enter / Space: select origin or commit legal target\n'
                '• Escape: clear selection or cancel promotion picker\n'
                '• V key: toggle Visual Clarity Mode (distraction-free)\n'
                '• Every square exposes algebraic + legal + check Semantics',
                style: TextStyle(color: theme.panelText, fontSize: 11.5),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
