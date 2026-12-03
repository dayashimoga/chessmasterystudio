import 'package:flutter/material.dart';

/// Curated built-in board & workspace themes (`UI_UX_GUIDELINES.md` §5.1).
enum BoardThemePreset {
  classic('Classic'),
  wooden('Wooden'),
  marble('Marble'),
  minimal('Minimal'),
  dark('Dark'),
  light('Light'),
  highContrast('High Contrast'),
  colorblindSafe('Colorblind Safe');

  const BoardThemePreset(this.label);
  final String label;
}

/// Optional subtle procedural surface finish for board squares.
enum BoardSurfaceTexture {
  flat,
  woodGrain,
  marbleVein,
}

/// Coordinate label placement around or on the chessboard.
enum CoordinateDisplayMode {
  insideCorners,
  outsideFrame,
  hidden,
}

/// Vector piece rendering style.
enum VectorPieceStyle {
  classicStaunton('Classic Staunton'),
  minimalGeometric('Minimal Geometric');

  const VectorPieceStyle(this.label);
  final String label;
}

/// Complete visual & accessibility theme for the chessboard and surrounding studio.
@immutable
class StudioBoardTheme {
  const StudioBoardTheme({
    required this.preset,
    required this.lightSquare,
    required this.darkSquare,
    required this.boardFrame,
    required this.frameText,
    required this.coordOnLight,
    required this.coordOnDark,
    required this.lastMoveTint,
    required this.selectedSquareTint,
    required this.legalIndicator,
    required this.checkRing,
    required this.previewBorder,
    required this.whitePieceFill,
    required this.whitePieceStroke,
    required this.whitePieceDetail,
    required this.blackPieceFill,
    required this.blackPieceStroke,
    required this.blackPieceDetail,
    required this.workspaceBackground,
    required this.panelSurface,
    required this.panelText,
    required this.brightness,
    this.texture = BoardSurfaceTexture.flat,
    this.pieceStrokeWidth = 1.6,
    this.isColorblindSafe = false,
    this.isHighContrast = false,
  });

  final BoardThemePreset preset;
  final Color lightSquare;
  final Color darkSquare;
  final Color boardFrame;
  final Color frameText;
  final Color coordOnLight;
  final Color coordOnDark;
  final Color lastMoveTint;
  final Color selectedSquareTint;
  final Color legalIndicator;
  final Color checkRing;
  final Color previewBorder;
  final Color whitePieceFill;
  final Color whitePieceStroke;
  final Color whitePieceDetail;
  final Color blackPieceFill;
  final Color blackPieceStroke;
  final Color blackPieceDetail;
  final Color workspaceBackground;
  final Color panelSurface;
  final Color panelText;
  final Brightness brightness;
  final BoardSurfaceTexture texture;
  final double pieceStrokeWidth;
  final bool isColorblindSafe;
  final bool isHighContrast;

  /// WCAG 2.1 contrast ratio between two opaque colors (returns >= 1.0).
  static double contrastRatio(Color a, Color b) {
    final l1 = a.computeLuminance();
    final l2 = b.computeLuminance();
    final bright = l1 > l2 ? l1 : l2;
    final dark = l1 > l2 ? l2 : l1;
    return (bright + 0.05) / (dark + 0.05);
  }

  /// Highest-contrast foreground text color (`#000000` vs `#FFFFFF`) on [previewBorder].
  Color get previewBadgeText =>
      contrastRatio(Colors.black, previewBorder) >=
              contrastRatio(Colors.white, previewBorder)
          ? Colors.black
          : Colors.white;

  /// Picks pure dark or light foreground guaranteeing maximum WCAG contrast on [background].
  static Color bestForegroundFor(Color background) {
    const Color inkDark = Color(0xFF101419);
    const Color inkLight = Color(0xFFFFFFFF);
    return contrastRatio(inkDark, background) >=
            contrastRatio(inkLight, background)
        ? inkDark
        : inkLight;
  }

