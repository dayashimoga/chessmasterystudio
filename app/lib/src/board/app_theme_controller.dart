import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../audio/board_sound_service.dart';
import '../storage/storage_models.dart';
import '../storage/studio_database.dart';
import 'board_animation_state.dart';
import 'board_theme.dart';
import 'theme_prefs_store.dart';

/// User-selectable application surface theme mode (`P0 — Theme`).
enum AppThemeMode {
  system('System'),
  light('Light'),
  dark('Dark');

  const AppThemeMode(this.label);
  final String label;

  String get storageKey => name;

  ThemeMode get materialThemeMode => switch (this) {
        AppThemeMode.system => ThemeMode.system,
        AppThemeMode.light => ThemeMode.light,
        AppThemeMode.dark => ThemeMode.dark,
      };

  static AppThemeMode fromStorageKey(String? raw) {
    return switch ((raw ?? '').trim().toLowerCase()) {
      'light' => AppThemeMode.light,
      'dark' => AppThemeMode.dark,
      _ => AppThemeMode.system,
    };
  }
}

/// Persisted workspace appearance & accessibility preferences loaded before
/// `runApp` (Frame 1) and mirrored into Drift SQLite `app_settings`.
class AppThemeController extends ChangeNotifier with WidgetsBindingObserver {
  AppThemeController({
    ThemePrefsStore? store,
    StudioDatabase? database,
    AppThemeMode initialAppThemeMode = AppThemeMode.system,
    BoardThemePreset initialBoardPreset = BoardThemePreset.classic,
    StudioBoardTheme? initialCustomThemeOverride,
    VectorPieceStyle initialPieceStyle = VectorPieceStyle.classicStaunton,
    CoordinateDisplayMode initialCoordinateMode =
        CoordinateDisplayMode.insideCorners,
    AnimationSpeedPreset initialAnimationSpeed = AnimationSpeedPreset.normal,
    SoundThemePreset initialSoundTheme = SoundThemePreset.woodThud,
    bool initialVisualClarity = false,
    bool initialBlindfoldHidePieces = false,
    Brightness? initialPlatformBrightness,
    bool observePlatformBrightness = true,
  })  : _store = store,
        _database = database,
        _appThemeMode = initialAppThemeMode,
        _boardPreset = initialBoardPreset,
        _customThemeOverride = initialCustomThemeOverride,
        _pieceStyle = initialPieceStyle,
        _coordinateMode = initialCoordinateMode,
        _animationSpeed = initialAnimationSpeed,
        _soundTheme = initialSoundTheme,
        _visualClarityMode = initialVisualClarity,
        _blindfoldHidePieces = initialBlindfoldHidePieces,
        _platformBrightness = initialPlatformBrightness ??
            WidgetsBinding.instance.platformDispatcher.platformBrightness,
        _observingPlatform = observePlatformBrightness {
    if (_observingPlatform) {
      WidgetsBinding.instance.addObserver(this);
    }
  }

  final ThemePrefsStore? _store;
  final StudioDatabase? _database;
  final bool _observingPlatform;

  AppThemeMode _appThemeMode;
  BoardThemePreset _boardPreset;
  StudioBoardTheme? _customThemeOverride;
  VectorPieceStyle _pieceStyle;
  CoordinateDisplayMode _coordinateMode;
  AnimationSpeedPreset _animationSpeed;
  SoundThemePreset _soundTheme;
  bool _visualClarityMode;
  bool _blindfoldHidePieces;
  Brightness _platformBrightness;
  int _updatedAtEpochMs = 0;
  bool _disposed = false;
  int _pendingCount = 0;
  Future<void> _pendingPersist = Future<void>.value();

  /// Whether fast-file / SQLite persistence writes are still in flight.
  bool get hasPendingPersist => _pendingCount > 0;

  /// Waits for all queued fast-file and SQLite persistence writes to complete.
  Future<void> flush() => _pendingPersist;

  AppThemeMode get appThemeMode => _appThemeMode;
  BoardThemePreset get boardPreset => _boardPreset;
  StudioBoardTheme? get customThemeOverride => _customThemeOverride;
  VectorPieceStyle get pieceStyle => _pieceStyle;
  CoordinateDisplayMode get coordinateMode => _coordinateMode;
  AnimationSpeedPreset get animationSpeed => _animationSpeed;
  SoundThemePreset get soundTheme => _soundTheme;
  bool get visualClarityMode => _visualClarityMode;
  bool get blindfoldHidePieces => _blindfoldHidePieces;
  Brightness get platformBrightness => _platformBrightness;

