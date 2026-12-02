import 'package:flutter/foundation.dart';

import '../bridge/bridge_models.dart';
import '../bridge/studio_bridge.dart';
import '../state/game_session_controller.dart';
import 'master_games_models.dart';
import 'tablebase_http_native.dart'
    if (dart.library.js_interop) 'tablebase_http_web.dart' as tb_http;

typedef TablebaseHttpGet = Future<String> Function(Uri endpoint);

/// Coordinates Stage 9.2 Master Game Explorer, Annotated Classics stepping,
/// one-click loading into `GameSessionController`, and strictly honest
/// FIDE-proven / opt-in Syzygy Endgame Tablebase lookups.
class MasterGamesController extends ChangeNotifier {
  MasterGamesController({
    required this.bridge,
    this.sessionController,
    TablebaseHttpGet? customHttpGet,
  }) : _httpGet = customHttpGet ?? tb_http.fetchTablebaseJsonGet;

  final StudioBridge bridge;
  final GameSessionController? sessionController;
  final TablebaseHttpGet _httpGet;

  bool _loading = false;
  bool _probingTablebase = false;
  bool _disposed = false;
  bool _onlineSyzygyEnabled = false;
  String? _errorMessage;
  String _searchQuery = '';
  String? _selectedTheme;

  List<MasterGameEntryDto> _games = const <MasterGameEntryDto>[];
  int _selectedGameIndex = 0;
  int _stepIndex = 0;
  BoardSnapshotDto? _boardSnapshot;
  EndgameTablebaseReportDto? _tablebaseReport;

  bool get isLoading => _loading;
  bool get isProbingTablebase => _probingTablebase;
  bool get onlineSyzygyEnabled => _onlineSyzygyEnabled;
  String? get errorMessage => _errorMessage;
  String get searchQuery => _searchQuery;
  String? get selectedTheme => _selectedTheme;
  List<MasterGameEntryDto> get games => _games;
  int get selectedGameIndex => _selectedGameIndex;
  int get stepIndex => _stepIndex;
  BoardSnapshotDto? get boardSnapshot => _boardSnapshot;
  EndgameTablebaseReportDto? get tablebaseReport => _tablebaseReport;

  MasterGameEntryDto? get selectedGame {
    if (_games.isEmpty) return null;
    final int idx = _selectedGameIndex.clamp(0, _games.length - 1);
    return _games[idx];
  }

  MasterGameMoveStepDto? get currentStep {
    final MasterGameEntryDto? game = selectedGame;
    if (game == null || _stepIndex <= 0 || _stepIndex > game.moves.length) {
      return null;
    }
    return game.moves[_stepIndex - 1];
  }

  String? get currentFen {
    final MasterGameEntryDto? game = selectedGame;
    if (game == null) return sessionController?.snapshot?.fen;
    if (_stepIndex <= 0) return game.startFen;
    return game.moves[(_stepIndex - 1).clamp(0, game.moves.length - 1)].fenAfter;
  }

  bool get canStepPrevious => selectedGame != null && _stepIndex > 0;
  bool get canStepNext =>
      selectedGame != null && _stepIndex < selectedGame!.moves.length;

  Future<void> ensureLoaded({bool force = false}) async {
    if (_games.isNotEmpty && !force) return;
    await refreshArchive();
  }

  Future<void> refreshArchive({String? query, String? theme}) async {
    if (query != null) _searchQuery = query;
    _selectedTheme = theme;
    _loading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final List<MasterGameEntryDto> fetched = await bridge.listMasterGames(
        query: _searchQuery,
        theme: _selectedTheme,
      );
      if (_disposed) return;
      _games = fetched;
      _selectedGameIndex = 0;
      _stepIndex = 0;
      _tablebaseReport = null;
      await _syncBoardToStep();
    } catch (e) {
      if (_disposed) return;
      _errorMessage = e.toString();
    } finally {
      if (!_disposed) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> selectGame(int index) async {
    if (index < 0 || index >= _games.length) return;
    _selectedGameIndex = index;
    _stepIndex = 0;
    _tablebaseReport = null;
    await _syncBoardToStep();
    if (!_disposed) notifyListeners();
  }

  Future<void> jumpToStep(int step) async {
    final MasterGameEntryDto? game = selectedGame;
    if (game == null) return;
    _stepIndex = step.clamp(0, game.moves.length);
    _tablebaseReport = null;
    await _syncBoardToStep();
    if (!_disposed) notifyListeners();
  }

  Future<void> nextStep() async {
    if (!canStepNext) return;
    await jumpToStep(_stepIndex + 1);
  }

  Future<void> previousStep() async {
    if (!canStepPrevious) return;
    await jumpToStep(_stepIndex - 1);
  }

  void setOnlineSyzygyEnabled(bool enabled) {
    _onlineSyzygyEnabled = enabled;
    notifyListeners();
  }

  Future<bool> loadSelectedIntoStudioSession() async {
    final MasterGameEntryDto? game = selectedGame;
    final GameSessionController? ctrl = sessionController;
    if (game == null || ctrl == null) return false;
    try {
      await ctrl.loadPgn(game.pgn);
      return true;
    } catch (e) {
      if (!_disposed) {
        _errorMessage = e.toString();
        notifyListeners();
      }
      return false;
    }
  }

  /// Evaluates an endgame position with strict provenance:
  /// FIDE terminal proof -> optional online Syzygy JSON (if enabled & <= 7-man)
  /// -> honest `"tablebase_unavailable"` offline.
  Future<EndgameTablebaseReportDto?> probeTablebase({String? overrideFen}) async {
    final String? fen = overrideFen ?? currentFen;
    if (fen == null || fen.isEmpty) return null;
    _probingTablebase = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final EndgameTablebaseReportDto offlineReport =
          await bridge.inspectTablebasePosition(fen);
      if (_disposed) return null;

      if (!offlineReport.fideProvenTerminal &&
          offlineReport.eligible7ManSyzygy &&
          _onlineSyzygyEnabled) {
        final Uri endpoint = Uri.https(
          'tablebase.lichess.ovh',
          '/standard',
          <String, String>{'fen': offlineReport.fen},
        );
        try {
          final String raw = await _httpGet(endpoint);
          if (_disposed) return null;
          final EndgameTablebaseReportDto verified =
              await bridge.parseTablebaseResponse(
            fen: offlineReport.fen,
            rawJson: raw,
          );
          if (_disposed) return null;
          _tablebaseReport = verified;
          return verified;
        } catch (e) {
          if (_disposed) return null;
          _tablebaseReport = offlineReport;
          _errorMessage = 'Online Syzygy lookup failed: $e';
          return offlineReport;
        }
      }

      _tablebaseReport = offlineReport;
      return offlineReport;
    } catch (e) {
      if (_disposed) return null;
      _errorMessage = e.toString();
      return null;
    } finally {
      if (!_disposed) {
        _probingTablebase = false;
        notifyListeners();
      }
    }
  }

  Future<void> _syncBoardToStep() async {
    final String? fen = currentFen;
    if (fen == null) return;
    try {
      final BoardSnapshotDto snap = await bridge.validatePositionFen(fen);
      if (_disposed) return;
      _boardSnapshot = snap;
    } catch (e) {
      if (_disposed) return;
      _errorMessage = e.toString();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
