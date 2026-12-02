/// Subphase 11.1 Local-First SQLite (`drift`), Backup/Export & Optional
/// Self-Hostable Sync DTOs matching `crates/study_core/src/storage.rs`.
library;

import '../adaptive/adaptive_models.dart';
import '../openings/prep_notebook_models.dart';
import '../openings/repertoire_models.dart';

class StudioSettingsSnapshotDto {
  const StudioSettingsSnapshotDto({
    this.themePreset = 'classic',
    this.pieceStyle = 'classicStaunton',
    this.coordinateMode = 'insideCorners',
    this.animationSpeed = 'normal',
    this.visualClarityMode = false,
    this.soundEnabled = true,
    this.blindfoldHidePieces = false,
    this.syncEndpointUrl,
    this.updatedAtEpochMs = 0,
  });

  factory StudioSettingsSnapshotDto.fromJson(Map<String, dynamic> json) {
    return StudioSettingsSnapshotDto(
      themePreset: json['theme_preset'] as String? ?? 'classic',
      pieceStyle: json['piece_style'] as String? ?? 'classicStaunton',
      coordinateMode: json['coordinate_mode'] as String? ?? 'insideCorners',
      animationSpeed: json['animation_speed'] as String? ?? 'normal',
      visualClarityMode: json['visual_clarity_mode'] as bool? ?? false,
      soundEnabled: json['sound_enabled'] as bool? ?? true,
      blindfoldHidePieces: json['blindfold_hide_pieces'] as bool? ?? false,
      syncEndpointUrl: json['sync_endpoint_url'] as String?,
      updatedAtEpochMs: (json['updated_at_epoch_ms'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'theme_preset': themePreset,
        'piece_style': pieceStyle,
        'coordinate_mode': coordinateMode,
        'animation_speed': animationSpeed,
        'visual_clarity_mode': visualClarityMode,
        'sound_enabled': soundEnabled,
        'blindfold_hide_pieces': blindfoldHidePieces,
        if (syncEndpointUrl != null) 'sync_endpoint_url': syncEndpointUrl,
        'updated_at_epoch_ms': updatedAtEpochMs,
      };

  final String themePreset;
  final String pieceStyle;
  final String coordinateMode;
  final String animationSpeed;
  final bool visualClarityMode;
  final bool soundEnabled;
  final bool blindfoldHidePieces;
  final String? syncEndpointUrl;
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
      };

  final List<FsrsCardStateDto> fsrsCards;
  final List<StudyTelemetryEventDto> telemetryEvents;
  final List<StudyNotebookNoteDto> studyNotes;
  final List<OpeningRepertoireDto> customRepertoires;
  final List<SavedPgnEntryDto> savedPgns;
  final StudioSettingsSnapshotDto settings;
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
