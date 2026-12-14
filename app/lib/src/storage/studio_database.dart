import 'dart:convert';
import 'dart:math' as math;

import 'package:drift/drift.dart';

import '../adaptive/adaptive_models.dart';
import '../curriculum/curriculum_models.dart';
import '../engine/engine_models.dart';
import '../onboarding/onboarding_models.dart';
import '../openings/master_games_models.dart';
import '../openings/prep_notebook_models.dart';
import '../openings/repertoire_models.dart';
import 'storage_executor_native.dart'
    if (dart.library.js_interop) 'storage_executor_web.dart' as platform_exec;
import 'storage_models.dart';
import 'storage_web_kv_stub.dart'
    if (dart.library.js_interop) 'storage_web_kv_web.dart' as web_kv;
import 'web_store_backend.dart';

/// Local-first SQLite (`drift`) database managing Chess Mastery Studio progress,
/// FSRS spaced-repetition cards, Mistake DNA telemetry, Study Notebook, Opening
/// Repertoires, PGN library, and persisted workspace preferences (`FR-09`).
class StudioDatabase extends GeneratedDatabase {
  StudioDatabase._(super.executor, {WebStoreBackend? webStore})
      : _webStore = webStore;

  final WebStoreBackend? _webStore;

  /// Opens the persistent platform SQLite (desktop/mobile) or browser `localStorage`
  /// store (`WebStoreBackend` when `sql.js` is absent on Web/PWA).
  factory StudioDatabase.openPersistent({String? customPath}) {
    final WebStoreBackend? ws =
        web_kv.prefersWebKvStore ? WebStoreBackend(persistent: true) : null;
    return StudioDatabase._(
      platform_exec.createPlatformExecutor(customPath: customPath),
      webStore: ws,
    );
  }

  /// Opens a direct single-isolate persistent SQLite file (safe in FakeAsync widget tests).
  factory StudioDatabase.openFile(String path) {
    final WebStoreBackend? ws =
        web_kv.prefersWebKvStore ? WebStoreBackend(persistent: true) : null;
    return StudioDatabase._(
      platform_exec.createPlatformExecutor(
        customPath: path,
        inBackground: false,
      ),
      webStore: ws,
    );
  }

  /// Opens an isolated volatile in-memory SQLite database (ideal for tests).
  factory StudioDatabase.inMemory() {
    final WebStoreBackend? ws =
        web_kv.prefersWebKvStore ? WebStoreBackend(persistent: false) : null;
    return StudioDatabase._(
      platform_exec.createPlatformExecutor(inMemory: true),
      webStore: ws,
    );
  }

  /// Opens a pure-Dart Web-compatible volatile store directly (for cross-platform tests).
  factory StudioDatabase.inMemoryWebStore() {
    return StudioDatabase._(
      platform_exec.createPlatformExecutor(inMemory: true),
      webStore: WebStoreBackend(persistent: false),
    );
  }

  @override
  int get schemaVersion => 2;

