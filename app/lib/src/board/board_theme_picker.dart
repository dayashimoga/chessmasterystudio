import 'package:flutter/material.dart';

import 'board_theme.dart';

/// Searchable, categorized visual board-theme & piece-style picker (`12.2.1`).
///
/// Renders miniature 2x2 chess swatch tiles showing actual square & piece colors
/// plus category pills (`Tournament`, `Stone`, `Dark`, `Pastel`, `Accessibility`)
/// so any of the 36 WCAG 2.1 AA+ board presets can be selected in 1 click.
class BoardThemePicker extends StatefulWidget {
  const BoardThemePicker({
    super.key,
    required this.activeTheme,
    required this.selectedPreset,
    required this.selectedPieceStyle,
    required this.onPresetSelected,
    required this.onPieceStyleSelected,
    this.compact = false,
  });

  final StudioBoardTheme activeTheme;
  final BoardThemePreset selectedPreset;
  final VectorPieceStyle selectedPieceStyle;
  final ValueChanged<BoardThemePreset> onPresetSelected;
  final ValueChanged<VectorPieceStyle> onPieceStyleSelected;
  final bool compact;

  @override
  State<BoardThemePicker> createState() => _BoardThemePickerState();
}

class _BoardThemePickerState extends State<BoardThemePicker> {
  final TextEditingController _searchCtrl = TextEditingController();
  BoardThemeCategory _selectedCategory = BoardThemeCategory.all;
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final StudioBoardTheme theme = widget.activeTheme;
    final List<StudioBoardTheme> filtered = BoardThemeRegistry.search(
      query: _query,
      category: _selectedCategory,
    );

    return Column(
      key: const ValueKey<String>('board_theme_picker'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          'Board Themes (${BoardThemeRegistry.all.length} WCAG Presets)',
          style: TextStyle(
            color: theme.panelText,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          key: const ValueKey<String>('theme_picker_search_field'),
          controller: _searchCtrl,
          onChanged: (String v) => setState(() => _query = v),
          style: TextStyle(color: theme.panelText, fontSize: 12.5),
          decoration: InputDecoration(
            isDense: true,
            hintText: 'Search 36 themes (e.g. Emerald, Wood, Dark)...',
            hintStyle: TextStyle(
              color: theme.panelText.withValues(alpha: 0.55),
              fontSize: 12,
            ),
            prefixIcon: Icon(
              Icons.search,
              size: 16,
              color: theme.panelText.withValues(alpha: 0.7),
            ),
            suffixIcon: _query.isNotEmpty
                ? IconButton(
                    key: const ValueKey<String>('theme_picker_clear_search'),
                    icon: const Icon(Icons.close, size: 15),
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() => _query = '');
                    },
                  )
                : null,
            filled: true,
            fillColor: theme.workspaceBackground,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 8,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(
                color: theme.panelText.withValues(alpha: 0.22),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: BoardThemeCategory.values.map((BoardThemeCategory cat) {
            final bool selected = cat == _selectedCategory;
            final int count = cat == BoardThemeCategory.all
                ? BoardThemeRegistry.all.length
                : BoardThemeRegistry.byCategory(cat).length;
            return ChoiceChip(
              key: ValueKey<String>('theme_cat_${cat.name}'),
              label: Text(
                '${cat.label} ($count)',
                style: TextStyle(
                  fontSize: 11,
                  color: theme.panelText,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
              selected: selected,
              selectedColor: theme.previewBorder.withValues(alpha: 0.25),
              backgroundColor: theme.workspaceBackground,
              side: BorderSide(
                color: selected
                    ? theme.previewBorder
                    : theme.panelText.withValues(alpha: 0.22),
              ),
              onSelected: (_) => setState(() => _selectedCategory = cat),
            );
          }).toList(growable: false),
        ),
        const SizedBox(height: 8),
        if (filtered.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'No themes matched "$_query". Try clearing filters.',
              style: TextStyle(
                fontSize: 12,
                color: theme.panelText.withValues(alpha: 0.72),
              ),
            ),
          )
        else
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: widget.compact ? 250 : 320,
            ),
            child: SingleChildScrollView(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: filtered.map((StudioBoardTheme candidate) {
                  final bool selected =
                      candidate.preset == widget.selectedPreset;
                  return InkWell(
                    key: ValueKey<String>(
                      'theme_chip_${candidate.preset.name}',
                    ),
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => widget.onPresetSelected(candidate.preset),
                    child: Container(
                      width: 148,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? theme.previewBorder.withValues(alpha: 0.16)
                            : theme.workspaceBackground,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: selected
                              ? theme.previewBorder
                              : theme.panelText.withValues(alpha: 0.22),
                          width: selected ? 1.8 : 1.0,
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          _MiniBoardSwatch(theme: candidate),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text(
                                  candidate.preset.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: theme.panelText,
                                    fontSize: 11.5,
                                    fontWeight: selected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                  ),
                                ),
                                if (candidate.isColorblindSafe ||
                                    candidate.isHighContrast)
                                  Text(
                                    candidate.isColorblindSafe
                                        ? 'Colorblind'
                                        : 'High Contrast',
                                    style: TextStyle(
                                      color: theme.previewBorder,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(growable: false),
              ),
            ),
          ),
        const SizedBox(height: 14),
        Text(
          'Piece Style (${VectorPieceStyle.values.length} Vector Sets)',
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
            final bool selected = style == widget.selectedPieceStyle;
            return ChoiceChip(
              key: ValueKey<String>('piece_style_${style.name}'),
              label: Text(style.label),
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
              onSelected: (_) => widget.onPieceStyleSelected(style),
            );
          }).toList(growable: false),
        ),
      ],
    );
  }
}

class _MiniBoardSwatch extends StatelessWidget {
  const _MiniBoardSwatch({required this.theme});

  final StudioBoardTheme theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: theme.boardFrame, width: 1.5),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(2.5),
        child: Column(
          children: <Widget>[
            Expanded(
              child: Row(
                children: <Widget>[
                  Expanded(child: Container(color: theme.lightSquare)),
                  Expanded(child: Container(color: theme.darkSquare)),
                ],
              ),
            ),
            Expanded(
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Container(
                      color: theme.darkSquare,
                      alignment: Alignment.center,
                      child: Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: theme.whitePieceFill,
                          border: Border.all(
                            color: theme.whitePieceStroke,
                            width: 0.8,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Container(
                      color: theme.lightSquare,
                      alignment: Alignment.center,
                      child: Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: theme.blackPieceFill,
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
    );
  }
}