  /// Creates a customized copy of this theme.
  StudioBoardTheme copyWith({
    BoardThemePreset? preset,
    Color? lightSquare,
    Color? darkSquare,
    Color? boardFrame,
    Color? frameText,
    Color? coordOnLight,
    Color? coordOnDark,
    Color? lastMoveTint,
    Color? selectedSquareTint,
    Color? legalIndicator,
    Color? checkRing,
    Color? previewBorder,
    Color? whitePieceFill,
    Color? whitePieceStroke,
    Color? whitePieceDetail,
    Color? blackPieceFill,
    Color? blackPieceStroke,
    Color? blackPieceDetail,
    Color? workspaceBackground,
    Color? panelSurface,
    Color? panelText,
    Brightness? brightness,
    BoardSurfaceTexture? texture,
    double? pieceStrokeWidth,
    bool? isColorblindSafe,
    bool? isHighContrast,
  }) {
    return StudioBoardTheme(
      preset: preset ?? this.preset,
      lightSquare: lightSquare ?? this.lightSquare,
      darkSquare: darkSquare ?? this.darkSquare,
      boardFrame: boardFrame ?? this.boardFrame,
      frameText: frameText ?? this.frameText,
      coordOnLight: coordOnLight ?? this.coordOnLight,
      coordOnDark: coordOnDark ?? this.coordOnDark,
      lastMoveTint: lastMoveTint ?? this.lastMoveTint,
      selectedSquareTint: selectedSquareTint ?? this.selectedSquareTint,
      legalIndicator: legalIndicator ?? this.legalIndicator,
      checkRing: checkRing ?? this.checkRing,
      previewBorder: previewBorder ?? this.previewBorder,
      whitePieceFill: whitePieceFill ?? this.whitePieceFill,
      whitePieceStroke: whitePieceStroke ?? this.whitePieceStroke,
      whitePieceDetail: whitePieceDetail ?? this.whitePieceDetail,
      blackPieceFill: blackPieceFill ?? this.blackPieceFill,
      blackPieceStroke: blackPieceStroke ?? this.blackPieceStroke,
      blackPieceDetail: blackPieceDetail ?? this.blackPieceDetail,
      workspaceBackground: workspaceBackground ?? this.workspaceBackground,
      panelSurface: panelSurface ?? this.panelSurface,
      panelText: panelText ?? this.panelText,
      brightness: brightness ?? this.brightness,
      texture: texture ?? this.texture,
      pieceStrokeWidth: pieceStrokeWidth ?? this.pieceStrokeWidth,
      isColorblindSafe: isColorblindSafe ?? this.isColorblindSafe,
      isHighContrast: isHighContrast ?? this.isHighContrast,
    );
  }

  /// Auto-adjusts text and coordinate foregrounds to satisfy WCAG AA (`>= 4.5:1`)
  /// after custom square/frame/panel colors are chosen.
  StudioBoardTheme withWcagSafeForegrounds() {
    final Color fixedPanelText = contrastRatio(panelText, panelSurface) >= 4.5
        ? panelText
        : bestForegroundFor(panelSurface);
    final Color fixedFrameText = contrastRatio(frameText, boardFrame) >= 4.5
        ? frameText
        : bestForegroundFor(boardFrame);
    final Color fixedCoordLight =
        contrastRatio(coordOnLight, lightSquare) >= 4.5
            ? coordOnLight
            : bestForegroundFor(lightSquare);
    final Color fixedCoordDark = contrastRatio(coordOnDark, darkSquare) >= 4.5
        ? coordOnDark
        : bestForegroundFor(darkSquare);
    final Brightness inferredBrightness =
        panelSurface.computeLuminance() < 0.35
            ? Brightness.dark
            : Brightness.light;
    return copyWith(
      panelText: fixedPanelText,
      frameText: fixedFrameText,
      coordOnLight: fixedCoordLight,
      coordOnDark: fixedCoordDark,
      brightness: inferredBrightness,
    );
  }

  /// Evaluates WCAG 2.1 AA+ contrast ratios across UI text, frame, coordinates,
  /// preview badge, and square luminance separation.
  StudioThemeContrastAudit auditContrast() {
    final double panelTextRatio = contrastRatio(panelText, panelSurface);
    final double frameTextRatio = contrastRatio(frameText, boardFrame);
    final double coordLightRatio = contrastRatio(coordOnLight, lightSquare);
    final double coordDarkRatio = contrastRatio(coordOnDark, darkSquare);
    final double previewBadgeRatio = contrastRatio(
      previewBadgeText,
      previewBorder,
    );
    final double whitePieceOnDarkRatio =
        contrastRatio(whitePieceFill, darkSquare);
    final double blackPieceOnLightRatio =
        contrastRatio(blackPieceFill, lightSquare);
    final double minPieceContrast =
        whitePieceOnDarkRatio < blackPieceOnLightRatio
            ? whitePieceOnDarkRatio
            : blackPieceOnLightRatio;

    return StudioThemeContrastAudit(
      panelTextRatio: panelTextRatio,
      frameTextRatio: frameTextRatio,
      coordOnLightRatio: coordLightRatio,
      coordOnDarkRatio: coordDarkRatio,
      previewBadgeRatio: previewBadgeRatio,
      minOppositePieceContrastRatio: minPieceContrast,
    );
  }
}

