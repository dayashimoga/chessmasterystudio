/// Subphase 11.1 Local-First SQLite (`drift`), Backup/Export & Optional
/// Self-Hostable Sync DTOs matching `crates/study_core/src/storage.rs`.
library;

import '../adaptive/adaptive_models.dart';
import '../openings/master_games_models.dart';
import '../openings/prep_notebook_models.dart';
import '../openings/repertoire_models.dart';

class VideoSettingsSnapshotDto {
  const VideoSettingsSnapshotDto({
    this.aspect = 'landscape16x9',
    this.resolution = 'hd720p',
    this.fps = 24,
    this.msPerPly = 1200,
    this.introMs = 1200,
    this.outroMs = 1600,
    this.includeArrows = true,
    this.includeAnnotations = true,
    this.writeCaptions = true,
    this.soundPreset = 'woodThud',
    this.updatedAtEpochMs = 0,
  });

  factory VideoSettingsSnapshotDto.fromJson(Map<String, dynamic> json) {
    return VideoSettingsSnapshotDto(
      aspect: json['aspect'] as String? ?? 'landscape16x9',
      resolution: json['resolution'] as String? ?? 'hd720p',
      fps: ((json['fps'] as num?)?.toInt() ?? 24).clamp(1, 60),
      msPerPly: ((json['ms_per_ply'] as num?)?.toInt() ?? 1200).clamp(250, 10000),
      introMs: ((json['intro_ms'] as num?)?.toInt() ?? 1200).clamp(0, 10000),
      outroMs: ((json['outro_ms'] as num?)?.toInt() ?? 1600).clamp(0, 10000),
      includeArrows: json['include_arrows'] as bool? ?? true,
      includeAnnotations: json['include_annotations'] as bool? ?? true,
      writeCaptions: json['write_captions'] as bool? ?? true,
      soundPreset: json['sound_preset'] as String? ?? 'woodThud',
      updatedAtEpochMs: (json['updated_at_epoch_ms'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'aspect': aspect,
        'resolution': resolution,
        'fps': fps,
        'ms_per_ply': msPerPly,
        'intro_ms': introMs,
        'outro_ms': outroMs,
        'include_arrows': includeArrows,
        'include_annotations': includeAnnotations,
        'write_captions': writeCaptions,
        'sound_preset': soundPreset,
        'updated_at_epoch_ms': updatedAtEpochMs,
      };

  final String aspect;
  final String resolution;
  final int fps;
  final int msPerPly;
  final int introMs;
  final int outroMs;
  final bool includeArrows;
  final bool includeAnnotations;
  final bool writeCaptions;
  final String soundPreset;
  final int updatedAtEpochMs;
}

class StudioSettingsSnapshotDto {
  const StudioSettingsSnapshotDto({
    this.appThemeMode = 'system',
    this.themePreset = 'classic',
    this.customThemeJson,
    this.pieceStyle = 'classicStaunton',
    this.coordinateMode = 'insideCorners',
    this.animationSpeed = 'normal',
    this.visualClarityMode = false,
    this.soundEnabled = true,
    this.blindfoldHidePieces = false,
    this.syncEndpointUrl,
    this.onboardingCompleted = false,
    this.onboardingSkillLevel = 'intermediate',
    this.videoDefaultsJson,
    this.updatedAtEpochMs = 0,
  });

  factory StudioSettingsSnapshotDto.fromJson(Map<String, dynamic> json) {
    final String rawMode =
        (json['app_theme_mode'] as String? ?? 'system').trim().toLowerCase();
    final String normalizedMode = switch (rawMode) {
      'light' => 'light',
      'dark' => 'dark',
      _ => 'system',
    };
    final String rawSkill =
        (json['onboarding_skill_level'] as String? ?? 'intermediate')
            .trim()
            .toLowerCase();
    final String normalizedSkill = switch (rawSkill) {
      'beginner' => 'beginner',
      'advanced' => 'advanced',
      _ => 'intermediate',
    };
    return StudioSettingsSnapshotDto(
      appThemeMode: normalizedMode,
      themePreset: json['theme_preset'] as String? ?? 'classic',
      customThemeJson: json['custom_theme_json'] as String?,
      pieceStyle: json['piece_style'] as String? ?? 'classicStaunton',
      coordinateMode: json['coordinate_mode'] as String? ?? 'insideCorners',
      animationSpeed: json['animation_speed'] as String? ?? 'normal',
      visualClarityMode: json['visual_clarity_mode'] as bool? ?? false,
      soundEnabled: json['sound_enabled'] as bool? ?? true,
      blindfoldHidePieces: json['blindfold_hide_pieces'] as bool? ?? false,
      syncEndpointUrl: json['sync_endpoint_url'] as String?,
      onboardingCompleted: json['onboarding_completed'] as bool? ?? false,
      onboardingSkillLevel: normalizedSkill,
      videoDefaultsJson: json['video_defaults_json'] as String?,
      updatedAtEpochMs: (json['updated_at_epoch_ms'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'app_theme_mode': appThemeMode,
        'theme_preset': themePreset,
        if (customThemeJson != null) 'custom_theme_json': customThemeJson,
        'piece_style': pieceStyle,
        'coordinate_mode': coordinateMode,
        'animation_speed': animationSpeed,
        'visual_clarity_mode': visualClarityMode,
        'sound_enabled': soundEnabled,
        'blindfold_hide_pieces': blindfoldHidePieces,
        if (syncEndpointUrl != null) 'sync_endpoint_url': syncEndpointUrl,
        'onboarding_completed': onboardingCompleted,
        'onboarding_skill_level': onboardingSkillLevel,
        if (videoDefaultsJson != null) 'video_defaults_json': videoDefaultsJson,
        'updated_at_epoch_ms': updatedAtEpochMs,
      };

  final String appThemeMode;
  final String themePreset;
  final String? customThemeJson;
  final String pieceStyle;
  final String coordinateMode;
  final String animationSpeed;
  final bool visualClarityMode;
  final bool soundEnabled;
  final bool blindfoldHidePieces;
  final String? syncEndpointUrl;
  final bool onboardingCompleted;
  final String onboardingSkillLevel;
  final String? videoDefaultsJson;
  final int updatedAtEpochMs;
}

class SavedPgnEntryDto {
  const SavedPgnEntryDto({
    required this.id,
    required this.title,
    required this.white,
    required this.black,
    required this.result,
    required this.pgn,
    this.updatedAtEpochMs = 0,
  });

  factory SavedPgnEntryDto.fromJson(Map<String, dynamic> json) {
    return SavedPgnEntryDto(
      id: json['id'] as String,
      title: json['title'] as String,
      white: json['white'] as String,
      black: json['black'] as String,
      result: json['result'] as String,
      pgn: json['pgn'] as String,
      updatedAtEpochMs: (json['updated_at_epoch_ms'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'title': title,
        'white': white,
        'black': black,
        'result': result,
        'pgn': pgn,
        'updated_at_epoch_ms': updatedAtEpochMs,
      };

  final String id;
  final String title;
  final String white;
  final String black;
  final String result;
  final String pgn;
  final int updatedAtEpochMs;
}

class StudioSyncPayloadDto {
  const StudioSyncPayloadDto({
    this.fsrsCards = const <FsrsCardStateDto>[],
    this.telemetryEvents = const <StudyTelemetryEventDto>[],
    this.studyNotes = const <StudyNotebookNoteDto>[],
    this.customRepertoires = const <OpeningRepertoireDto>[],
    this.savedPgns = const <SavedPgnEntryDto>[],
    this.settings = const StudioSettingsSnapshotDto(),
    this.gmGameProgress = const <GmGameProgressDto>[],
    this.gmGameBookmarks = const <GmGameBookmarkDto>[],
    this.gmGameNotes = const <GmGameNoteDto>[],
    this.gmOfflinePacks = const <GmOfflinePackDto>[],
  });

  factory StudioSyncPayloadDto.fromJson(Map<String, dynamic> json) {
    return StudioSyncPayloadDto(
      fsrsCards: (json['fsrs_cards'] as List<dynamic>? ?? const [])
          .map((dynamic e) =>
              FsrsCardStateDto.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      telemetryEvents:
          (json['telemetry_events'] as List<dynamic>? ?? const [])
              .map((dynamic e) =>
                  _telemetryFromJson(e as Map<String, dynamic>))
              .toList(growable: false),
      studyNotes: (json['study_notes'] as List<dynamic>? ?? const [])
          .map((dynamic e) =>
              StudyNotebookNoteDto.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      customRepertoires:
          (json['custom_repertoires'] as List<dynamic>? ?? const [])
              .map((dynamic e) =>
                  OpeningRepertoireDto.fromJson(e as Map<String, dynamic>))
              .toList(growable: false),
      savedPgns: (json['saved_pgns'] as List<dynamic>? ?? const [])
          .map((dynamic e) =>
              SavedPgnEntryDto.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      settings: json['settings'] != null
          ? StudioSettingsSnapshotDto.fromJson(
              json['settings'] as Map<String, dynamic>,
            )
          : const StudioSettingsSnapshotDto(),
      gmGameProgress: (json['gm_game_progress'] as List<dynamic>? ?? const [])
          .map((dynamic e) =>
              GmGameProgressDto.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      gmGameBookmarks:
          (json['gm_game_bookmarks'] as List<dynamic>? ?? const [])
              .map((dynamic e) =>
                  GmGameBookmarkDto.fromJson(e as Map<String, dynamic>))
              .toList(growable: false),
      gmGameNotes: (json['gm_game_notes'] as List<dynamic>? ?? const [])
          .map((dynamic e) =>
              GmGameNoteDto.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      gmOfflinePacks: (json['gm_offline_packs'] as List<dynamic>? ?? const [])
          .map((dynamic e) =>
              GmOfflinePackDto.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'fsrs_cards': fsrsCards.map((c) => c.toJson()).toList(growable: false),
        'telemetry_events':
            telemetryEvents.map((e) => e.toJson()).toList(growable: false),
        'study_notes':
            studyNotes.map((n) => _noteToJson(n)).toList(growable: false),
        'custom_repertoires': customRepertoires
            .map((r) => r.toJson())
            .toList(growable: false),
        'saved_pgns': savedPgns.map((p) => p.toJson()).toList(growable: false),
        'settings': settings.toJson(),
        if (gmGameProgress.isNotEmpty)
          'gm_game_progress': gmGameProgress
              .map((GmGameProgressDto g) => g.toJson())
              .toList(growable: false),
        if (gmGameBookmarks.isNotEmpty)
          'gm_game_bookmarks': gmGameBookmarks
              .map((GmGameBookmarkDto b) => b.toJson())
              .toList(growable: false),
        if (gmGameNotes.isNotEmpty)
          'gm_game_notes': gmGameNotes
              .map((GmGameNoteDto n) => n.toJson())
              .toList(growable: false),
        if (gmOfflinePacks.isNotEmpty)
          'gm_offline_packs': gmOfflinePacks
              .map((GmOfflinePackDto k) => k.toJson())
              .toList(growable: false),
      };

  final List<FsrsCardStateDto> fsrsCards;
  final List<StudyTelemetryEventDto> telemetryEvents;
  final List<StudyNotebookNoteDto> studyNotes;
  final List<OpeningRepertoireDto> customRepertoires;
  final List<SavedPgnEntryDto> savedPgns;
  final StudioSettingsSnapshotDto settings;
  final List<GmGameProgressDto> gmGameProgress;
  final List<GmGameBookmarkDto> gmGameBookmarks;
  final List<GmGameNoteDto> gmGameNotes;
  final List<GmOfflinePackDto> gmOfflinePacks;
}

StudyTelemetryEventDto _telemetryFromJson(Map<String, dynamic> json) {
  return StudyTelemetryEventDto(
    eventId: json['event_id'] as String,
    phase: GamePhaseBucketDto.tryParse(json['phase'] as String?) ??
        GamePhaseBucketDto.middlegame,
    motif: json['motif'] as String,
    correct: json['correct'] as bool,
    severityWinLossPct:
        (json['severity_win_loss_pct'] as num?)?.toDouble() ?? 0.0,
    solveTimeMs: (json['solve_time_ms'] as num?)?.toInt() ?? 0,
    hintsUsed: (json['hints_used'] as num?)?.toInt() ?? 0,
    recordedDay: (json['recorded_day'] as num?)?.toInt() ?? 0,
  );
}

Map<String, dynamic> _noteToJson(StudyNotebookNoteDto n) => <String, dynamic>{
      'id': n.id,
      'title': n.title,
      'fen': n.fen,
      'tag': n.tag,
      'body': n.body,
      if (n.linePgn != null) 'line_pgn': n.linePgn,
    };

class StudioSyncBundleDto {
  const StudioSyncBundleDto({
    required this.schemaVersion,
    required this.bundleId,
    required this.deviceId,
    required this.exportedAtEpochMs,
    required this.checksumFnv1a64,
    required this.payload,
  });

  factory StudioSyncBundleDto.fromJson(Map<String, dynamic> json) {
    return StudioSyncBundleDto(
      schemaVersion: (json['schema_version'] as num).toInt(),
      bundleId: json['bundle_id'] as String,
      deviceId: json['device_id'] as String,
      exportedAtEpochMs: (json['exported_at_epoch_ms'] as num).toInt(),
      checksumFnv1a64: json['checksum_fnv1a64'] as String,
      payload: StudioSyncPayloadDto.fromJson(
        json['payload'] as Map<String, dynamic>,
      ),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'schema_version': schemaVersion,
        'bundle_id': bundleId,
        'device_id': deviceId,
        'exported_at_epoch_ms': exportedAtEpochMs,
        'checksum_fnv1a64': checksumFnv1a64,
        'payload': payload.toJson(),
      };

  final int schemaVersion;
  final String bundleId;
  final String deviceId;
  final int exportedAtEpochMs;
  final String checksumFnv1a64;
  final StudioSyncPayloadDto payload;
}

class SyncMergeReportDto {
  const SyncMergeReportDto({
    required this.totalCards,
    required this.totalEvents,
    required this.totalNotes,
    required this.totalRepertoires,
    required this.totalPgns,
    required this.conflictsResolved,
    required this.mergedBundle,
    required this.summary,
  });

  factory SyncMergeReportDto.fromJson(Map<String, dynamic> json) {
    return SyncMergeReportDto(
      totalCards: (json['total_cards'] as num).toInt(),
      totalEvents: (json['total_events'] as num).toInt(),
      totalNotes: (json['total_notes'] as num).toInt(),
      totalRepertoires: (json['total_repertoires'] as num).toInt(),
      totalPgns: (json['total_pgns'] as num).toInt(),
      conflictsResolved: (json['conflicts_resolved'] as num).toInt(),
      mergedBundle: StudioSyncBundleDto.fromJson(
        json['merged_bundle'] as Map<String, dynamic>,
      ),
      summary: json['summary'] as String,
    );
  }

  final int totalCards;
  final int totalEvents;
  final int totalNotes;
  final int totalRepertoires;
  final int totalPgns;
  final int conflictsResolved;
  final StudioSyncBundleDto mergedBundle;
  final String summary;
}
