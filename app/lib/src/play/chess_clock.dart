import 'dart:async';

import 'package:flutter/foundation.dart';

import '../bridge/bridge_models.dart';
import 'play_models.dart';

/// Deterministic game clock supporting Bullet, Blitz, Rapid, Classical, Untimed,
/// increment-per-move, manual `advanceBy(Duration)` stepping for tests, and
/// authoritative time-flag detection.
class ChessClockController extends ChangeNotifier {
  ChessClockController({TimeControlPresetDto preset = TimeControlPresetDto.untimed}) {
    configure(preset);
  }

  TimeControlPresetDto _preset = TimeControlPresetDto.untimed;
  int _whiteRemainingMs = 0;
  int _blackRemainingMs = 0;
  ChessColorDto? _activeTurn;
  ChessColorDto? _flaggedColor;
  Timer? _ticker;
  DateTime? _lastTickAt;
  bool _disposed = false;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  TimeControlPresetDto get preset => _preset;
  bool get isTimed => _preset.isTimed;
  int get whiteRemainingMs => _whiteRemainingMs;
  int get blackRemainingMs => _blackRemainingMs;
  ChessColorDto? get activeTurn => _activeTurn;
  ChessColorDto? get flaggedColor => _flaggedColor;
  bool get isRunning => _activeTurn != null && _flaggedColor == null && isTimed;
  bool get isPaused => isTimed && _activeTurn == null && _flaggedColor == null;

  void configure(TimeControlPresetDto preset) {
    stop();
    _preset = preset;
    final int base = preset.initialTimeMs ?? 0;
    _whiteRemainingMs = base;
    _blackRemainingMs = base;
    _flaggedColor = null;
    _safeNotify();
  }

  void startForTurn(ChessColorDto turn) {
    if (!isTimed || _flaggedColor != null) return;
    _activeTurn = turn;
    _lastTickAt = DateTime.now();
    _ticker?.cancel();
    _ticker = Timer.periodic(
      const Duration(milliseconds: 100),
      (_) => _onPeriodicTick(),
    );
    _safeNotify();
  }

  void onMoveCommitted(ChessColorDto sideWhoMoved) {
    if (!isTimed || _flaggedColor != null) return;
    final int inc = _preset.incrementMs;
    if (sideWhoMoved == ChessColorDto.white) {
      _whiteRemainingMs += inc;
      startForTurn(ChessColorDto.black);
    } else {
      _blackRemainingMs += inc;
      startForTurn(ChessColorDto.white);
    }
  }

  void _onPeriodicTick() {
    final DateTime now = DateTime.now();
    final DateTime prev = _lastTickAt ?? now;
    _lastTickAt = now;
    advanceBy(now.difference(prev));
  }

  /// Advances active running clock explicitly (deterministic helper for tests & ticker).
  void advanceBy(Duration elapsed) {
    if (!isTimed || _activeTurn == null || _flaggedColor != null) return;
    final int deltaMs = elapsed.inMilliseconds;
    if (deltaMs <= 0) return;

    if (_activeTurn == ChessColorDto.white) {
      _whiteRemainingMs = (_whiteRemainingMs - deltaMs).clamp(0, 1 << 30);
      if (_whiteRemainingMs == 0) {
        _flaggedColor = ChessColorDto.white;
        stop(notify: false);
      }
    } else {
      _blackRemainingMs = (_blackRemainingMs - deltaMs).clamp(0, 1 << 30);
      if (_blackRemainingMs == 0) {
        _flaggedColor = ChessColorDto.black;
        stop(notify: false);
      }
    }
    _safeNotify();
  }

  void pause({bool notify = true}) => stop(notify: notify);

  void stop({bool notify = true}) {
    _ticker?.cancel();
    _ticker = null;
    _activeTurn = null;
    _lastTickAt = null;
    if (notify) {
      _safeNotify();
    }
  }

  static String formatMs(int ms) {
    if (ms <= 0) return '0:00';
    if (ms < 10000) {
      final double sec = ms / 1000.0;
      return sec.toStringAsFixed(1);
    }
    final int totalSeconds = (ms / 1000).ceil();
    final int minutes = totalSeconds ~/ 60;
    final int seconds = totalSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker?.cancel();
    _ticker = null;
    super.dispose();
  }
}