/// Objective WCAG 2.1 contrast audit report for a [`StudioBoardTheme`].
@immutable
class StudioThemeContrastAudit {
  const StudioThemeContrastAudit({
    required this.panelTextRatio,
    required this.frameTextRatio,
    required this.coordOnLightRatio,
    required this.coordOnDarkRatio,
    required this.previewBadgeRatio,
    required this.minOppositePieceContrastRatio,
  });

  final double panelTextRatio;
  final double frameTextRatio;
  final double coordOnLightRatio;
  final double coordOnDarkRatio;
  final double previewBadgeRatio;
  final double minOppositePieceContrastRatio;

  /// True when all primary text ratios meet WCAG AA (`>= 4.5:1`) and piece/coord
  /// separation exceeds `3.0:1`.
  bool get passesWcagAa =>
      panelTextRatio >= 4.5 &&
      frameTextRatio >= 4.5 &&
      previewBadgeRatio >= 4.5 &&
      coordOnLightRatio >= 3.0 &&
      coordOnDarkRatio >= 3.0 &&
      minOppositePieceContrastRatio >= 3.0;
}

/// Registry of all 8 built-in [`StudioBoardTheme`] presets.
abstract final class BoardThemeRegistry {
  static const Map<BoardThemePreset, StudioBoardTheme> _themes = {
    BoardThemePreset.classic: StudioBoardTheme(
      preset: BoardThemePreset.classic,
      lightSquare: Color(0xFFEEEED2),
      darkSquare: Color(0xFF537538),
      boardFrame: Color(0xFF2B3324),
      frameText: Color(0xFFF3F4EE),
      coordOnLight: Color(0xFF2F441E),
      coordOnDark: Color(0xFFFAFBF2),
      lastMoveTint: Color(0x78F6F669),
      selectedSquareTint: Color(0x883B82F6),
      legalIndicator: Color(0x551F2937),
      checkRing: Color(0xFFD92D20),
      previewBorder: Color(0xFF0284C7),
      whitePieceFill: Color(0xFFFCFBF7),
      whitePieceStroke: Color(0xFF222428),
      whitePieceDetail: Color(0xFF474C54),
      blackPieceFill: Color(0xFF2B2E33),
      blackPieceStroke: Color(0xFF111316),
      blackPieceDetail: Color(0xFFD5D8DF),
      workspaceBackground: Color(0xFFF5F5F2),
      panelSurface: Color(0xFFFFFFFF),
      panelText: Color(0xFF1C2119),
      brightness: Brightness.light,
    ),
    BoardThemePreset.wooden: StudioBoardTheme(
      preset: BoardThemePreset.wooden,
      lightSquare: Color(0xFFE8C89B),
      darkSquare: Color(0xFF8C582F),
      boardFrame: Color(0xFF4F3019),
      frameText: Color(0xFFF7E9D7),
      coordOnLight: Color(0xFF4C2A11),
      coordOnDark: Color(0xFFFFF7EC),
      lastMoveTint: Color(0x70FFD54F),
      selectedSquareTint: Color(0x782563EB),
      legalIndicator: Color(0x552E1A0C),
      checkRing: Color(0xFFC62828),
      previewBorder: Color(0xFF0369A1),
      whitePieceFill: Color(0xFFFFF8EC),
      whitePieceStroke: Color(0xFF2D1B0F),
      whitePieceDetail: Color(0xFF6B4426),
      blackPieceFill: Color(0xFF362115),
      blackPieceStroke: Color(0xFF1A0F09),
      blackPieceDetail: Color(0xFFE6CCB2),
      workspaceBackground: Color(0xFFF4EDE4),
      panelSurface: Color(0xFFFAF6F0),
      panelText: Color(0xFF28190E),
      brightness: Brightness.light,
      texture: BoardSurfaceTexture.woodGrain,
    ),
    BoardThemePreset.marble: StudioBoardTheme(
      preset: BoardThemePreset.marble,
      lightSquare: Color(0xFFF1F2F4),
      darkSquare: Color(0xFF5A6977),
      boardFrame: Color(0xFF2C363F),
      frameText: Color(0xFFF2F5F7),
      coordOnLight: Color(0xFF2D3B47),
      coordOnDark: Color(0xFFFFFFFF),
      lastMoveTint: Color(0x72FBBF24),
      selectedSquareTint: Color(0x780284C7),
      legalIndicator: Color(0x551E293B),
      checkRing: Color(0xFFDC2626),
      previewBorder: Color(0xFF0EA5E9),
      whitePieceFill: Color(0xFFFFFFFF),
      whitePieceStroke: Color(0xFF1E293B),
      whitePieceDetail: Color(0xFF475569),
      blackPieceFill: Color(0xFF28323B),
      blackPieceStroke: Color(0xFF0F172A),
      blackPieceDetail: Color(0xFFCBD5E1),
      workspaceBackground: Color(0xFFECEFF3),
      panelSurface: Color(0xFFFFFFFF),
      panelText: Color(0xFF172028),
      brightness: Brightness.light,
      texture: BoardSurfaceTexture.marbleVein,
    ),
    BoardThemePreset.minimal: StudioBoardTheme(
      preset: BoardThemePreset.minimal,
      lightSquare: Color(0xFFF6F7F9),
      darkSquare: Color(0xFF5C6779),
      boardFrame: Color(0xFF2E3540),
      frameText: Color(0xFFF6F7F9),
      coordOnLight: Color(0xFF2C333D),
      coordOnDark: Color(0xFFFFFFFF),
      lastMoveTint: Color(0x66FACC15),
      selectedSquareTint: Color(0x702563EB),
      legalIndicator: Color(0x55334155),
      checkRing: Color(0xFFE11D48),
      previewBorder: Color(0xFF2563EB),
      whitePieceFill: Color(0xFFFFFFFF),
      whitePieceStroke: Color(0xFF1E242B),
      whitePieceDetail: Color(0xFF64748B),
      blackPieceFill: Color(0xFF252B33),
      blackPieceStroke: Color(0xFF11151A),
      blackPieceDetail: Color(0xFFD1D5DB),
      workspaceBackground: Color(0xFFF1F3F6),
      panelSurface: Color(0xFFFFFFFF),
      panelText: Color(0xFF181C22),
      brightness: Brightness.light,
    ),
    BoardThemePreset.dark: StudioBoardTheme(
      preset: BoardThemePreset.dark,
      lightSquare: Color(0xFF7B8491),
      darkSquare: Color(0xFF333840),
      boardFrame: Color(0xFF1C2026),
      frameText: Color(0xFFE5E9F0),
      coordOnLight: Color(0xFF101216),
      coordOnDark: Color(0xFFE5E9F0),
      lastMoveTint: Color(0x66EAB308),
      selectedSquareTint: Color(0x7838BDF8),
      legalIndicator: Color(0x66E2E8F0),
      checkRing: Color(0xFFEF4444),
      previewBorder: Color(0xFF38BDF8),
      whitePieceFill: Color(0xFFF3F4F6),
      whitePieceStroke: Color(0xFF111317),
      whitePieceDetail: Color(0xFF4B5563),
      blackPieceFill: Color(0xFF1E2229),
      blackPieceStroke: Color(0xFFAAB3C0),
      blackPieceDetail: Color(0xFFD1D7E0),
      workspaceBackground: Color(0xFF13161B),
      panelSurface: Color(0xFF1E232B),
      panelText: Color(0xFFF1F5F9),
      brightness: Brightness.dark,
    ),
    BoardThemePreset.light: StudioBoardTheme(
      preset: BoardThemePreset.light,
      lightSquare: Color(0xFFFAF9F5),
      darkSquare: Color(0xFF5F6F82),
      boardFrame: Color(0xFF374151),
      frameText: Color(0xFFFAF9F5),
      coordOnLight: Color(0xFF374151),
      coordOnDark: Color(0xFFFFFFFF),
      lastMoveTint: Color(0x68FDE047),
      selectedSquareTint: Color(0x703B82F6),
      legalIndicator: Color(0x55374151),
      checkRing: Color(0xFFDC2626),
      previewBorder: Color(0xFF2563EB),
      whitePieceFill: Color(0xFFFFFFFF),
      whitePieceStroke: Color(0xFF1F2937),
      whitePieceDetail: Color(0xFF4B5563),
      blackPieceFill: Color(0xFF27303C),
      blackPieceStroke: Color(0xFF111827),
      blackPieceDetail: Color(0xFFE5E7EB),
      workspaceBackground: Color(0xFFFCFCFA),
      panelSurface: Color(0xFFFFFFFF),
      panelText: Color(0xFF111827),
      brightness: Brightness.light,
    ),
    BoardThemePreset.highContrast: StudioBoardTheme(
      preset: BoardThemePreset.highContrast,
      lightSquare: Color(0xFFFFFFFF),
      darkSquare: Color(0xFF1B365D),
      boardFrame: Color(0xFF000000),
      frameText: Color(0xFFFFFFFF),
      coordOnLight: Color(0xFF000000),
      coordOnDark: Color(0xFFFFFFFF),
      lastMoveTint: Color(0x99FFD400),
      selectedSquareTint: Color(0x9900B4D8),
      legalIndicator: Color(0xCCFF8800),
      checkRing: Color(0xFFFF1E1E),
      previewBorder: Color(0xFF00E5FF),
      whitePieceFill: Color(0xFFFFFFFF),
      whitePieceStroke: Color(0xFF000000),
      whitePieceDetail: Color(0xFF000000),
      blackPieceFill: Color(0xFF0E1116),
      blackPieceStroke: Color(0xFFFFFFFF),
      blackPieceDetail: Color(0xFFFFFFFF),
      workspaceBackground: Color(0xFF0A0A0A),
      panelSurface: Color(0xFF141414),
      panelText: Color(0xFFFFFFFF),
      brightness: Brightness.dark,
      pieceStrokeWidth: 2.2,
      isHighContrast: true,
    ),
    BoardThemePreset.colorblindSafe: StudioBoardTheme(
      preset: BoardThemePreset.colorblindSafe,
      // Okabe-Ito derived sky/sand palette with strong luminance separation
      lightSquare: Color(0xFFF5EFE0),
      darkSquare: Color(0xFF4B79A1),
      boardFrame: Color(0xFF1F364A),
      frameText: Color(0xFFF5EFE0),
      coordOnLight: Color(0xFF1F364A),
      coordOnDark: Color(0xFFFFFFFF),
      lastMoveTint: Color(0x88E69F00), // Okabe-Ito amber/orange
      selectedSquareTint: Color(0x8856B4E9), // Okabe-Ito sky blue
      legalIndicator: Color(0x88009E73), // Okabe-Ito bluish-green
      checkRing: Color(0xFFD55E00), // Okabe-Ito vermilion
      previewBorder: Color(0xFFCC79A7), // Okabe-Ito reddish-purple
      whitePieceFill: Color(0xFFFFFDF7),
      whitePieceStroke: Color(0xFF14181F),
      whitePieceDetail: Color(0xFF334155),
      blackPieceFill: Color(0xFF1E2530),
      blackPieceStroke: Color(0xFF090C10),
      blackPieceDetail: Color(0xFFE2E8F0),
      workspaceBackground: Color(0xFFF4F1EA),
      panelSurface: Color(0xFFFFFFFF),
      panelText: Color(0xFF14212E),
      brightness: Brightness.light,
      pieceStrokeWidth: 1.8,
      isColorblindSafe: true,
    ),
  };

