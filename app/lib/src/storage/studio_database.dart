import 'dart:convert';

import 'package:drift/drift.dart';

import '../adaptive/adaptive_models.dart';
import '../openings/prep_notebook_models.dart';
import '../openings/repertoire_models.dart';
import 'storage_executor_native.dart'
    if (dart.library.js_interop) 'storage_executor_web.dart' as platform_exec;
import 'storage_models.dart';

/// Local-first SQLite (`drift`) database managing Chess Mastery Studio progress,
/// FSRS spaced-repetition cards, Mistake DNA telemetry, Study Notebook, Opening
/// Repertoires, PGN library, and persisted workspace preferences (`FR-09`).
class StudioDatabase extends GeneratedDatabase {
  StudioDatabase._(super.executor);

  /// Opens the persistent platform SQLite (desktop/mobile) or IndexedDB-backed
  /// WebDatabase (browser/PWA).
  factory StudioDatabase.openPersistent({String? customPath}) {
    return StudioDatabase._(
      platform_exec.createPlatformExecutor(customPath: customPath),
    );
  }

  /// Opens an isolated volatile in-memory SQLite database (ideal for tests).
  factory StudioDatabase.inMemory() {
    return StudioDatabase._(
      platform_exec.createPlatformExecutor(inMemory: true),
    );
  }

  @override
  int get schemaVersion => 1;

  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      const <TableInfo<Table, Object?>>[];

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await _ensureSchema();
        },
        onUpgrade: (Migrator m, int from, int to) async {
          await _ensureSchema();
        },
        beforeOpen: (OpeningDetails details) async {
          await customStatement('PRAGMA foreign_keys = ON');
          await _ensureSchema();
        },
      );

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
  }

  /// Executes `PRAGMA integrity_check` and returns `"ok"` on healthy DBs.
  Future<String> verifyIntegrity() async {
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
    };
  }

  Future<List<FsrsCardStateDto>> loadFsrsCards() async {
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
    await customStatement(
      'DELETE FROM study_notes WHERE id = ?',
      <Object?>[id],
    );
  }

  Future<List<OpeningRepertoireDto>> loadCustomRepertoires() async {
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

  Future<StudioSyncPayloadDto> loadFullPayload() async {
    return StudioSyncPayloadDto(
      fsrsCards: await loadFsrsCards(),
      telemetryEvents: await loadTelemetryEvents(),
      studyNotes: await loadStudyNotes(),
      customRepertoires: await loadCustomRepertoires(),
      savedPgns: await loadSavedPgns(),
      settings: await loadSettings(),
    );
  }

  /// Replaces local SQLite state atomically inside a Drift transaction.
  Future<void> replaceFullPayload(StudioSyncPayloadDto payload) async {
    await transaction(() async {
      await customStatement('DELETE FROM fsrs_cards');
      await customStatement('DELETE FROM telemetry_events');
      await customStatement('DELETE FROM study_notes');
      await customStatement('DELETE FROM custom_repertoires');
      await customStatement('DELETE FROM saved_pgns');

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
      await saveSettings(payload.settings);
    });
  }

  Future<void> clearAllUserData() async {
    await transaction(() async {
      await customStatement('DELETE FROM fsrs_cards');
      await customStatement('DELETE FROM telemetry_events');
      await customStatement('DELETE FROM study_notes');
      await customStatement('DELETE FROM custom_repertoires');
      await customStatement('DELETE FROM saved_pgns');
      await customStatement('DELETE FROM app_settings');
    });
  }
}
