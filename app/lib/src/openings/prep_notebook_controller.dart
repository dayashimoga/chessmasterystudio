import 'package:flutter/foundation.dart';

import '../bridge/studio_bridge.dart';
import '../state/game_session_controller.dart';
import 'prep_notebook_models.dart';

/// Coordinates Stage 9.3 Opponent PGN Preparation Studio, Ephemeral Deep
/// Calculation Verification, and Personal Study Notebook workflows.
class PrepNotebookController extends ChangeNotifier {
  PrepNotebookController({
    required this.bridge,
    this.sessionController,
  });

  final StudioBridge bridge;
  final GameSessionController? sessionController;

  bool _loading = false;
  bool _disposed = false;
  String? _errorMessage;
  String? _statusMessage;

  String _targetOpponent = 'Rival, Elena';
  String _samplePgn = '';
  OpponentPgnDossierDto? _dossier;
  DeepCalculationReportDto? _calculationReport;
  final List<StudyNotebookNoteDto> _notes = <StudyNotebookNoteDto>[];
  String _noteSearchQuery = '';
  int _noteSequence = 0;

  bool get isLoading => _loading;
  String? get errorMessage => _errorMessage;
  String? get statusMessage => _statusMessage;
  String get targetOpponent => _targetOpponent;
  String get samplePgn => _samplePgn;
  OpponentPgnDossierDto? get dossier => _dossier;
  DeepCalculationReportDto? get calculationReport => _calculationReport;
  List<StudyNotebookNoteDto> get notes => List<StudyNotebookNoteDto>.unmodifiable(_notes);
  String get noteSearchQuery => _noteSearchQuery;

  List<StudyNotebookNoteDto> get filteredNotes {
    final String needle = _noteSearchQuery.trim().toLowerCase();
    if (needle.isEmpty) {
      return List<StudyNotebookNoteDto>.unmodifiable(_notes);
    }
    return _notes
        .where(
          (StudyNotebookNoteDto note) =>
              note.title.toLowerCase().contains(needle) ||
              note.tag.toLowerCase().contains(needle) ||
              note.body.toLowerCase().contains(needle) ||
              (note.linePgn?.toLowerCase().contains(needle) ?? false),
        )
        .toList(growable: false);
  }

  Future<void> ensureSampleLoaded() async {
    if (_samplePgn.isNotEmpty) return;
    await loadSampleOpponentPgn(analyzeImmediately: true);
  }

  Future<String?> loadSampleOpponentPgn({
    bool analyzeImmediately = true,
  }) async {
    _loading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final String pgn = await bridge.getSampleOpponentPrepPgn();
      if (_disposed) return null;
      _samplePgn = pgn;
      _targetOpponent = 'Rival, Elena';
      _statusMessage = 'Loaded 3-game sample PGN bundle for Rival, Elena.';
      if (analyzeImmediately) {
        final OpponentPgnDossierDto parsed = await bridge.analyzeOpponentPgn(
          targetOpponent: _targetOpponent,
          multiPgn: _samplePgn,
        );
        if (_disposed) return null;
        _dossier = parsed;
      }
      return pgn;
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

  Future<OpponentPgnDossierDto?> analyzeOpponentPgn({
    required String targetOpponent,
    required String multiPgn,
  }) async {
    _loading = true;
    _errorMessage = null;
    _statusMessage = null;
    _targetOpponent = targetOpponent.trim();
    _samplePgn = multiPgn;
    notifyListeners();
    try {
      final OpponentPgnDossierDto parsed = await bridge.analyzeOpponentPgn(
        targetOpponent: _targetOpponent,
        multiPgn: multiPgn,
      );
      if (_disposed) return null;
      _dossier = parsed;
      _statusMessage =
          'Scouted ${parsed.totalGames} games for ${parsed.targetOpponent}.';
      return parsed;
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

  Future<void> loadPgnIntoSession(String pgn) async {
    final GameSessionController? ctrl = sessionController;
    if (ctrl == null) return;
    await ctrl.loadPgn(pgn);
    if (_disposed) return;
    _statusMessage = 'Loaded sample game into active session board.';
    notifyListeners();
  }

  Future<DeepCalculationReportDto?> verifyDeepCalculation({
    required String rootFen,
    required List<CalculationBranchInputDto> branches,
  }) async {
    _loading = true;
    _errorMessage = null;
    _statusMessage = null;
    notifyListeners();
    try {
      final DeepCalculationReportDto report = await bridge.verifyDeepCalculation(
        rootFen: rootFen,
        branches: branches,
      );
      if (_disposed) return null;
      _calculationReport = report;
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

  Future<StudyNotebookNoteDto?> saveValidatedNote({
    required String id,
    required String title,
    required String fen,
    required String tag,
    required String body,
    String? linePgn,
  }) async {
    _loading = true;
    _errorMessage = null;
    _statusMessage = null;
    notifyListeners();
    try {
      final String effectiveId = id.trim().isEmpty
          ? 'note_${++_noteSequence}'
          : id.trim();
      final StudyNotebookNoteDto verified = await bridge.validateStudyNote(
        id: effectiveId,
        title: title,
        fen: fen,
        tag: tag,
        body: body,
        linePgn: linePgn,
      );
      if (_disposed) return null;
      final int existingIdx = _notes.indexWhere(
        (StudyNotebookNoteDto n) => n.id == verified.id,
      );
      if (existingIdx >= 0) {
        _notes[existingIdx] = verified;
      } else {
        _notes.insert(0, verified);
      }
      _statusMessage = 'Saved verified note "${verified.title}".';
      return verified;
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

  void setNoteSearchQuery(String query) {
    _noteSearchQuery = query;
    notifyListeners();
  }

  void deleteNote(String id) {
    _notes.removeWhere((StudyNotebookNoteDto n) => n.id == id);
    notifyListeners();
  }

  Future<void> jumpBoardToNoteFen(StudyNotebookNoteDto note) async {
    final GameSessionController? ctrl = sessionController;
    if (ctrl == null) return;
    await ctrl.initialize(fen: note.fen);
    if (_disposed) return;
    _statusMessage = 'Loaded note "${note.title}" position onto board.';
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
