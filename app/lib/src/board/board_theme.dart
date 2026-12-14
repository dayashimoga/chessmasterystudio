import 'package:flutter/material.dart';

/// Curated visual categories for browsing the 36 built-in board themes.
enum BoardThemeCategory {
  all('All Themes'),
  tournament('Tournament & Wood'),
  minimalAndStone('Stone & Minimal'),
  darkAndNeon('Dark & Neon'),
  editorialAndPastel('Pastel & Heritage'),
  accessibility('High Contrast & Colorblind');

  const BoardThemeCategory(this.label);
  final String label;
}

/// Curated built-in board & workspace themes (`UI_UX_GUIDELINES.md` §5.1, `12.2.1`).
enum BoardThemePreset {
  // Original 8 core themes (exact enum names preserved for persisted settings & sync)
  classic('Classic', BoardThemeCategory.tournament),
  wooden('Wooden', BoardThemeCategory.tournament),
  marble('Marble', BoardThemeCategory.minimalAndStone),
  minimal('Minimal', BoardThemeCategory.minimalAndStone),
  dark('Dark', BoardThemeCategory.darkAndNeon),
  light('Light', BoardThemeCategory.minimalAndStone),
  highContrast('High Contrast', BoardThemeCategory.accessibility),
  colorblindSafe('Colorblind Safe', BoardThemeCategory.accessibility),

  // Tournament & Wood additions (6)
  tournamentGreen('Tournament Green', BoardThemeCategory.tournament),
  mahogany('Mahogany', BoardThemeCategory.tournament),
  cherryWood('Cherry Wood', BoardThemeCategory.tournament),
  oakPark('Oak Park', BoardThemeCategory.tournament),
  walnutBronze('Walnut Bronze', BoardThemeCategory.tournament),
  teakChampionship('Teak Championship', BoardThemeCategory.tournament),

  // Stone & Minimal additions (4)
  carraraStone('Carrara Stone', BoardThemeCategory.minimalAndStone),
  obsidianSlate('Obsidian Slate', BoardThemeCategory.minimalAndStone),
  jadeMineral('Jade Mineral', BoardThemeCategory.minimalAndStone),
  basaltSand('Basalt & Sand', BoardThemeCategory.minimalAndStone),

  // Dark & Neon additions (7)
  midnightBlue('Midnight Blue', BoardThemeCategory.darkAndNeon),
  emeraldNight('Emerald Night', BoardThemeCategory.darkAndNeon),
  cyberTeal('Cyber Teal', BoardThemeCategory.darkAndNeon),
  amethystNight('Amethyst Night', BoardThemeCategory.darkAndNeon),
  crimsonShadow('Crimson Shadow', BoardThemeCategory.darkAndNeon),
  carbonGold('Carbon Gold', BoardThemeCategory.darkAndNeon),
  velvetIndigo('Velvet Indigo', BoardThemeCategory.darkAndNeon),

  // Pastel & Heritage additions (7)
  sageMeadow('Sage Meadow', BoardThemeCategory.editorialAndPastel),
  coralCoast('Coral Coast', BoardThemeCategory.editorialAndPastel),
  lavenderMist('Lavender Mist', BoardThemeCategory.editorialAndPastel),
  nordicFjord('Nordic Fjord', BoardThemeCategory.editorialAndPastel),
  autumnAmber('Autumn Amber', BoardThemeCategory.editorialAndPastel),
  oceanicBlue('Oceanic Blue', BoardThemeCategory.editorialAndPastel),
  editorialNewsprint('Editorial Newsprint', BoardThemeCategory.editorialAndPastel),

  // High Contrast & Colorblind additions (4)
  deuteranopiaBlue('Deuteranopia Blue/Sand', BoardThemeCategory.accessibility),
  tritanopiaRose('Tritanopia Rose/Ink', BoardThemeCategory.accessibility),
  monochromeInk('Monochrome Ink', BoardThemeCategory.accessibility),
  oledPureContrast('OLED Pure Contrast', BoardThemeCategory.accessibility);

