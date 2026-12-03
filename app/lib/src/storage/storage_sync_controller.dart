import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../bridge/studio_bridge.dart';
import 'storage_models.dart';
import 'studio_database.dart';
import 'sync_http_native.dart'
    if (dart.library.js_interop) 'sync_http_web.dart' as sync_http;

typedef SyncHttpPost = Future<String> Function(Uri endpoint, String jsonBody);

/// Coordinates Stage 11.1 Local-First SQLite (`drift`) persistence, checksummed
/// Backup Export/Import via Rust `study_core::storage`, and optional
/// self-hostable HTTP synchronization (`FR-09`).
class StorageSyncController extends ChangeNotifier {
  StorageSyncController({
    required this.bridge,
    StudioDatabase? database,
    SyncHttpPost? customSyncPost,
  })  : _database = database ?? StudioDatabase.openPersistent(),
        _ownsDatabase = database == null,
        _syncPost = customSyncPost ?? sync_http.postSelfHostedSyncBundle;

  final StudioBridge bridge;
  final StudioDatabase _database;
  final bool _ownsDatabase;
  final SyncHttpPost _syncPost;

  bool _loading = false;
  bool _disposed = false;
  String? _errorMessage;
  String? _statusMessage;
  String _integrityStatus = 'unchecked';
  Map<String, int> _tableCounts = const <String, int>{};
  StudioSettingsSnapshotDto _settings = const StudioSettingsSnapshotDto();
  String? _lastExportedBundleJson;
  StudioSyncBundleDto? _lastExportedBundle;

  StudioDatabase get database => _database;
  bool get isLoading => _loading;
  String? get errorMessage => _errorMessage;
  String? get statusMessage => _statusMessage;
  String get integrityStatus => _integrityStatus;
  Map<String, int> get tableCounts => _tableCounts;
  StudioSettingsSnapshotDto get settings => _settings;
  String? get lastExportedBundleJson => _lastExportedBundleJson;
  StudioSyncBundleDto? get lastExportedBundle => _lastExportedBundle;