  /// Effective brightness after resolving `AppThemeMode` against OS brightness.
  Brightness get effectiveBrightness => switch (_appThemeMode) {
        AppThemeMode.light => Brightness.light,
        AppThemeMode.dark => Brightness.dark,
        AppThemeMode.system => _platformBrightness,
      };

  ThemeMode get materialThemeMode => _appThemeMode.materialThemeMode;

  /// Resolves the active [StudioBoardTheme] respecting both user customizations
  /// and `AppThemeMode` / live OS dark-light state.
  StudioBoardTheme resolvedBoardTheme({Brightness? targetBrightness}) {
    if (_customThemeOverride != null) {
      return BoardThemeRegistry.adaptSurfaceBrightness(
        _customThemeOverride!,
        targetBrightness ?? effectiveBrightness,
      );
    }
    final StudioBoardTheme base = BoardThemeRegistry.byPreset(_boardPreset);
    if (targetBrightness != null) {
      return BoardThemeRegistry.adaptSurfaceBrightness(base, targetBrightness);
    }
    return switch (_appThemeMode) {
      AppThemeMode.light =>
        BoardThemeRegistry.adaptSurfaceBrightness(base, Brightness.light),
      AppThemeMode.dark =>
        BoardThemeRegistry.adaptSurfaceBrightness(base, Brightness.dark),
      AppThemeMode.system => _platformBrightness == Brightness.dark
          ? BoardThemeRegistry.adaptSurfaceBrightness(base, Brightness.dark)
          : base,
    };
  }

  /// Hydrates saved preferences before Frame 1 (`main()`) from fast storage
  /// (falling back to SQLite `app_settings` if fast file is absent).
  static Future<AppThemeController> loadForStartup({
    ThemePrefsStore? store,
    StudioDatabase? database,
    Brightness? initialPlatformBrightness,
    bool observePlatformBrightness = true,
  }) async {
    final ThemePrefsStore effectiveStore =
        store ?? ThemePrefsStore.createPlatformDefault();
    final AppThemeController controller = AppThemeController(
      store: effectiveStore,
      database: database,
      initialPlatformBrightness: initialPlatformBrightness,
      observePlatformBrightness: observePlatformBrightness,
    );
    await controller.hydrateFromPersistence();
    return controller;
  }

  Future<void> hydrateFromPersistence() async {
    StudioSettingsSnapshotDto? loaded;
    String? soundName;
    if (_store != null) {
      final String? raw = await _store.loadRawJson();
      if (raw != null && raw.isNotEmpty) {
        try {
          final Map<String, dynamic> decoded =
              jsonDecode(raw) as Map<String, dynamic>;
          loaded = StudioSettingsSnapshotDto.fromJson(decoded);
          soundName = decoded['sound_theme'] as String?;
        } catch (_) {}
      }
    }
    if (_database != null) {
      try {
        final StudioSettingsSnapshotDto dbSettings =
            await _database.loadSettings();
        if (loaded == null ||
            dbSettings.updatedAtEpochMs > loaded.updatedAtEpochMs) {
          loaded = dbSettings;
        }
      } catch (_) {}
    }
    if (loaded != null && !_disposed) {
      _applyDto(loaded, soundName: soundName);
      notifyListeners();
    }
  }

  void _applyDto(StudioSettingsSnapshotDto dto, {String? soundName}) {
    _appThemeMode = AppThemeMode.fromStorageKey(dto.appThemeMode);
    _boardPreset = BoardThemeRegistry.presetByName(dto.themePreset);
    if (dto.customThemeJson != null && dto.customThemeJson!.trim().isNotEmpty) {
      try {
        final Map<String, dynamic> map =
            jsonDecode(dto.customThemeJson!) as Map<String, dynamic>;
        _customThemeOverride = BoardThemeRegistry.fromOverrideMap(map);
      } catch (_) {
        _customThemeOverride = null;
      }
    } else {
      _customThemeOverride = null;
    }
    _pieceStyle = VectorPieceStyle.values.firstWhere(
      (VectorPieceStyle s) => s.name == dto.pieceStyle,
      orElse: () => VectorPieceStyle.classicStaunton,
    );
    _coordinateMode = CoordinateDisplayMode.values.firstWhere(
      (CoordinateDisplayMode c) => c.name == dto.coordinateMode,
      orElse: () => CoordinateDisplayMode.insideCorners,
    );
    _animationSpeed = AnimationSpeedPreset.values.firstWhere(
      (AnimationSpeedPreset a) => a.name == dto.animationSpeed,
      orElse: () => AnimationSpeedPreset.normal,
    );
    if (soundName != null) {
      _soundTheme = SoundThemePreset.values.firstWhere(
        (SoundThemePreset s) => s.name == soundName,
        orElse: () => SoundThemePreset.woodThud,
      );
    } else {
      _soundTheme = dto.soundEnabled
          ? (_soundTheme == SoundThemePreset.muted
              ? SoundThemePreset.woodThud
              : _soundTheme)
          : SoundThemePreset.muted;
    }
    _visualClarityMode = dto.visualClarityMode;
    _blindfoldHidePieces = dto.blindfoldHidePieces;
    _updatedAtEpochMs = dto.updatedAtEpochMs;
  }