  static StudioBoardTheme byPreset(BoardThemePreset preset) {
    return _themes[preset]!;
  }

  static BoardThemePreset presetByName(String? rawName) {
    if (rawName == null || rawName.isEmpty) {
      return BoardThemePreset.classic;
    }
    for (final BoardThemePreset p in BoardThemePreset.values) {
      if (p.name == rawName) {
        return p;
      }
    }
    return BoardThemePreset.classic;
  }

  /// Adapts workspace & chrome surface colors cleanly to [targetBrightness]
  /// while preserving WCAG 2.1 AA+ contrast ratios across every square and label.
  static StudioBoardTheme adaptSurfaceBrightness(
    StudioBoardTheme theme,
    Brightness targetBrightness,
  ) {
    if (theme.brightness == targetBrightness) {
      return theme;
    }
    if (targetBrightness == Brightness.dark) {
      return theme
          .copyWith(
            workspaceBackground: const Color(0xFF13161B),
            panelSurface: const Color(0xFF1E232B),
            panelText: const Color(0xFFF1F5F9),
            boardFrame: const Color(0xFF1C2129),
            frameText: const Color(0xFFF1F5F9),
            brightness: Brightness.dark,
          )
          .withWcagSafeForegrounds();
    }
    return theme
        .copyWith(
          workspaceBackground: const Color(0xFFF5F5F2),
          panelSurface: const Color(0xFFFFFFFF),
          panelText: const Color(0xFF1C2119),
          boardFrame: const Color(0xFF2F3E28),
          frameText: const Color(0xFFF4F6F0),
          brightness: Brightness.light,
        )
        .withWcagSafeForegrounds();
  }

