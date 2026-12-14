import 'dart:convert';
import 'dart:math' as math;

import '../adaptive/adaptive_models.dart';
import '../curriculum/curriculum_models.dart';
import '../engine/engine_models.dart';
import '../onboarding/onboarding_models.dart';
import '../openings/master_games_models.dart';
import '../openings/prep_notebook_models.dart';
import '../openings/repertoire_models.dart';
import 'storage_models.dart';
import 'storage_web_kv_stub.dart'
    if (dart.library.js_interop) 'storage_web_kv_web.dart' as web_kv;

/// Self-contained browser `localStorage` / volatile JSON persistence backend
/// used automatically on Flutter Web when `sql.js` is not loaded (`Subphase 12.1.1`).
///
/// Supports 100% of `StudioDatabase` tables, LWW sync roundtrips, GM Classics
/// bookmarks/notes/progress/packs, Onboarding state, Engine config, and Video
/// presets without external `sql.js` script downloads.
class WebStoreBackend {
  WebStoreBackend({
    required this.persistent,
    this.storageKey = defaultStorageKey,
  }) {
    if (persistent) {
      _loadFromBrowser();
    }
  }

  static const String defaultStorageKey = 'chess_mastery_studio_web_db_v2';

  final bool persistent;
  final String storageKey;

  final Map<String, FsrsCardStateDto> fsrsCards = <String, FsrsCardStateDto>{};
  final Map<String, StudyTelemetryEventDto> telemetryEvents =
      <String, StudyTelemetryEventDto>{};
  final Map<String, StudyNotebookNoteDto> studyNotes =
      <String, StudyNotebookNoteDto>{};
  final Map<String, OpeningRepertoireDto> customRepertoires =
      <String, OpeningRepertoireDto>{};
  final Map<String, SavedPgnEntryDto> savedPgns = <String, SavedPgnEntryDto>{};
  final Map<String, GmGameProgressDto> gmProgress =
      <String, GmGameProgressDto>{};
  final Map<String, GmGameBookmarkDto> gmBookmarks =
      <String, GmGameBookmarkDto>{};
  final Map<String, GmGameNoteDto> gmNotes = <String, GmGameNoteDto>{};
  final Map<String, GmOfflinePackDto> gmOfflinePacks =
      <String, GmOfflinePackDto>{};

  StudioSettingsSnapshotDto settings = const StudioSettingsSnapshotDto();
  OnboardingStateDto onboarding = const OnboardingStateDto();
  EngineConfigDto engineConfig = const EngineConfigDto();
  VideoSettingsSnapshotDto videoSettings = const VideoSettingsSnapshotDto();
  int? adaptiveDay;
  List<String> completedModuleIds = <String>[];
  List<MasteryCertificateDto> masteryCertificates =
      <MasteryCertificateDto>[];
  List<Map<String, dynamic>> customAdaptiveCatalog = <Map<String, dynamic>>[];