  @override
  Future<void> close() =>
      _webStore != null ? Future<void>.value() : super.close();

  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      const <TableInfo<Table, Object?>>[];

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await _ensureSchema();
          await _migrateV1ToV2();
        },
        onUpgrade: (Migrator m, int from, int to) async {
          await _ensureSchema();
          if (from < 2) {
            await _migrateV1ToV2();
          }
        },
        beforeOpen: (OpeningDetails details) async {
          await customStatement('PRAGMA foreign_keys = ON');
          await _ensureSchema();
          await _migrateV1ToV2();
        },
      );

  Future<bool> _hasTableColumn(String table, String column) async {
    final List<QueryRow> cols =
        await customSelect('PRAGMA table_info($table)').get();
    for (final QueryRow row in cols) {
      if (row.read<String>('name') == column) {
        return true;
      }
    }
    return false;
  }

  /// Non-destructive additive v1 -> v2 upgrade preserving all existing data.
  Future<void> _migrateV1ToV2() async {
    if (!await _hasTableColumn('study_notes', 'updated_at_epoch_ms')) {
      await customStatement(
        'ALTER TABLE study_notes ADD COLUMN updated_at_epoch_ms INTEGER NOT NULL DEFAULT 0',
      );
    }
    if (!await _hasTableColumn('custom_repertoires', 'updated_at_epoch_ms')) {
      await customStatement(
        'ALTER TABLE custom_repertoires ADD COLUMN updated_at_epoch_ms INTEGER NOT NULL DEFAULT 0',
      );
    }
    await customStatement('''
      CREATE TABLE IF NOT EXISTS video_export_presets (
        preset_key TEXT PRIMARY KEY,
        payload_json TEXT NOT NULL,
        updated_at_epoch_ms INTEGER NOT NULL
      )
    ''');
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_saved_pgns_updated ON saved_pgns(updated_at_epoch_ms)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_gm_progress_completed ON gm_game_progress(completed)',
    );
  }

  Future<void> _ensureSchema() async {
    await customStatement('''
      CREATE TABLE IF NOT EXISTS fsrs_cards (
        card_id TEXT PRIMARY KEY,
        topic_tag TEXT NOT NULL,
        stability REAL NOT NULL,
        difficulty REAL NOT NULL,
        reps INTEGER NOT NULL,
        lapses INTEGER NOT NULL,
        elapsed_days REAL NOT NULL,
        scheduled_days INTEGER NOT NULL,
        due_day INTEGER NOT NULL,
        last_review_day INTEGER NOT NULL,
        last_rating TEXT
      )
    ''');
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_fsrs_due_day ON fsrs_cards (due_day)',
    );

    await customStatement('''
      CREATE TABLE IF NOT EXISTS telemetry_events (
        event_id TEXT PRIMARY KEY,
        phase TEXT NOT NULL,
        motif TEXT NOT NULL,
        correct INTEGER NOT NULL,
        severity_win_loss_pct REAL NOT NULL,
        solve_time_ms INTEGER NOT NULL,
        hints_used INTEGER NOT NULL,
        recorded_day INTEGER NOT NULL
      )
    ''');
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_telemetry_motif ON telemetry_events (motif)',
    );

    await customStatement('''
      CREATE TABLE IF NOT EXISTS study_notes (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        fen TEXT NOT NULL,
        tag TEXT NOT NULL,
        body TEXT NOT NULL,
        line_pgn TEXT
      )
    ''');
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_notes_tag ON study_notes (tag)',
    );

    await customStatement('''
      CREATE TABLE IF NOT EXISTS custom_repertoires (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        side TEXT NOT NULL,
        root_id INTEGER NOT NULL,
        line_count INTEGER NOT NULL,
        transposition_count INTEGER NOT NULL,
        nodes_json TEXT NOT NULL
      )
    ''');

    await customStatement('''
      CREATE TABLE IF NOT EXISTS saved_pgns (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        white TEXT NOT NULL,
        black TEXT NOT NULL,
        result TEXT NOT NULL,
        pgn TEXT NOT NULL,
        updated_at_epoch_ms INTEGER NOT NULL
      )
    ''');

    await customStatement('''
      CREATE TABLE IF NOT EXISTS app_settings (
        settings_key TEXT PRIMARY KEY,
        payload_json TEXT NOT NULL,
        updated_at_epoch_ms INTEGER NOT NULL
      )
    ''');

    await customStatement('''
      CREATE TABLE IF NOT EXISTS gm_game_progress (
        game_id TEXT PRIMARY KEY,
        study_mode TEXT NOT NULL,
        last_ply INTEGER NOT NULL,
        completed INTEGER NOT NULL,
        prediction_attempts INTEGER NOT NULL,
        prediction_correct INTEGER NOT NULL,
        accuracy_pct REAL NOT NULL,
        updated_at_epoch_ms INTEGER NOT NULL
      )
    ''');

    await customStatement('''
      CREATE TABLE IF NOT EXISTS gm_game_bookmarks (
        bookmark_id TEXT PRIMARY KEY,
        game_id TEXT NOT NULL,
        ply INTEGER NOT NULL,
        fen TEXT NOT NULL,
        label TEXT NOT NULL,
        created_at_epoch_ms INTEGER NOT NULL
      )
    ''');
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_gm_bookmarks_game_ply ON gm_game_bookmarks(game_id, ply)',
    );

    await customStatement('''
      CREATE TABLE IF NOT EXISTS gm_game_notes (
        note_id TEXT PRIMARY KEY,
        game_id TEXT NOT NULL,
        ply INTEGER NOT NULL,
        fen TEXT NOT NULL,
        body TEXT NOT NULL,
        updated_at_epoch_ms INTEGER NOT NULL
      )
    ''');
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_gm_notes_game_ply ON gm_game_notes(game_id, ply)',
    );

    await customStatement('''
      CREATE TABLE IF NOT EXISTS gm_offline_packs (
        pack_id TEXT PRIMARY KEY,
        era TEXT NOT NULL,
        title TEXT NOT NULL,
        game_count INTEGER NOT NULL,
        downloaded INTEGER NOT NULL,
        bytes_size INTEGER NOT NULL,
        updated_at_epoch_ms INTEGER NOT NULL
      )
    ''');
  }

  /// Executes `PRAGMA integrity_check` and returns `"ok"` on healthy DBs.
  Future<String> verifyIntegrity() async {
    if (_webStore != null) return 'ok';
    try {
      final List<QueryRow> rows =
          await customSelect('PRAGMA integrity_check').get();
      if (rows.isEmpty) return 'unknown';
      return rows.first.read<String>('integrity_check');
    } catch (e) {
      return 'error: $e';
    }
  }

  Future<Map<String, int>> tableCounts() async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) return ws.tableCounts();
    Future<int> countTable(String name) async {
      final QueryRow row = await customSelect(
        'SELECT COUNT(*) AS cnt FROM $name',
      ).getSingle();
      return row.read<int>('cnt');
    }

    return <String, int>{
      'fsrs_cards': await countTable('fsrs_cards'),
      'telemetry_events': await countTable('telemetry_events'),
      'study_notes': await countTable('study_notes'),
      'custom_repertoires': await countTable('custom_repertoires'),
      'saved_pgns': await countTable('saved_pgns'),
      'app_settings': await countTable('app_settings'),
      'gm_game_progress': await countTable('gm_game_progress'),
      'gm_game_bookmarks': await countTable('gm_game_bookmarks'),
      'gm_game_notes': await countTable('gm_game_notes'),
      'gm_offline_packs': await countTable('gm_offline_packs'),
      'video_export_presets': await countTable('video_export_presets'),
    };
  }

  Future<List<FsrsCardStateDto>> loadFsrsCards() async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) {
      return ws.fsrsCards.values.toList(growable: false)
        ..sort((a, b) => a.cardId.compareTo(b.cardId));
    }
    final List<QueryRow> rows = await customSelect(
      'SELECT * FROM fsrs_cards ORDER BY card_id ASC',
    ).get();
    return rows
        .map(
          (QueryRow r) => FsrsCardStateDto(
            cardId: r.read<String>('card_id'),
            topicTag: r.read<String>('topic_tag'),
            stability: r.read<double>('stability'),
            difficulty: r.read<double>('difficulty'),
            reps: r.read<int>('reps'),
            lapses: r.read<int>('lapses'),
            elapsedDays: r.read<double>('elapsed_days'),
            scheduledDays: r.read<int>('scheduled_days'),
            dueDay: r.read<int>('due_day'),
            lastReviewDay: r.read<int>('last_review_day'),
            lastRating: FsrsRatingDto.tryParse(r.readNullable<String>('last_rating')),
          ),
        )
        .toList(growable: false);
  }

  Future<void> upsertFsrsCard(FsrsCardStateDto card) async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) {
      ws.fsrsCards[card.cardId] = card;
      ws.persist();
      return;
    }
    await customInsert(
      '''
      INSERT INTO fsrs_cards (
        card_id, topic_tag, stability, difficulty, reps, lapses,
        elapsed_days, scheduled_days, due_day, last_review_day, last_rating
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(card_id) DO UPDATE SET
        topic_tag = excluded.topic_tag,
        stability = excluded.stability,
        difficulty = excluded.difficulty,
        reps = excluded.reps,
        lapses = excluded.lapses,
        elapsed_days = excluded.elapsed_days,
        scheduled_days = excluded.scheduled_days,
        due_day = excluded.due_day,
        last_review_day = excluded.last_review_day,
        last_rating = excluded.last_rating
      ''',
      variables: <Variable<Object>>[
        Variable.withString(card.cardId),
        Variable.withString(card.topicTag),
        Variable.withReal(card.stability),
        Variable.withReal(card.difficulty),
        Variable.withInt(card.reps),
        Variable.withInt(card.lapses),
        Variable.withReal(card.elapsedDays),
        Variable.withInt(card.scheduledDays),
        Variable.withInt(card.dueDay),
        Variable.withInt(card.lastReviewDay),
        if (card.lastRating != null)
          Variable.withString(card.lastRating!.wireValue)
        else
          const Variable<String>(null),
      ],
    );
  }

  Future<List<StudyTelemetryEventDto>> loadTelemetryEvents() async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) {
      return ws.telemetryEvents.values.toList(growable: false)
        ..sort((a, b) => a.eventId.compareTo(b.eventId));
    }
    final List<QueryRow> rows = await customSelect(
      'SELECT * FROM telemetry_events ORDER BY event_id ASC',
    ).get();
    return rows
        .map(
          (QueryRow r) => StudyTelemetryEventDto(
            eventId: r.read<String>('event_id'),
            phase: GamePhaseBucketDto.tryParse(r.read<String>('phase')) ??
                GamePhaseBucketDto.middlegame,
            motif: r.read<String>('motif'),
            correct: r.read<int>('correct') != 0,
            severityWinLossPct: r.read<double>('severity_win_loss_pct'),
            solveTimeMs: r.read<int>('solve_time_ms'),
            hintsUsed: r.read<int>('hints_used'),
            recordedDay: r.read<int>('recorded_day'),
          ),
        )
        .toList(growable: false);
  }

  Future<void> upsertTelemetryEvent(StudyTelemetryEventDto ev) async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) {
      ws.telemetryEvents[ev.eventId] = ev;
      ws.persist();
      return;
    }
    await customInsert(
      '''
      INSERT INTO telemetry_events (
        event_id, phase, motif, correct, severity_win_loss_pct,
        solve_time_ms, hints_used, recorded_day
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(event_id) DO UPDATE SET
        phase = excluded.phase,
        motif = excluded.motif,
        correct = excluded.correct,
        severity_win_loss_pct = excluded.severity_win_loss_pct,
        solve_time_ms = excluded.solve_time_ms,
        hints_used = excluded.hints_used,
        recorded_day = excluded.recorded_day
      ''',
      variables: <Variable<Object>>[
        Variable.withString(ev.eventId),
        Variable.withString(ev.phase.wireValue),
        Variable.withString(ev.motif),
        Variable.withInt(ev.correct ? 1 : 0),
        Variable.withReal(ev.severityWinLossPct),
        Variable.withInt(ev.solveTimeMs),
        Variable.withInt(ev.hintsUsed),
        Variable.withInt(ev.recordedDay),
      ],
    );
  }

  Future<List<StudyNotebookNoteDto>> loadStudyNotes() async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) {
      return ws.studyNotes.values.toList(growable: false)
        ..sort((a, b) => a.id.compareTo(b.id));
    }
    final List<QueryRow> rows = await customSelect(
      'SELECT * FROM study_notes ORDER BY id ASC',
    ).get();
    return rows
        .map(
          (QueryRow r) => StudyNotebookNoteDto(
            id: r.read<String>('id'),
            title: r.read<String>('title'),
            fen: r.read<String>('fen'),
            tag: r.read<String>('tag'),
            body: r.read<String>('body'),
            linePgn: r.readNullable<String>('line_pgn'),
          ),
        )
        .toList(growable: false);
  }

  Future<void> upsertStudyNote(StudyNotebookNoteDto note) async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) {
      ws.studyNotes[note.id] = note;
      ws.persist();
      return;
    }
    await customInsert(
      '''
      INSERT INTO study_notes (id, title, fen, tag, body, line_pgn)
      VALUES (?, ?, ?, ?, ?, ?)
      ON CONFLICT(id) DO UPDATE SET
        title = excluded.title,
        fen = excluded.fen,
        tag = excluded.tag,
        body = excluded.body,
        line_pgn = excluded.line_pgn
      ''',
      variables: <Variable<Object>>[
        Variable.withString(note.id),
        Variable.withString(note.title),
        Variable.withString(note.fen),
        Variable.withString(note.tag),
        Variable.withString(note.body),
        if (note.linePgn != null)
          Variable.withString(note.linePgn!)
        else
          const Variable<String>(null),
      ],
    );
  }

  Future<void> deleteStudyNote(String id) async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) {
      ws.studyNotes.remove(id);
      ws.persist();
      return;
    }
    await customStatement(
      'DELETE FROM study_notes WHERE id = ?',
      <Object?>[id],
    );
  }

  Future<List<OpeningRepertoireDto>> loadCustomRepertoires() async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) {
      return ws.customRepertoires.values.toList(growable: false)
        ..sort((a, b) => a.id.compareTo(b.id));
    }
    final List<QueryRow> rows = await customSelect(
      'SELECT * FROM custom_repertoires ORDER BY id ASC',
    ).get();
    return rows.map((QueryRow r) {
      final List<dynamic> decodedNodes =
          jsonDecode(r.read<String>('nodes_json')) as List<dynamic>;
      return OpeningRepertoireDto(
        id: r.read<String>('id'),
        name: r.read<String>('name'),
        side: RepertoireSideDto.fromWire(r.read<String>('side')),
        rootId: r.read<int>('root_id'),
        nodes: decodedNodes
            .map(
              (dynamic e) =>
                  RepertoireMoveNodeDto.fromJson(e as Map<String, dynamic>),
            )
            .toList(growable: false),
        lineCount: r.read<int>('line_count'),
        transpositionCount: r.read<int>('transposition_count'),
      );
    }).toList(growable: false);
  }

  Future<void> upsertCustomRepertoire(OpeningRepertoireDto rep) async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) {
      ws.customRepertoires[rep.id] = rep;
      ws.persist();
      return;
    }
    final String nodesJson = jsonEncode(
      rep.nodes
          .map((RepertoireMoveNodeDto n) => n.toJson())
          .toList(growable: false),
    );
    await customInsert(
      '''
      INSERT INTO custom_repertoires (
        id, name, side, root_id, line_count, transposition_count, nodes_json
      ) VALUES (?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(id) DO UPDATE SET
        name = excluded.name,
        side = excluded.side,
        root_id = excluded.root_id,
        line_count = excluded.line_count,
        transposition_count = excluded.transposition_count,
        nodes_json = excluded.nodes_json
      ''',
      variables: <Variable<Object>>[
        Variable.withString(rep.id),
        Variable.withString(rep.name),
        Variable.withString(rep.side.wireName),
        Variable.withInt(rep.rootId),
        Variable.withInt(rep.lineCount),
        Variable.withInt(rep.transpositionCount),
        Variable.withString(nodesJson),
      ],
    );
  }

  Future<List<SavedPgnEntryDto>> loadSavedPgns() async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) {
      return ws.savedPgns.values.toList(growable: false)
        ..sort((a, b) => b.updatedAtEpochMs.compareTo(a.updatedAtEpochMs));
    }
    final List<QueryRow> rows = await customSelect(
      'SELECT * FROM saved_pgns ORDER BY updated_at_epoch_ms DESC, id ASC',
    ).get();
    return rows
        .map(
          (QueryRow r) => SavedPgnEntryDto(
            id: r.read<String>('id'),
            title: r.read<String>('title'),
            white: r.read<String>('white'),
            black: r.read<String>('black'),
            result: r.read<String>('result'),
            pgn: r.read<String>('pgn'),
            updatedAtEpochMs: r.read<int>('updated_at_epoch_ms'),
          ),
        )
        .toList(growable: false);
  }

  Future<void> upsertSavedPgn(SavedPgnEntryDto pgn) async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) {
      ws.savedPgns[pgn.id] = pgn;
      ws.persist();
      return;
    }
    await customInsert(
      '''
      INSERT INTO saved_pgns (id, title, white, black, result, pgn, updated_at_epoch_ms)
      VALUES (?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(id) DO UPDATE SET
        title = excluded.title,
        white = excluded.white,
        black = excluded.black,
        result = excluded.result,
        pgn = excluded.pgn,
        updated_at_epoch_ms = excluded.updated_at_epoch_ms
      ''',
      variables: <Variable<Object>>[
        Variable.withString(pgn.id),
        Variable.withString(pgn.title),
        Variable.withString(pgn.white),
        Variable.withString(pgn.black),
        Variable.withString(pgn.result),
        Variable.withString(pgn.pgn),
        Variable.withInt(pgn.updatedAtEpochMs),
      ],
    );
  }

  Future<StudioSettingsSnapshotDto> loadSettings() async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) return ws.settings;
    final List<QueryRow> rows = await customSelect(
      'SELECT payload_json FROM app_settings WHERE settings_key = ?',
      variables: <Variable<Object>>[Variable.withString('default')],
    ).get();
    if (rows.isEmpty) {
      return const StudioSettingsSnapshotDto();
    }
    final Map<String, dynamic> decoded =
        jsonDecode(rows.first.read<String>('payload_json'))
            as Map<String, dynamic>;
    return StudioSettingsSnapshotDto.fromJson(decoded);
  }

  Future<void> saveSettings(StudioSettingsSnapshotDto settings) async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) {
      ws.settings = settings;
      ws.persist();
      return;
    }
    await customInsert(
      '''
      INSERT INTO app_settings (settings_key, payload_json, updated_at_epoch_ms)
      VALUES (?, ?, ?)
      ON CONFLICT(settings_key) DO UPDATE SET
        payload_json = excluded.payload_json,
        updated_at_epoch_ms = excluded.updated_at_epoch_ms
      ''',
      variables: <Variable<Object>>[
        Variable.withString('default'),
        Variable.withString(jsonEncode(settings.toJson())),
        Variable.withInt(settings.updatedAtEpochMs),
      ],
    );
  }

  Future<Map<String, dynamic>?> _readSettingsPayload(String key) async {
    final List<QueryRow> rows = await customSelect(
      'SELECT payload_json FROM app_settings WHERE settings_key = ?',
      variables: <Variable<Object>>[Variable.withString(key)],
    ).get();
    if (rows.isEmpty) return null;
    try {
      final Object? decoded = jsonDecode(rows.first.read<String>('payload_json'));
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeSettingsPayload(
    String key,
    Map<String, dynamic> payload, [
    int? updatedAtEpochMs,
  ]) async {
    await customInsert(
      '''
      INSERT INTO app_settings (settings_key, payload_json, updated_at_epoch_ms)
      VALUES (?, ?, ?)
      ON CONFLICT(settings_key) DO UPDATE SET
        payload_json = excluded.payload_json,
        updated_at_epoch_ms = excluded.updated_at_epoch_ms
      ''',
      variables: <Variable<Object>>[
        Variable.withString(key),
        Variable.withString(jsonEncode(payload)),
        Variable.withInt(
          updatedAtEpochMs ?? DateTime.now().millisecondsSinceEpoch,
        ),
      ],
    );
  }

  Future<int?> loadAdaptiveDay() async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) return ws.adaptiveDay;
    final Map<String, dynamic>? payload = await _readSettingsPayload('adaptive_state');
    final Object? raw = payload?['current_day'];
    return raw is num ? raw.toInt() : null;
  }

  Future<void> saveAdaptiveDay(int day) async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) {
      ws.adaptiveDay = day;
      ws.persist();
      return;
    }
    await _writeSettingsPayload(
      'adaptive_state',
      <String, dynamic>{'current_day': day},
    );
  }

  Future<List<String>> loadCompletedModuleIds() async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) return List<String>.unmodifiable(ws.completedModuleIds);
    final Map<String, dynamic>? payload =
        await _readSettingsPayload('completed_modules');
    final Object? raw = payload?['module_ids'];
    if (raw is! List<dynamic>) return const <String>[];
    return raw.whereType<String>().toList(growable: false);
  }

  Future<void> saveCompletedModuleIds(List<String> moduleIds) async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) {
      ws.completedModuleIds = moduleIds.toList(growable: true);
      ws.persist();
      return;
    }
    await _writeSettingsPayload(
      'completed_modules',
      <String, dynamic>{'module_ids': moduleIds},
    );
  }

  Future<List<MasteryCertificateDto>> loadMasteryCertificates() async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) {
      return List<MasteryCertificateDto>.unmodifiable(ws.masteryCertificates);
    }
    final Map<String, dynamic>? payload =
        await _readSettingsPayload('mastery_certificates');
    final Object? raw = payload?['certificates'];
    if (raw is! List<dynamic>) return const <MasteryCertificateDto>[];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(MasteryCertificateDto.fromJson)
        .toList(growable: false);
  }

  Future<void> saveMasteryCertificates(
    List<MasteryCertificateDto> certificates,
  ) async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) {
      ws.masteryCertificates = certificates.toList(growable: true);
      ws.persist();
      return;
    }
    await _writeSettingsPayload(
      'mastery_certificates',
      <String, dynamic>{
        'certificates': certificates.map((c) => c.toJson()).toList(),
      },
    );
  }

  Future<EngineConfigDto> loadEngineConfig() async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) return ws.engineConfig;
    final Map<String, dynamic>? decoded =
        await _readSettingsPayload('engine_config');
    if (decoded == null) {
      return const EngineConfigDto();
    }
    try {
      return EngineConfigDto.fromJson(decoded);
    } catch (_) {
      return const EngineConfigDto();
    }
  }

  Future<void> saveEngineConfig(EngineConfigDto config) async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) {
      ws.engineConfig = config;
      ws.persist();
      return;
    }
    await _writeSettingsPayload(
      'engine_config',
      config.toJson(),
      config.updatedAtEpochMs,
    );
  }

  Future<OnboardingStateDto> loadOnboardingState() async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) return ws.onboarding;
    final Map<String, dynamic>? decoded =
        await _readSettingsPayload('onboarding_state');
    if (decoded == null) {
      return const OnboardingStateDto();
    }
    try {
      return OnboardingStateDto.fromJson(decoded);
    } catch (_) {
      return const OnboardingStateDto();
    }
  }

  Future<void> saveOnboardingState(OnboardingStateDto state) async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) {
      ws.onboarding = state;
      ws.persist();
      return;
    }
    await _writeSettingsPayload(
      'onboarding_state',
      state.toJson(),
      state.updatedAtEpochMs,
    );
  }

  Future<List<Map<String, dynamic>>> loadCustomAdaptiveCatalog() async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) {
      return List<Map<String, dynamic>>.unmodifiable(ws.customAdaptiveCatalog);
    }
    final Map<String, dynamic>? payload =
        await _readSettingsPayload('adaptive_custom_catalog');
    final Object? raw = payload?['cards'];
    if (raw is! List<dynamic>) return const <Map<String, dynamic>>[];
    return raw.whereType<Map<String, dynamic>>().toList(growable: false);
  }

  Future<void> saveCustomAdaptiveCatalog(List<Map<String, dynamic>> cards) async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) {
      ws.customAdaptiveCatalog = cards.toList(growable: true);
      ws.persist();
      return;
    }
    await _writeSettingsPayload(
      'adaptive_custom_catalog',
      <String, dynamic>{'cards': cards},
    );
  }

  Future<VideoSettingsSnapshotDto> loadVideoSettings() async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) return ws.videoSettings;
    final List<QueryRow> rows = await customSelect(
      'SELECT payload_json FROM video_export_presets WHERE preset_key = ?',
      variables: <Variable<Object>>[Variable.withString('default')],
    ).get();
    if (rows.isEmpty) {
      return const VideoSettingsSnapshotDto();
    }
    try {
      final Object? decoded = jsonDecode(rows.first.read<String>('payload_json'));
      if (decoded is Map<String, dynamic>) {
        return VideoSettingsSnapshotDto.fromJson(decoded);
      }
      return const VideoSettingsSnapshotDto();
    } catch (_) {
      return const VideoSettingsSnapshotDto();
    }
  }

  Future<void> saveVideoSettings(VideoSettingsSnapshotDto settings) async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) {
      ws.videoSettings = settings;
      ws.persist();
      return;
    }
    await customInsert(
      '''
      INSERT INTO video_export_presets (preset_key, payload_json, updated_at_epoch_ms)
      VALUES (?, ?, ?)
      ON CONFLICT(preset_key) DO UPDATE SET
        payload_json = excluded.payload_json,
        updated_at_epoch_ms = excluded.updated_at_epoch_ms
      ''',
      variables: <Variable<Object>>[
        Variable.withString('default'),
        Variable.withString(jsonEncode(settings.toJson())),
        Variable.withInt(settings.updatedAtEpochMs),
      ],
    );
  }

  Future<StudioSyncPayloadDto> loadFullPayload() async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) return ws.loadFullPayload();
    final StudioSettingsSnapshotDto baseSettings = await loadSettings();
    final OnboardingStateDto onboarding = await loadOnboardingState();
    final List<QueryRow> videoRows = await customSelect(
      'SELECT payload_json, updated_at_epoch_ms FROM video_export_presets WHERE preset_key = ?',
      variables: <Variable<Object>>[Variable.withString('default')],
    ).get();
    final String? videoJson = videoRows.isNotEmpty
        ? videoRows.first.read<String>('payload_json')
        : baseSettings.videoDefaultsJson;
    final int videoUpdatedAtEpochMs = videoRows.isNotEmpty
        ? videoRows.first.read<int>('updated_at_epoch_ms')
        : 0;
    final int effectiveSettingsUpdatedAt = math.max(
      baseSettings.updatedAtEpochMs,
      math.max(onboarding.updatedAtEpochMs, videoUpdatedAtEpochMs),
    );
    final bool preferOnboardingRow = onboarding.completed ||
        onboarding.updatedAtEpochMs >= baseSettings.updatedAtEpochMs;

    final StudioSettingsSnapshotDto enrichedSettings = StudioSettingsSnapshotDto(
      appThemeMode: baseSettings.appThemeMode,
      themePreset: baseSettings.themePreset,
      customThemeJson: baseSettings.customThemeJson,
      pieceStyle: baseSettings.pieceStyle,
      coordinateMode: baseSettings.coordinateMode,
      animationSpeed: baseSettings.animationSpeed,
      visualClarityMode: baseSettings.visualClarityMode,
      soundEnabled: baseSettings.soundEnabled,
      blindfoldHidePieces: baseSettings.blindfoldHidePieces,
      syncEndpointUrl: baseSettings.syncEndpointUrl,
      onboardingCompleted: onboarding.completed || baseSettings.onboardingCompleted,
      onboardingSkillLevel: preferOnboardingRow
          ? onboarding.skillLevel.wireName
          : baseSettings.onboardingSkillLevel,
      videoDefaultsJson: videoJson,
      updatedAtEpochMs: effectiveSettingsUpdatedAt,
    );

    return StudioSyncPayloadDto(
      fsrsCards: await loadFsrsCards(),
      telemetryEvents: await loadTelemetryEvents(),
      studyNotes: await loadStudyNotes(),
      customRepertoires: await loadCustomRepertoires(),
      savedPgns: await loadSavedPgns(),
      settings: enrichedSettings,
      gmGameProgress: await loadGmGameProgressAll(),
      gmGameBookmarks: await loadGmGameBookmarks(),
      gmGameNotes: await loadGmGameNotes(),
      gmOfflinePacks: await loadGmOfflinePacks(),
    );
  }

  /// Replaces local SQLite state atomically inside a Drift transaction.
  Future<void> replaceFullPayload(StudioSyncPayloadDto payload) async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) {
      ws.replaceFullPayload(payload);
      return;
    }
    await transaction(() async {
      await customStatement('DELETE FROM fsrs_cards');
      await customStatement('DELETE FROM telemetry_events');
      await customStatement('DELETE FROM study_notes');
      await customStatement('DELETE FROM custom_repertoires');
      await customStatement('DELETE FROM saved_pgns');
      await customStatement('DELETE FROM gm_game_progress');
      await customStatement('DELETE FROM gm_game_bookmarks');
      await customStatement('DELETE FROM gm_game_notes');
      await customStatement('DELETE FROM gm_offline_packs');
      await customStatement('DELETE FROM video_export_presets');

      for (final FsrsCardStateDto c in payload.fsrsCards) {
        await upsertFsrsCard(c);
      }
      for (final StudyTelemetryEventDto e in payload.telemetryEvents) {
        await upsertTelemetryEvent(e);
      }
      for (final StudyNotebookNoteDto n in payload.studyNotes) {
        await upsertStudyNote(n);
      }
      for (final OpeningRepertoireDto r in payload.customRepertoires) {
        await upsertCustomRepertoire(r);
      }
      for (final SavedPgnEntryDto p in payload.savedPgns) {
        await upsertSavedPgn(p);
      }
      for (final GmGameProgressDto g in payload.gmGameProgress) {
        await upsertGmGameProgress(g);
      }
      for (final GmGameBookmarkDto b in payload.gmGameBookmarks) {
        await upsertGmGameBookmark(b);
      }
      for (final GmGameNoteDto n in payload.gmGameNotes) {
        await upsertGmGameNote(n);
      }
      for (final GmOfflinePackDto k in payload.gmOfflinePacks) {
        await upsertGmOfflinePack(k);
      }
      await saveSettings(payload.settings);
      await saveOnboardingState(
        OnboardingStateDto(
          completed: payload.settings.onboardingCompleted,
          skillLevel: OnboardingSkillLevel.fromWire(
            payload.settings.onboardingSkillLevel,
          ),
          updatedAtEpochMs: payload.settings.updatedAtEpochMs,
        ),
      );
      if (payload.settings.videoDefaultsJson != null &&
          payload.settings.videoDefaultsJson!.trim().isNotEmpty) {
        try {
          final Object? decoded =
              jsonDecode(payload.settings.videoDefaultsJson!);
          if (decoded is Map<String, dynamic>) {
            await saveVideoSettings(VideoSettingsSnapshotDto.fromJson(decoded));
          }
        } catch (_) {}
      }
    });
  }

  Future<void> clearAllUserData() async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) {
      ws.clearAll();
      return;
    }
    await transaction(() async {
      await customStatement('DELETE FROM fsrs_cards');
      await customStatement('DELETE FROM telemetry_events');
      await customStatement('DELETE FROM study_notes');
      await customStatement('DELETE FROM custom_repertoires');
      await customStatement('DELETE FROM saved_pgns');
      await customStatement('DELETE FROM app_settings');
      await customStatement('DELETE FROM gm_game_progress');
      await customStatement('DELETE FROM gm_game_bookmarks');
      await customStatement('DELETE FROM gm_game_notes');
      await customStatement('DELETE FROM gm_offline_packs');
      await customStatement('DELETE FROM video_export_presets');
    });
  }

  // ── Subphase 7.1.1 GM Studio Study State CRUD ───────────────────────────

  Future<List<GmGameProgressDto>> loadGmGameProgressAll() async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) {
      return ws.gmProgress.values.toList(growable: false)
        ..sort((a, b) => b.updatedAtEpochMs.compareTo(a.updatedAtEpochMs));
    }
    final List<QueryRow> rows = await customSelect(
      'SELECT * FROM gm_game_progress ORDER BY updated_at_epoch_ms DESC',
    ).get();
    return rows.map(_gmProgressFromRow).toList(growable: false);
  }

  Future<GmGameProgressDto?> loadGmGameProgress(String gameId) async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) return ws.gmProgress[gameId];
    final List<QueryRow> rows = await customSelect(
      'SELECT * FROM gm_game_progress WHERE game_id = ? LIMIT 1',
      variables: <Variable<Object>>[Variable.withString(gameId)],
    ).get();
    if (rows.isEmpty) return null;
    return _gmProgressFromRow(rows.first);
  }

  Future<void> upsertGmGameProgress(GmGameProgressDto entry) async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) {
      ws.gmProgress[entry.gameId] = entry;
      ws.persist();
      return;
    }
    await customStatement(
      '''
      INSERT INTO gm_game_progress (
        game_id, study_mode, last_ply, completed, prediction_attempts,
        prediction_correct, accuracy_pct, updated_at_epoch_ms
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(game_id) DO UPDATE SET
        study_mode = excluded.study_mode,
        last_ply = excluded.last_ply,
        completed = excluded.completed,
        prediction_attempts = excluded.prediction_attempts,
        prediction_correct = excluded.prediction_correct,
        accuracy_pct = excluded.accuracy_pct,
        updated_at_epoch_ms = excluded.updated_at_epoch_ms
      ''',
      <Object?>[
        entry.gameId,
        entry.studyMode,
        entry.lastPly,
        entry.completed ? 1 : 0,
        entry.predictionAttempts,
        entry.predictionCorrect,
        entry.accuracyPct,
        entry.updatedAtEpochMs,
      ],
    );
  }

  GmGameProgressDto _gmProgressFromRow(QueryRow r) {
    return GmGameProgressDto(
      gameId: r.read<String>('game_id'),
      studyMode: r.read<String>('study_mode'),
      lastPly: r.read<int>('last_ply'),
      completed: r.read<int>('completed') != 0,
      predictionAttempts: r.read<int>('prediction_attempts'),
      predictionCorrect: r.read<int>('prediction_correct'),
      accuracyPct: r.read<double>('accuracy_pct'),
      updatedAtEpochMs: r.read<int>('updated_at_epoch_ms'),
    );
  }

  Future<List<GmGameBookmarkDto>> loadGmGameBookmarks({String? gameId}) async {
    final WebStoreBackend? ws = _webStore;
    final bool filtered = gameId != null && gameId.trim().isNotEmpty;
    if (ws != null) {
      final Iterable<GmGameBookmarkDto> list = filtered
          ? ws.gmBookmarks.values.where((b) => b.gameId == gameId)
          : ws.gmBookmarks.values;
      final List<GmGameBookmarkDto> sorted = list.toList(growable: false);
      sorted.sort((a, b) => filtered
          ? (a.ply != b.ply
              ? a.ply.compareTo(b.ply)
              : b.createdAtEpochMs.compareTo(a.createdAtEpochMs))
          : b.createdAtEpochMs.compareTo(a.createdAtEpochMs));
      return sorted;
    }
    final List<QueryRow> rows = filtered
        ? await customSelect(
            'SELECT * FROM gm_game_bookmarks WHERE game_id = ? ORDER BY ply ASC, created_at_epoch_ms DESC',
            variables: <Variable<Object>>[Variable.withString(gameId)],
          ).get()
        : await customSelect(
            'SELECT * FROM gm_game_bookmarks ORDER BY created_at_epoch_ms DESC',
          ).get();
    return rows
        .map(
          (QueryRow r) => GmGameBookmarkDto(
            bookmarkId: r.read<String>('bookmark_id'),
            gameId: r.read<String>('game_id'),
            ply: r.read<int>('ply'),
            fen: r.read<String>('fen'),
            label: r.read<String>('label'),
            createdAtEpochMs: r.read<int>('created_at_epoch_ms'),
          ),
        )
        .toList(growable: false);
  }

  Future<void> upsertGmGameBookmark(GmGameBookmarkDto entry) async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) {
      ws.gmBookmarks[entry.bookmarkId] = entry;
      ws.persist();
      return;
    }
    await customStatement(
      '''
      INSERT INTO gm_game_bookmarks (
        bookmark_id, game_id, ply, fen, label, created_at_epoch_ms
      ) VALUES (?, ?, ?, ?, ?, ?)
      ON CONFLICT(bookmark_id) DO UPDATE SET
        game_id = excluded.game_id,
        ply = excluded.ply,
        fen = excluded.fen,
        label = excluded.label,
        created_at_epoch_ms = excluded.created_at_epoch_ms
      ''',
      <Object?>[
        entry.bookmarkId,
        entry.gameId,
        entry.ply,
        entry.fen,
        entry.label,
        entry.createdAtEpochMs,
      ],
    );
  }

  Future<void> deleteGmGameBookmark(String bookmarkId) async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) {
      ws.gmBookmarks.remove(bookmarkId);
      ws.persist();
      return;
    }
    await customStatement(
      'DELETE FROM gm_game_bookmarks WHERE bookmark_id = ?',
      <Object?>[bookmarkId],
    );
  }

  Future<List<GmGameNoteDto>> loadGmGameNotes({String? gameId}) async {
    final WebStoreBackend? ws = _webStore;
    final bool filtered = gameId != null && gameId.trim().isNotEmpty;
    if (ws != null) {
      final Iterable<GmGameNoteDto> list = filtered
          ? ws.gmNotes.values.where((n) => n.gameId == gameId)
          : ws.gmNotes.values;
      final List<GmGameNoteDto> sorted = list.toList(growable: false);
      sorted.sort((a, b) => filtered
          ? (a.ply != b.ply
              ? a.ply.compareTo(b.ply)
              : b.updatedAtEpochMs.compareTo(a.updatedAtEpochMs))
          : b.updatedAtEpochMs.compareTo(a.updatedAtEpochMs));
      return sorted;
    }
    final List<QueryRow> rows = filtered
        ? await customSelect(
            'SELECT * FROM gm_game_notes WHERE game_id = ? ORDER BY ply ASC, updated_at_epoch_ms DESC',
            variables: <Variable<Object>>[Variable.withString(gameId)],
          ).get()
        : await customSelect(
            'SELECT * FROM gm_game_notes ORDER BY updated_at_epoch_ms DESC',
          ).get();
    return rows
        .map(
          (QueryRow r) => GmGameNoteDto(
            noteId: r.read<String>('note_id'),
            gameId: r.read<String>('game_id'),
            ply: r.read<int>('ply'),
            fen: r.read<String>('fen'),
            body: r.read<String>('body'),
            updatedAtEpochMs: r.read<int>('updated_at_epoch_ms'),
          ),
        )
        .toList(growable: false);
  }

  Future<void> upsertGmGameNote(GmGameNoteDto entry) async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) {
      ws.gmNotes[entry.noteId] = entry;
      ws.persist();
      return;
    }
    await customStatement(
      '''
      INSERT INTO gm_game_notes (
        note_id, game_id, ply, fen, body, updated_at_epoch_ms
      ) VALUES (?, ?, ?, ?, ?, ?)
      ON CONFLICT(note_id) DO UPDATE SET
        game_id = excluded.game_id,
        ply = excluded.ply,
        fen = excluded.fen,
        body = excluded.body,
        updated_at_epoch_ms = excluded.updated_at_epoch_ms
      ''',
      <Object?>[
        entry.noteId,
        entry.gameId,
        entry.ply,
        entry.fen,
        entry.body,
        entry.updatedAtEpochMs,
      ],
    );
  }

  Future<void> deleteGmGameNote(String noteId) async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) {
      ws.gmNotes.remove(noteId);
      ws.persist();
      return;
    }
    await customStatement(
      'DELETE FROM gm_game_notes WHERE note_id = ?',
      <Object?>[noteId],
    );
  }

  Future<List<GmOfflinePackDto>> loadGmOfflinePacks() async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) {
      return ws.gmOfflinePacks.values.toList(growable: false)
        ..sort((a, b) => a.packId.compareTo(b.packId));
    }
    final List<QueryRow> rows = await customSelect(
      'SELECT * FROM gm_offline_packs ORDER BY pack_id ASC',
    ).get();
    return rows
        .map(
          (QueryRow r) => GmOfflinePackDto(
            packId: r.read<String>('pack_id'),
            era: MasterGameEraDto.fromWire(r.read<String>('era')),
            title: r.read<String>('title'),
            gameCount: r.read<int>('game_count'),
            downloaded: r.read<int>('downloaded') != 0,
            bytesSize: r.read<int>('bytes_size'),
            updatedAtEpochMs: r.read<int>('updated_at_epoch_ms'),
          ),
        )
        .toList(growable: false);
  }

  Future<void> upsertGmOfflinePack(GmOfflinePackDto entry) async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) {
      ws.gmOfflinePacks[entry.packId] = entry;
      ws.persist();
      return;
    }
    await customStatement(
      '''
      INSERT INTO gm_offline_packs (
        pack_id, era, title, game_count, downloaded, bytes_size, updated_at_epoch_ms
      ) VALUES (?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(pack_id) DO UPDATE SET
        era = excluded.era,
        title = excluded.title,
        game_count = excluded.game_count,
        downloaded = excluded.downloaded,
        bytes_size = excluded.bytes_size,
        updated_at_epoch_ms = excluded.updated_at_epoch_ms
      ''',
      <Object?>[
        entry.packId,
        entry.era.wireName,
        entry.title,
        entry.gameCount,
        entry.downloaded ? 1 : 0,
        entry.bytesSize,
        entry.updatedAtEpochMs,
      ],
    );
  }

  Future<void> deleteGmOfflinePack(String packId) async {
    final WebStoreBackend? ws = _webStore;
    if (ws != null) {
      ws.gmOfflinePacks.remove(packId);
      ws.persist();
      return;
    }
    await customStatement(
      'DELETE FROM gm_offline_packs WHERE pack_id = ?',
      <Object?>[packId],
    );
  }
}