  const BoardThemePreset(this.label, this.category);
  final String label;
  final BoardThemeCategory category;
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
  minimalGeometric('Minimal Geometric'),
  modernNeo('Modern Neo'),
  tournamentClub('Tournament Club');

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

/// Registry of all 36 built-in [`StudioBoardTheme`] presets (`12.2.1`).
abstract final class BoardThemeRegistry {
  static StudioBoardTheme _makeTheme({
    required BoardThemePreset preset,
    required Color lightSquare,
    required Color darkSquare,
    required Color boardFrame,
    required Color previewBorder,
    required Color workspaceBackground,
    required Color panelSurface,
    Color lastMoveTint = const Color(0x78F6F669),
    Color selectedSquareTint = const Color(0x883B82F6),
    Color legalIndicator = const Color(0x551F2937),
    Color checkRing = const Color(0xFFD92D20),
    Color whitePieceFill = const Color(0xFFFAFAFA),
    Color whitePieceStroke = const Color(0xFF1A1D24),
    Color whitePieceDetail = const Color(0xFF334155),
    Color blackPieceFill = const Color(0xFF23272F),
    Color blackPieceStroke = const Color(0xFF0B0D12),
    Color blackPieceDetail = const Color(0xFFE5E7EB),
    BoardSurfaceTexture texture = BoardSurfaceTexture.flat,
    double pieceStrokeWidth = 1.6,
    bool isColorblindSafe = false,
    bool isHighContrast = false,
  }) {
    final bool isDarkSurface = panelSurface.computeLuminance() < 0.35;
    return StudioBoardTheme(
      preset: preset,
      lightSquare: lightSquare,
      darkSquare: darkSquare,
      boardFrame: boardFrame,
      frameText: StudioBoardTheme.bestForegroundFor(boardFrame),
      coordOnLight: StudioBoardTheme.bestForegroundFor(lightSquare),
      coordOnDark: StudioBoardTheme.bestForegroundFor(darkSquare),
      lastMoveTint: lastMoveTint,
      selectedSquareTint: selectedSquareTint,
      legalIndicator: legalIndicator,
      checkRing: checkRing,
      previewBorder: previewBorder,
      whitePieceFill: whitePieceFill,
      whitePieceStroke: whitePieceStroke,
      whitePieceDetail: whitePieceDetail,
      blackPieceFill: blackPieceFill,
      blackPieceStroke: blackPieceStroke,
      blackPieceDetail: blackPieceDetail,
      workspaceBackground: workspaceBackground,
      panelSurface: panelSurface,
      panelText: isDarkSurface
          ? const Color(0xFFF1F5F9)
          : const Color(0xFF14181F),
      brightness: isDarkSurface ? Brightness.dark : Brightness.light,
      texture: texture,
      pieceStrokeWidth: pieceStrokeWidth,
      isColorblindSafe: isColorblindSafe,
      isHighContrast: isHighContrast,
    ).withWcagSafeForegrounds();
  }