  void _loadFromBrowser() {
    final String? raw = web_kv.readWebKv(storageKey);
    if (raw == null || raw.trim().isEmpty) return;
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      for (final dynamic e in (decoded['fsrs_cards'] as List<dynamic>? ?? const <dynamic>[])) {
        final FsrsCardStateDto c = FsrsCardStateDto.fromJson(e as Map<String, dynamic>);
        fsrsCards[c.cardId] = c;
      }
      for (final dynamic e in (decoded['telemetry_events'] as List<dynamic>? ?? const <dynamic>[])) {
        final StudyTelemetryEventDto t =
            StudyTelemetryEventDto.fromJson(e as Map<String, dynamic>);
        telemetryEvents[t.eventId] = t;
      }
      for (final dynamic e in (decoded['study_notes'] as List<dynamic>? ?? const <dynamic>[])) {
        final StudyNotebookNoteDto n =
            StudyNotebookNoteDto.fromJson(e as Map<String, dynamic>);
        studyNotes[n.id] = n;
      }
      for (final dynamic e in (decoded['custom_repertoires'] as List<dynamic>? ?? const <dynamic>[])) {
        final OpeningRepertoireDto r =
            OpeningRepertoireDto.fromJson(e as Map<String, dynamic>);
        customRepertoires[r.id] = r;
      }
      for (final dynamic e in (decoded['saved_pgns'] as List<dynamic>? ?? const <dynamic>[])) {
        final SavedPgnEntryDto p =
            SavedPgnEntryDto.fromJson(e as Map<String, dynamic>);
        savedPgns[p.id] = p;
      }
      for (final dynamic e in (decoded['gm_game_progress'] as List<dynamic>? ?? const <dynamic>[])) {
        final GmGameProgressDto g =
            GmGameProgressDto.fromJson(e as Map<String, dynamic>);
        gmProgress[g.gameId] = g;
      }
      for (final dynamic e in (decoded['gm_game_bookmarks'] as List<dynamic>? ?? const <dynamic>[])) {
        final GmGameBookmarkDto b =
            GmGameBookmarkDto.fromJson(e as Map<String, dynamic>);
        gmBookmarks[b.bookmarkId] = b;
      }
      for (final dynamic e in (decoded['gm_game_notes'] as List<dynamic>? ?? const <dynamic>[])) {
        final GmGameNoteDto n =
            GmGameNoteDto.fromJson(e as Map<String, dynamic>);
        gmNotes[n.noteId] = n;
      }
      for (final dynamic e in (decoded['gm_offline_packs'] as List<dynamic>? ?? const <dynamic>[])) {
        final GmOfflinePackDto k =
            GmOfflinePackDto.fromJson(e as Map<String, dynamic>);
        gmOfflinePacks[k.packId] = k;
      }
      if (decoded['settings'] is Map<String, dynamic>) {
        settings = StudioSettingsSnapshotDto.fromJson(
          decoded['settings'] as Map<String, dynamic>,
        );
      }
      if (decoded['onboarding'] is Map<String, dynamic>) {
        onboarding = OnboardingStateDto.fromJson(
          decoded['onboarding'] as Map<String, dynamic>,
        );
      }
      if (decoded['engine_config'] is Map<String, dynamic>) {
        engineConfig = EngineConfigDto.fromJson(
          decoded['engine_config'] as Map<String, dynamic>,
        );
      }
      if (decoded['video_settings'] is Map<String, dynamic>) {
        videoSettings = VideoSettingsSnapshotDto.fromJson(
          decoded['video_settings'] as Map<String, dynamic>,
        );
      }
      if (decoded['adaptive_day'] is num) {
        adaptiveDay = (decoded['adaptive_day'] as num).toInt();
      }
      if (decoded['completed_modules'] is List<dynamic>) {
        completedModuleIds = (decoded['completed_modules'] as List<dynamic>)
            .whereType<String>()
            .toList(growable: true);
      }
      if (decoded['mastery_certificates'] is List<dynamic>) {
        masteryCertificates =
            (decoded['mastery_certificates'] as List<dynamic>)
                .whereType<Map<String, dynamic>>()
                .map(MasteryCertificateDto.fromJson)
                .toList(growable: true);
      }
      if (decoded['adaptive_custom_catalog'] is List<dynamic>) {
        customAdaptiveCatalog = (decoded['adaptive_custom_catalog'] as List<dynamic>)
            .whereType<Map<String, dynamic>>()
            .toList(growable: true);
      }
    } catch (_) {}
  }

  void persist() {
    if (!persistent) return;
    final String json = jsonEncode(<String, dynamic>{
      'schema_version': 2,
      'fsrs_cards': fsrsCards.values.map((e) => e.toJson()).toList(growable: false),
      'telemetry_events':
          telemetryEvents.values.map((e) => e.toJson()).toList(growable: false),
      'study_notes':
          studyNotes.values.map((e) => e.toJson()).toList(growable: false),
      'custom_repertoires':
          customRepertoires.values.map((e) => e.toJson()).toList(growable: false),
      'saved_pgns': savedPgns.values.map((e) => e.toJson()).toList(growable: false),
      'gm_game_progress':
          gmProgress.values.map((e) => e.toJson()).toList(growable: false),
      'gm_game_bookmarks':
          gmBookmarks.values.map((e) => e.toJson()).toList(growable: false),
      'gm_game_notes':
          gmNotes.values.map((e) => e.toJson()).toList(growable: false),
      'gm_offline_packs':
          gmOfflinePacks.values.map((e) => e.toJson()).toList(growable: false),
      'settings': settings.toJson(),
      'onboarding': onboarding.toJson(),
      'engine_config': engineConfig.toJson(),
      'video_settings': videoSettings.toJson(),
      'adaptive_day': adaptiveDay,
      'completed_modules': completedModuleIds,
      'mastery_certificates':
          masteryCertificates.map((c) => c.toJson()).toList(growable: false),
      'adaptive_custom_catalog': customAdaptiveCatalog,
    });
    web_kv.writeWebKv(storageKey, json);
  }

  Map<String, int> tableCounts() {
    return <String, int>{
      'fsrs_cards': fsrsCards.length,
      'telemetry_events': telemetryEvents.length,
      'study_notes': studyNotes.length,
      'custom_repertoires': customRepertoires.length,
      'saved_pgns': savedPgns.length,
      'app_settings': 1,
      'gm_game_progress': gmProgress.length,
      'gm_game_bookmarks': gmBookmarks.length,
      'gm_game_notes': gmNotes.length,
      'gm_offline_packs': gmOfflinePacks.length,
      'video_export_presets': 1,
    };
  }

  StudioSyncPayloadDto loadFullPayload() {
    final int effectiveSettingsUpdatedAt = math.max(
      settings.updatedAtEpochMs,
      math.max(onboarding.updatedAtEpochMs, videoSettings.updatedAtEpochMs),
    );
    final bool preferOnboarding = onboarding.completed ||
        onboarding.updatedAtEpochMs >= settings.updatedAtEpochMs;
    final StudioSettingsSnapshotDto enriched = StudioSettingsSnapshotDto(
      appThemeMode: settings.appThemeMode,
      themePreset: settings.themePreset,
      customThemeJson: settings.customThemeJson,
      pieceStyle: settings.pieceStyle,
      coordinateMode: settings.coordinateMode,
      animationSpeed: settings.animationSpeed,
      visualClarityMode: settings.visualClarityMode,
      soundEnabled: settings.soundEnabled,
      blindfoldHidePieces: settings.blindfoldHidePieces,
      syncEndpointUrl: settings.syncEndpointUrl,
      onboardingCompleted: preferOnboarding
          ? onboarding.completed
          : settings.onboardingCompleted,
      onboardingSkillLevel: preferOnboarding
          ? onboarding.skillLevel.wireName
          : settings.onboardingSkillLevel,
      videoDefaultsJson: jsonEncode(videoSettings.toJson()),
      updatedAtEpochMs: effectiveSettingsUpdatedAt,
    );
    return StudioSyncPayloadDto(
      fsrsCards: fsrsCards.values.toList(growable: false)
        ..sort((a, b) => a.cardId.compareTo(b.cardId)),
      telemetryEvents: telemetryEvents.values.toList(growable: false)
        ..sort((a, b) => a.eventId.compareTo(b.eventId)),
      studyNotes: studyNotes.values.toList(growable: false)
        ..sort((a, b) => a.id.compareTo(b.id)),
      customRepertoires: customRepertoires.values.toList(growable: false)
        ..sort((a, b) => a.id.compareTo(b.id)),
      savedPgns: savedPgns.values.toList(growable: false)
        ..sort((a, b) => b.updatedAtEpochMs.compareTo(a.updatedAtEpochMs)),
      settings: enriched,
      gmGameProgress: gmProgress.values.toList(growable: false)
        ..sort((a, b) => b.updatedAtEpochMs.compareTo(a.updatedAtEpochMs)),
      gmGameBookmarks: gmBookmarks.values.toList(growable: false)
        ..sort((a, b) => b.createdAtEpochMs.compareTo(a.createdAtEpochMs)),
      gmGameNotes: gmNotes.values.toList(growable: false)
        ..sort((a, b) => b.updatedAtEpochMs.compareTo(a.updatedAtEpochMs)),
      gmOfflinePacks: gmOfflinePacks.values.toList(growable: false)
        ..sort((a, b) => a.packId.compareTo(b.packId)),
    );
  }

  void replaceFullPayload(StudioSyncPayloadDto payload) {
    fsrsCards
      ..clear()
      ..addEntries(payload.fsrsCards.map((c) => MapEntry(c.cardId, c)));
    telemetryEvents
      ..clear()
      ..addEntries(payload.telemetryEvents.map((e) => MapEntry(e.eventId, e)));
    studyNotes
      ..clear()
      ..addEntries(payload.studyNotes.map((n) => MapEntry(n.id, n)));
    customRepertoires
      ..clear()
      ..addEntries(payload.customRepertoires.map((r) => MapEntry(r.id, r)));
    savedPgns
      ..clear()
      ..addEntries(payload.savedPgns.map((p) => MapEntry(p.id, p)));
    gmProgress
      ..clear()
      ..addEntries(payload.gmGameProgress.map((g) => MapEntry(g.gameId, g)));
    gmBookmarks
      ..clear()
      ..addEntries(
          payload.gmGameBookmarks.map((b) => MapEntry(b.bookmarkId, b)));
    gmNotes
      ..clear()
      ..addEntries(payload.gmGameNotes.map((n) => MapEntry(n.noteId, n)));
    gmOfflinePacks
      ..clear()
      ..addEntries(payload.gmOfflinePacks.map((k) => MapEntry(k.packId, k)));
    settings = payload.settings;
    onboarding = OnboardingStateDto(
      completed: payload.settings.onboardingCompleted,
      skillLevel:
          OnboardingSkillLevel.fromWire(payload.settings.onboardingSkillLevel),
      updatedAtEpochMs: payload.settings.updatedAtEpochMs,
    );
    if (payload.settings.videoDefaultsJson != null &&
        payload.settings.videoDefaultsJson!.trim().isNotEmpty) {
      try {
        final Object? decoded =
            jsonDecode(payload.settings.videoDefaultsJson!);
        if (decoded is Map<String, dynamic>) {
          videoSettings = VideoSettingsSnapshotDto.fromJson(decoded);
        }
      } catch (_) {}
    } else {
      videoSettings = const VideoSettingsSnapshotDto();
    }
    persist();
  }

  void clearAll() {
    fsrsCards.clear();
    telemetryEvents.clear();
    studyNotes.clear();
    customRepertoires.clear();
    savedPgns.clear();
    gmProgress.clear();
    gmBookmarks.clear();
    gmNotes.clear();
    gmOfflinePacks.clear();
    settings = const StudioSettingsSnapshotDto();
    onboarding = const OnboardingStateDto();
    engineConfig = const EngineConfigDto();
    videoSettings = const VideoSettingsSnapshotDto();
    adaptiveDay = null;
    completedModuleIds = <String>[];
    customAdaptiveCatalog = <Map<String, dynamic>>[];
    if (persistent) {
      web_kv.removeWebKv(storageKey);
    }
  }
}