  /// Serializes core customized theme attributes so Theme Studio edits survive restarts.
  static Map<String, dynamic> toOverrideMap(StudioBoardTheme theme) {
    return <String, dynamic>{
      'preset': theme.preset.name,
      'light_square': theme.lightSquare.toARGB32(),
      'dark_square': theme.darkSquare.toARGB32(),
      'board_frame': theme.boardFrame.toARGB32(),
      'frame_text': theme.frameText.toARGB32(),
      'coord_on_light': theme.coordOnLight.toARGB32(),
      'coord_on_dark': theme.coordOnDark.toARGB32(),
      'last_move_tint': theme.lastMoveTint.toARGB32(),
      'selected_square_tint': theme.selectedSquareTint.toARGB32(),
      'legal_indicator': theme.legalIndicator.toARGB32(),
      'check_ring': theme.checkRing.toARGB32(),
      'preview_border': theme.previewBorder.toARGB32(),
      'workspace_background': theme.workspaceBackground.toARGB32(),
      'panel_surface': theme.panelSurface.toARGB32(),
      'panel_text': theme.panelText.toARGB32(),
      'brightness': theme.brightness == Brightness.dark ? 'dark' : 'light',
      'piece_stroke_width': theme.pieceStrokeWidth,
      'is_colorblind_safe': theme.isColorblindSafe,
    };
  }