  static final Map<BoardThemePreset, StudioBoardTheme> _themes =
      <BoardThemePreset, StudioBoardTheme>{
    // Original 8 core themes (exact colors preserved for golden & sync compatibility)
    BoardThemePreset.classic: const StudioBoardTheme(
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
    BoardThemePreset.wooden: const StudioBoardTheme(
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
    BoardThemePreset.marble: const StudioBoardTheme(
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
    BoardThemePreset.minimal: const StudioBoardTheme(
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
    BoardThemePreset.dark: const StudioBoardTheme(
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
    BoardThemePreset.light: const StudioBoardTheme(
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
    BoardThemePreset.highContrast: const StudioBoardTheme(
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
    BoardThemePreset.colorblindSafe: const StudioBoardTheme(
      preset: BoardThemePreset.colorblindSafe,
      // Okabe-Ito derived sky/sand palette with strong luminance separation
      lightSquare: Color(0xFFF5EFE0),
      darkSquare: Color(0xFF4B79A1),
      boardFrame: Color(0xFF1F364A),
      frameText: Color(0xFFF5EFE0),
      coordOnLight: Color(0xFF1F364A),
      coordOnDark: Color(0xFFFFFFFF),
      lastMoveTint: Color(0x88E69F00),
      selectedSquareTint: Color(0x8856B4E9),
      legalIndicator: Color(0x88009E73),
      checkRing: Color(0xFFD55E00),
      previewBorder: Color(0xFFCC79A7),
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

    // ---- 28 Additional Curated & WCAG-Audited Presets (`12.2.1`) ----
    // Tournament & Wood (6)
    BoardThemePreset.tournamentGreen: _makeTheme(
      preset: BoardThemePreset.tournamentGreen,
      lightSquare: const Color(0xFFECECD0),
      darkSquare: const Color(0xFF476F3C),
      boardFrame: const Color(0xFF1F341A),
      previewBorder: const Color(0xFF15803D),
      workspaceBackground: const Color(0xFFF0F4EC),
      panelSurface: const Color(0xFFFFFFFF),
    ),
    BoardThemePreset.mahogany: _makeTheme(
      preset: BoardThemePreset.mahogany,
      lightSquare: const Color(0xFFF3DEC7),
      darkSquare: const Color(0xFF7B3326),
      boardFrame: const Color(0xFF3A150F),
      previewBorder: const Color(0xFFB45309),
      workspaceBackground: const Color(0xFFF5ECE6),
      panelSurface: const Color(0xFFFDF9F6),
      texture: BoardSurfaceTexture.woodGrain,
    ),
    BoardThemePreset.cherryWood: _makeTheme(
      preset: BoardThemePreset.cherryWood,
      lightSquare: const Color(0xFFF8E5CF),
      darkSquare: const Color(0xFF91442A),
      boardFrame: const Color(0xFF491E12),
      previewBorder: const Color(0xFFC2410C),
      workspaceBackground: const Color(0xFFF8F0E8),
      panelSurface: const Color(0xFFFFFFFF),
      texture: BoardSurfaceTexture.woodGrain,
    ),
    BoardThemePreset.oakPark: _makeTheme(
      preset: BoardThemePreset.oakPark,
      lightSquare: const Color(0xFFF2E2BD),
      darkSquare: const Color(0xFF7C5E34),
      boardFrame: const Color(0xFF3A2B15),
      previewBorder: const Color(0xFF854D0E),
      workspaceBackground: const Color(0xFFF4EFE4),
      panelSurface: const Color(0xFFFDFBF6),
      texture: BoardSurfaceTexture.woodGrain,
    ),
    BoardThemePreset.walnutBronze: _makeTheme(
      preset: BoardThemePreset.walnutBronze,
      lightSquare: const Color(0xFFE7D3B5),
      darkSquare: const Color(0xFF5E432C),
      boardFrame: const Color(0xFF281C11),
      previewBorder: const Color(0xFFF59E0B),
      workspaceBackground: const Color(0xFF191512),
      panelSurface: const Color(0xFF241E19),
      texture: BoardSurfaceTexture.woodGrain,
    ),
    BoardThemePreset.teakChampionship: _makeTheme(
      preset: BoardThemePreset.teakChampionship,
      lightSquare: const Color(0xFFEFD7B4),
      darkSquare: const Color(0xFF6F4720),
      boardFrame: const Color(0xFF33200D),
      previewBorder: const Color(0xFFD97706),
      workspaceBackground: const Color(0xFFF6EFE6),
      panelSurface: const Color(0xFFFFFFFF),
      texture: BoardSurfaceTexture.woodGrain,
    ),

    // Stone & Minimal (4)
    BoardThemePreset.carraraStone: _makeTheme(
      preset: BoardThemePreset.carraraStone,
      lightSquare: const Color(0xFFF4F6F8),
      darkSquare: const Color(0xFF60707E),
      boardFrame: const Color(0xFF242E38),
      previewBorder: const Color(0xFF0369A1),
      workspaceBackground: const Color(0xFFEFF2F5),
      panelSurface: const Color(0xFFFFFFFF),
      texture: BoardSurfaceTexture.marbleVein,
    ),
    BoardThemePreset.obsidianSlate: _makeTheme(
      preset: BoardThemePreset.obsidianSlate,
      lightSquare: const Color(0xFFD4DAE2),
      darkSquare: const Color(0xFF323946),
      boardFrame: const Color(0xFF141820),
      previewBorder: const Color(0xFF60A5FA),
      workspaceBackground: const Color(0xFF101319),
      panelSurface: const Color(0xFF191E28),
      texture: BoardSurfaceTexture.marbleVein,
    ),
    BoardThemePreset.jadeMineral: _makeTheme(
      preset: BoardThemePreset.jadeMineral,
      lightSquare: const Color(0xFFE4F0E9),
      darkSquare: const Color(0xFF2E6B58),
      boardFrame: const Color(0xFF14352B),
      previewBorder: const Color(0xFF059669),
      workspaceBackground: const Color(0xFFEEF5F1),
      panelSurface: const Color(0xFFFFFFFF),
      texture: BoardSurfaceTexture.marbleVein,
    ),
    BoardThemePreset.basaltSand: _makeTheme(
      preset: BoardThemePreset.basaltSand,
      lightSquare: const Color(0xFFECE5D8),
      darkSquare: const Color(0xFF4C4F54),
      boardFrame: const Color(0xFF202226),
      previewBorder: const Color(0xFF0F766E),
      workspaceBackground: const Color(0xFFF2EFE9),
      panelSurface: const Color(0xFFFFFFFF),
    ),

    // Dark & Neon (7)
    BoardThemePreset.midnightBlue: _makeTheme(
      preset: BoardThemePreset.midnightBlue,
      lightSquare: const Color(0xFFC8D8EC),
      darkSquare: const Color(0xFF223C66),
      boardFrame: const Color(0xFF0D1B33),
      previewBorder: const Color(0xFF38BDF8),
      workspaceBackground: const Color(0xFF0B1324),
      panelSurface: const Color(0xFF13203A),
    ),
    BoardThemePreset.emeraldNight: _makeTheme(
      preset: BoardThemePreset.emeraldNight,
      lightSquare: const Color(0xFFCDE5D6),
      darkSquare: const Color(0xFF1F5841),
      boardFrame: const Color(0xFF0B241A),
      previewBorder: const Color(0xFF34D399),
      workspaceBackground: const Color(0xFF0B1813),
      panelSurface: const Color(0xFF12261F),
    ),
    BoardThemePreset.cyberTeal: _makeTheme(
      preset: BoardThemePreset.cyberTeal,
      lightSquare: const Color(0xFFC7EBF0),
      darkSquare: const Color(0xFF155E75),
      boardFrame: const Color(0xFF082F40),
      previewBorder: const Color(0xFF22D3EE),
      workspaceBackground: const Color(0xFF08141B),
      panelSurface: const Color(0xFF10222D),
      selectedSquareTint: const Color(0x8822D3EE),
    ),
    BoardThemePreset.amethystNight: _makeTheme(
      preset: BoardThemePreset.amethystNight,
      lightSquare: const Color(0xFFE0D5F5),
      darkSquare: const Color(0xFF53338A),
      boardFrame: const Color(0xFF22133E),
      previewBorder: const Color(0xFFC084FC),
      workspaceBackground: const Color(0xFF120D1F),
      panelSurface: const Color(0xFF1C1430),
    ),
    BoardThemePreset.crimsonShadow: _makeTheme(
      preset: BoardThemePreset.crimsonShadow,
      lightSquare: const Color(0xFFF3D5D8),
      darkSquare: const Color(0xFF7D2332),
      boardFrame: const Color(0xFF330C13),
      previewBorder: const Color(0xFFFB7185),
      workspaceBackground: const Color(0xFF170B0E),
      panelSurface: const Color(0xFF261217),
    ),
    BoardThemePreset.carbonGold: _makeTheme(
      preset: BoardThemePreset.carbonGold,
      lightSquare: const Color(0xFFE8DFC2),
      darkSquare: const Color(0xFF3B3830),
      boardFrame: const Color(0xFF161511),
      previewBorder: const Color(0xFFFBBF24),
      workspaceBackground: const Color(0xFF111110),
      panelSurface: const Color(0xFF1C1B18),
    ),
    BoardThemePreset.velvetIndigo: _makeTheme(
      preset: BoardThemePreset.velvetIndigo,
      lightSquare: const Color(0xFFD7DBFA),
      darkSquare: const Color(0xFF39428C),
      boardFrame: const Color(0xFF181D47),
      previewBorder: const Color(0xFF818CF8),
      workspaceBackground: const Color(0xFF0F1226),
      panelSurface: const Color(0xFF181D3A),
    ),

    // Pastel & Heritage (7)
    BoardThemePreset.sageMeadow: _makeTheme(
      preset: BoardThemePreset.sageMeadow,
      lightSquare: const Color(0xFFF1F5EA),
      darkSquare: const Color(0xFF4F7252),
      boardFrame: const Color(0xFF253B27),
      previewBorder: const Color(0xFF16A34A),
      workspaceBackground: const Color(0xFFF4F7F1),
      panelSurface: const Color(0xFFFFFFFF),
    ),
    BoardThemePreset.coralCoast: _makeTheme(
      preset: BoardThemePreset.coralCoast,
      lightSquare: const Color(0xFFFDF0E8),
      darkSquare: const Color(0xFF963F3B),
      boardFrame: const Color(0xFF4A1D1B),
      previewBorder: const Color(0xFFE11D48),
      workspaceBackground: const Color(0xFFFCF3EF),
      panelSurface: const Color(0xFFFFFFFF),
    ),
    BoardThemePreset.lavenderMist: _makeTheme(
      preset: BoardThemePreset.lavenderMist,
      lightSquare: const Color(0xFFF3EFFB),
      darkSquare: const Color(0xFF645093),
      boardFrame: const Color(0xFF2D224A),
      previewBorder: const Color(0xFF7C3AED),
      workspaceBackground: const Color(0xFFF6F4FA),
      panelSurface: const Color(0xFFFFFFFF),
    ),
    BoardThemePreset.nordicFjord: _makeTheme(
      preset: BoardThemePreset.nordicFjord,
      lightSquare: const Color(0xFFEDF4F8),
      darkSquare: const Color(0xFF3B6682),
      boardFrame: const Color(0xFF1A3242),
      previewBorder: const Color(0xFF0284C7),
      workspaceBackground: const Color(0xFFF0F5F9),
      panelSurface: const Color(0xFFFFFFFF),
    ),
    BoardThemePreset.autumnAmber: _makeTheme(
      preset: BoardThemePreset.autumnAmber,
      lightSquare: const Color(0xFFFAF0DC),
      darkSquare: const Color(0xFF8C5320),
      boardFrame: const Color(0xFF42230A),
      previewBorder: const Color(0xFFD97706),
      workspaceBackground: const Color(0xFFF9F3EA),
      panelSurface: const Color(0xFFFFFFFF),
      texture: BoardSurfaceTexture.woodGrain,
    ),
    BoardThemePreset.oceanicBlue: _makeTheme(
      preset: BoardThemePreset.oceanicBlue,
      lightSquare: const Color(0xFFE6F2FA),
      darkSquare: const Color(0xFF265C8A),
      boardFrame: const Color(0xFF112D46),
      previewBorder: const Color(0xFF0284C7),
      workspaceBackground: const Color(0xFFEEF6FC),
      panelSurface: const Color(0xFFFFFFFF),
    ),
    BoardThemePreset.editorialNewsprint: _makeTheme(
      preset: BoardThemePreset.editorialNewsprint,
      lightSquare: const Color(0xFFF6F2E7),
      darkSquare: const Color(0xFF5D5952),
      boardFrame: const Color(0xFF272522),
      previewBorder: const Color(0xFF374151),
      workspaceBackground: const Color(0xFFF2EDE0),
      panelSurface: const Color(0xFFFCF9F2),
    ),

    // High Contrast & Colorblind (4)
    BoardThemePreset.deuteranopiaBlue: _makeTheme(
      preset: BoardThemePreset.deuteranopiaBlue,
      lightSquare: const Color(0xFFFDF3D6),
      darkSquare: const Color(0xFF18518A),
      boardFrame: const Color(0xFF0A2744),
      previewBorder: const Color(0xFF0284C7),
      workspaceBackground: const Color(0xFFF5F3ED),
      panelSurface: const Color(0xFFFFFFFF),
      lastMoveTint: const Color(0x88E69F00),
      selectedSquareTint: const Color(0x8856B4E9),
      checkRing: const Color(0xFFD55E00),
      pieceStrokeWidth: 1.9,
      isColorblindSafe: true,
    ),
    BoardThemePreset.tritanopiaRose: _makeTheme(
      preset: BoardThemePreset.tritanopiaRose,
      lightSquare: const Color(0xFFF8EFF4),
      darkSquare: const Color(0xFF7D2448),
      boardFrame: const Color(0xFF3B0D20),
      previewBorder: const Color(0xFF0D9488),
      workspaceBackground: const Color(0xFFF7F2F5),
      panelSurface: const Color(0xFFFFFFFF),
      lastMoveTint: const Color(0x882DD4BF),
      selectedSquareTint: const Color(0x880284C7),
      checkRing: const Color(0xFFB91C1C),
      pieceStrokeWidth: 1.9,
      isColorblindSafe: true,
    ),
    BoardThemePreset.monochromeInk: _makeTheme(
      preset: BoardThemePreset.monochromeInk,
      lightSquare: const Color(0xFFFFFFFF),
      darkSquare: const Color(0xFF424242),
      boardFrame: const Color(0xFF0D0D0D),
      previewBorder: const Color(0xFF111827),
      workspaceBackground: const Color(0xFFF3F4F6),
      panelSurface: const Color(0xFFFFFFFF),
      pieceStrokeWidth: 2.0,
      isHighContrast: true,
      isColorblindSafe: true,
    ),
    BoardThemePreset.oledPureContrast: _makeTheme(
      preset: BoardThemePreset.oledPureContrast,
      lightSquare: const Color(0xFFF2F2F2),
      darkSquare: const Color(0xFF1F242D),
      boardFrame: const Color(0xFF000000),
      previewBorder: const Color(0xFF38BDF8),
      workspaceBackground: const Color(0xFF000000),
      panelSurface: const Color(0xFF0D1117),
      blackPieceFill: const Color(0xFF11141A),
      blackPieceStroke: const Color(0xFFFFFFFF),
      pieceStrokeWidth: 2.1,
      isHighContrast: true,
      isColorblindSafe: true,
    ),
  };

  /// Returns themes belonging to [category] (or all themes for [BoardThemeCategory.all]).
  static List<StudioBoardTheme> byCategory(BoardThemeCategory category) {
    if (category == BoardThemeCategory.all) return all;
    return all
        .where((StudioBoardTheme t) => t.preset.category == category)
        .toList(growable: false);
  }

  /// Filters built-in themes cleanly by category and search query (`12.2.1`).
  static List<StudioBoardTheme> search({
    String query = '',
    BoardThemeCategory category = BoardThemeCategory.all,
  }) {
    final String q = query.trim().toLowerCase();
    return byCategory(category).where((StudioBoardTheme t) {
      if (q.isEmpty) return true;
      return t.preset.label.toLowerCase().contains(q) ||
          t.preset.category.label.toLowerCase().contains(q);
    }).toList(growable: false);
  }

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
      'texture': theme.texture.name,
      'piece_stroke_width': theme.pieceStrokeWidth,
      'is_colorblind_safe': theme.isColorblindSafe,
      'is_high_contrast': theme.isHighContrast,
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
    final String? texStr = json['texture'] as String?;
    final BoardSurfaceTexture tex = BoardSurfaceTexture.values.firstWhere(
      (BoardSurfaceTexture t) => t.name == texStr,
      orElse: () => base.texture,
    );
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
          texture: tex,
          pieceStrokeWidth:
              (json['piece_stroke_width'] as num?)?.toDouble() ??
                  base.pieceStrokeWidth,
          isColorblindSafe:
              json['is_colorblind_safe'] as bool? ?? base.isColorblindSafe,
          isHighContrast:
              json['is_high_contrast'] as bool? ?? base.isHighContrast,
        )
        .withWcagSafeForegrounds();
  }

  static List<StudioBoardTheme> get all =>
      BoardThemePreset.values.map(byPreset).toList(growable: false);
}