  StudioSettingsSnapshotDto toSettingsDto() {
    return StudioSettingsSnapshotDto(
      appThemeMode: _appThemeMode.storageKey,
      themePreset: _boardPreset.name,
      customThemeJson: _customThemeOverride == null
          ? null
          : jsonEncode(BoardThemeRegistry.toOverrideMap(_customThemeOverride!)),
      pieceStyle: _pieceStyle.name,
      coordinateMode: _coordinateMode.name,
      animationSpeed: _animationSpeed.name,
      visualClarityMode: _visualClarityMode,
      soundEnabled: _soundTheme != SoundThemePreset.muted,
      blindfoldHidePieces: _blindfoldHidePieces,
      updatedAtEpochMs: _updatedAtEpochMs,
    );
  }

  Future<void> setAppThemeMode(AppThemeMode mode) async {
    if (_appThemeMode == mode) return;
    _appThemeMode = mode;
    if (_customThemeOverride != null) {
      _customThemeOverride = BoardThemeRegistry.adaptSurfaceBrightness(
        _customThemeOverride!,
        effectiveBrightness,
      );
    }
    await _persist();
  }

  Future<void> setBoardPreset(BoardThemePreset preset) async {
    _boardPreset = preset;
    _customThemeOverride = null;
    await _persist();
  }

  Future<void> setCustomThemeOverride(StudioBoardTheme? custom) async {
    _customThemeOverride = custom;
    await _persist();
  }

  Future<void> resetCustomTheme() async {
    _customThemeOverride = null;
    await _persist();
  }

  Future<void> setPieceStyle(VectorPieceStyle style) async {
    _pieceStyle = style;
    await _persist();
  }

  Future<void> setCoordinateMode(CoordinateDisplayMode mode) async {
    _coordinateMode = mode;
    await _persist();
  }

  Future<void> setAnimationSpeed(AnimationSpeedPreset preset) async {
    _animationSpeed = preset;
    await _persist();
  }

  Future<void> setSoundTheme(SoundThemePreset preset) async {
    _soundTheme = preset;
    await _persist();
  }

  Future<void> setVisualClarityMode(bool enabled) async {
    _visualClarityMode = enabled;
    await _persist();
  }

  Future<void> setBlindfoldHidePieces(bool enabled) async {
    _blindfoldHidePieces = enabled;
    await _persist();
  }

  Future<void> _persist() {
    _updatedAtEpochMs = DateTime.now().millisecondsSinceEpoch;
    if (!_disposed) {
      notifyListeners();
    }
    final StudioSettingsSnapshotDto dto = toSettingsDto();
    final Map<String, dynamic> fullMap = dto.toJson()
      ..['sound_theme'] = _soundTheme.name;
    final String rawJson = jsonEncode(fullMap);
    _store?.saveRawJsonSync(rawJson);
    _pendingCount += 1;
    final Future<void> next = _pendingPersist.then((_) async {
      try {
        if (_store != null) {
          try {
            await _store.saveRawJson(rawJson);
          } catch (_) {}
        }
        if (_database != null) {
          try {
            await _database.saveSettings(dto);
          } catch (_) {}
        }
      } finally {
        _pendingCount = (_pendingCount - 1).clamp(0, 1 << 20);
      }
    });
    _pendingPersist = next.catchError((_) {});
    return next;
  }

  @override
  void didChangePlatformBrightness() {
    final Brightness next =
        WidgetsBinding.instance.platformDispatcher.platformBrightness;
    updatePlatformBrightness(next);
  }

  /// Updates the tracked OS brightness; notifies immediately in `System` mode.
  void updatePlatformBrightness(Brightness next) {
    if (_platformBrightness == next) return;
    _platformBrightness = next;
    if (_appThemeMode == AppThemeMode.system) {
      if (_customThemeOverride != null) {
        _customThemeOverride = BoardThemeRegistry.adaptSurfaceBrightness(
          _customThemeOverride!,
          next,
        );
      }
      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    if (_observingPlatform) {
      WidgetsBinding.instance.removeObserver(this);
    }
    super.dispose();
  }
}