  /// Reconstructs a customized [StudioBoardTheme] cleanly from persisted JSON.
  static StudioBoardTheme fromOverrideMap(Map<String, dynamic> json) {
    final BoardThemePreset basePreset = presetByName(json['preset'] as String?);
    final StudioBoardTheme base = byPreset(basePreset);
    Color readColor(String key, Color fallback) {
      final Object? raw = json[key];
      return raw is int ? Color(raw) : fallback;
    }

    final String? bStr = json['brightness'] as String?;
    final Brightness b =
        bStr == 'dark' ? Brightness.dark : (bStr == 'light' ? Brightness.light : base.brightness);
    return base
        .copyWith(
          lightSquare: readColor('light_square', base.lightSquare),
          darkSquare: readColor('dark_square', base.darkSquare),
          boardFrame: readColor('board_frame', base.boardFrame),
          frameText: readColor('frame_text', base.frameText),
          coordOnLight: readColor('coord_on_light', base.coordOnLight),
          coordOnDark: readColor('coord_on_dark', base.coordOnDark),
          lastMoveTint: readColor('last_move_tint', base.lastMoveTint),
          selectedSquareTint:
              readColor('selected_square_tint', base.selectedSquareTint),
          legalIndicator: readColor('legal_indicator', base.legalIndicator),
          checkRing: readColor('check_ring', base.checkRing),
          previewBorder: readColor('preview_border', base.previewBorder),
          workspaceBackground:
              readColor('workspace_background', base.workspaceBackground),
          panelSurface: readColor('panel_surface', base.panelSurface),
          panelText: readColor('panel_text', base.panelText),
          brightness: b,
          pieceStrokeWidth:
              (json['piece_stroke_width'] as num?)?.toDouble() ??
                  base.pieceStrokeWidth,
          isColorblindSafe:
              json['is_colorblind_safe'] as bool? ?? base.isColorblindSafe,
        )
        .withWcagSafeForegrounds();
  }

  static List<StudioBoardTheme> get all =>
      BoardThemePreset.values.map(byPreset).toList(growable: false);
}