  Future<void> refreshDiagnostics() async {
    _loading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final String integrity = await _database.verifyIntegrity();
      final Map<String, int> counts = await _database.tableCounts();
      final StudioSettingsSnapshotDto loadedSettings =
          await _database.loadSettings();
      if (_disposed) return;
      _integrityStatus = integrity;
      _tableCounts = counts;
      _settings = loadedSettings;
      _statusMessage = 'SQLite integrity: $integrity';
    } catch (e) {
      if (_disposed) return;
      _errorMessage = '$e';
    } finally {
      if (!_disposed) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  /// Persists updated settings cleanly to SQLite.
  Future<void> saveSettings(StudioSettingsSnapshotDto updated) async {
    _loading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _database.saveSettings(updated);
      if (_disposed) return;
      _settings = updated;
      _tableCounts = await _database.tableCounts();
      _statusMessage = 'Saved workspace preferences offline.';
    } catch (e) {
      if (_disposed) return;
      _errorMessage = '$e';
    } finally {
      if (!_disposed) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  /// Exports local SQLite state into a Rust-verified, checksummed backup JSON.
  Future<String?> exportBackupBundle({
    String deviceId = 'local_studio',
  }) async {
    _loading = true;
    _errorMessage = null;
    _statusMessage = null;
    notifyListeners();
    try {
      final int nowMs = DateTime.now().millisecondsSinceEpoch;
      final StudioSyncPayloadDto payload = await _database.loadFullPayload();
      final StudioSyncBundleDto bundle = await bridge.exportSyncBundle(
        bundleId: 'backup_$nowMs',
        deviceId: deviceId,
        exportedAtEpochMs: nowMs,
        payload: payload,
      );
      if (_disposed) return null;
      final String encoded = const JsonEncoder.withIndent('  ').convert(
        bundle.toJson(),
      );
      _lastExportedBundle = bundle;
      _lastExportedBundleJson = encoded;
      _tableCounts = await _database.tableCounts();
      _statusMessage =
          'Exported checksummed backup (${bundle.checksumFnv1a64}).';
      return encoded;
    } catch (e) {
      if (_disposed) return null;
      _errorMessage = '$e';
      return null;
    } finally {
      if (!_disposed) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  /// Verifies incoming backup checksum & chess integrity via Rust, merges
  /// conflict-safely, and atomically commits merged state into SQLite.
  Future<SyncMergeReportDto?> importAndMergeBackup(
    String incomingBundleJson, {
    String deviceId = 'local_studio',
  }) async {
    _loading = true;
    _errorMessage = null;
    _statusMessage = null;
    notifyListeners();
    try {
      final int nowMs = DateTime.now().millisecondsSinceEpoch;
      final StudioSyncPayloadDto localPayload =
          await _database.loadFullPayload();
      final SyncMergeReportDto report = await bridge.verifyAndMergeSyncBundle(
        localPayload: localPayload,
        incomingBundleJson: incomingBundleJson,
        mergeBundleId: 'merge_$nowMs',
        mergeDeviceId: deviceId,
        mergedAtEpochMs: nowMs,
      );
      await _database.replaceFullPayload(report.mergedBundle.payload);
      if (_disposed) return null;
      _settings = report.mergedBundle.payload.settings;
      _tableCounts = await _database.tableCounts();
      _integrityStatus = await _database.verifyIntegrity();
      _lastExportedBundle = report.mergedBundle;
      _lastExportedBundleJson = const JsonEncoder.withIndent('  ').convert(
        report.mergedBundle.toJson(),
      );
      _statusMessage = report.summary;
      return report;
    } catch (e) {
      if (_disposed) return null;
      _errorMessage = '$e';
      return null;
    } finally {
      if (!_disposed) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  /// Executes optional manual self-hosted sync: exports verified local bundle,
  /// POSTs to configured endpoint, verifies + merges remote response, and saves.
  Future<SyncMergeReportDto?> syncWithSelfHostedEndpoint({
    required String rawEndpointUrl,
    String deviceId = 'local_studio',
  }) async {
    _loading = true;
    _errorMessage = null;
    _statusMessage = null;
    notifyListeners();
    try {
      final Uri? uri = Uri.tryParse(rawEndpointUrl.trim());
      if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
        throw const FormatException('Enter a valid https:// or localhost URL.');
      }
      final int nowMs = DateTime.now().millisecondsSinceEpoch;
      final StudioSyncPayloadDto currentPayload =
          await _database.loadFullPayload();
      final StudioSyncPayloadDto payloadWithUrl = StudioSyncPayloadDto(
        fsrsCards: currentPayload.fsrsCards,
        telemetryEvents: currentPayload.telemetryEvents,
        studyNotes: currentPayload.studyNotes,
        customRepertoires: currentPayload.customRepertoires,
        savedPgns: currentPayload.savedPgns,
        settings: StudioSettingsSnapshotDto(
          appThemeMode: currentPayload.settings.appThemeMode,
          themePreset: currentPayload.settings.themePreset,
          customThemeJson: currentPayload.settings.customThemeJson,
          pieceStyle: currentPayload.settings.pieceStyle,
          coordinateMode: currentPayload.settings.coordinateMode,
          animationSpeed: currentPayload.settings.animationSpeed,
          visualClarityMode: currentPayload.settings.visualClarityMode,
          soundEnabled: currentPayload.settings.soundEnabled,
          blindfoldHidePieces: currentPayload.settings.blindfoldHidePieces,
          syncEndpointUrl: uri.toString(),
          updatedAtEpochMs: nowMs,
        ),
      );
      final StudioSyncBundleDto outgoing = await bridge.exportSyncBundle(
        bundleId: 'sync_out_$nowMs',
        deviceId: deviceId,
        exportedAtEpochMs: nowMs,
        payload: payloadWithUrl,
      );
      final String remoteResponseJson = await _syncPost(
        uri,
        jsonEncode(outgoing.toJson()),
      );
      final SyncMergeReportDto merged = await bridge.verifyAndMergeSyncBundle(
        localPayload: payloadWithUrl,
        incomingBundleJson: remoteResponseJson,
        mergeBundleId: 'sync_in_$nowMs',
        mergeDeviceId: deviceId,
        mergedAtEpochMs: nowMs,
      );
      await _database.replaceFullPayload(merged.mergedBundle.payload);
      if (_disposed) return null;
      _settings = merged.mergedBundle.payload.settings;
      _tableCounts = await _database.tableCounts();
      _integrityStatus = await _database.verifyIntegrity();
      _statusMessage = merged.summary;
      return merged;
    } catch (e) {
      if (_disposed) return null;
      _errorMessage = '$e';
      return null;
    } finally {
      if (!_disposed) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> clearLocalDatabase() async {
    _loading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _database.clearAllUserData();
      if (_disposed) return;
      _settings = const StudioSettingsSnapshotDto();
      _tableCounts = await _database.tableCounts();
      _lastExportedBundle = null;
      _lastExportedBundleJson = null;
      _statusMessage = 'Cleared local SQLite study storage.';
    } catch (e) {
      if (_disposed) return;
      _errorMessage = '$e';
    } finally {
      if (!_disposed) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    if (_ownsDatabase) {
      _database.close();
    }
    super.dispose();
  }
}
