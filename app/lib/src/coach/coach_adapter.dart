/// Pluggable Coach Adapter contract, default Rust-backed Offline Explainer,
/// and runtime registry (`ARCHITECTURE.md` §2 & §5).
library;

import 'package:flutter/foundation.dart';

import '../bridge/studio_bridge.dart';
import '../engine/engine_controller.dart';
import '../engine/engine_models.dart';
import 'coach_models.dart';

/// Pluggable coach backend contract (offline rule/engine-grounded or future BYO/LLM).
abstract interface class CoachAdapter {
  String get providerId;
  String get displayName;

  Future<CoachExplanationDto> explainPosition({
    required String fen,
    String? engineName,
    List<GroundedPvSummaryDto> pvLines = const <GroundedPvSummaryDto>[],
    String? focusQuestion,
    CoachPersonaDto persona = CoachPersonaDto.beginner,
  });
}

/// Default zero-network explainer backed authoritatively by `analysis_core` via [StudioBridge].
class OfflineEngineGroundedCoach implements CoachAdapter {
  const OfflineEngineGroundedCoach({required StudioBridge bridge})
      : _bridge = bridge;

  final StudioBridge _bridge;

  @override
  String get providerId => 'offline_engine_grounded';

  @override
  String get displayName => 'Offline Coach (Grounded)';

  @override
  Future<CoachExplanationDto> explainPosition({
    required String fen,
    String? engineName,
    List<GroundedPvSummaryDto> pvLines = const <GroundedPvSummaryDto>[],
    String? focusQuestion,
    CoachPersonaDto persona = CoachPersonaDto.beginner,
  }) {
    return _bridge.explainPosition(
      fen: fen,
      engineName: engineName,
      pvLines: pvLines,
      focusQuestion: focusQuestion,
      persona: persona,
    );
  }
}

/// Extracts ONLY genuine UCI principal variations from [EngineController] — never fabricated.
List<GroundedPvSummaryDto> extractGenuinePvLines(
  EngineController controller, {
  int? stateEpoch,
}) {
  if (!controller.isAvailable) {
    return const <GroundedPvSummaryDto>[];
  }
  final EngineEvaluationDto? evalDto = controller.latestEvaluation;
  if (evalDto == null || evalDto.lines.isEmpty) {
    return const <GroundedPvSummaryDto>[];
  }
  if (stateEpoch != null && evalDto.stateEpoch != stateEpoch) {
    return const <GroundedPvSummaryDto>[];
  }
  return evalDto.lines
      .map(
        (PvLineDto line) => GroundedPvSummaryDto.fromEnginePv(
          line,
          depth: evalDto.depth,
          nodes: evalDto.nodes,
          timeMs: evalDto.timeMs,
        ),
      )
      .toList(growable: false);
}

/// Runtime registry allowing adapters to be registered and switched without UI changes.
class CoachAdapterRegistry extends ChangeNotifier {
  CoachAdapterRegistry({
    required List<CoachAdapter> adapters,
    String? initialAdapterId,
  }) : assert(adapters.isNotEmpty, 'CoachAdapterRegistry needs >= 1 adapter') {
    for (final CoachAdapter adapter in adapters) {
      _adapters[adapter.providerId] = adapter;
    }
    _activeAdapterId =
        (initialAdapterId != null && _adapters.containsKey(initialAdapterId))
            ? initialAdapterId
            : adapters.first.providerId;
  }

  final Map<String, CoachAdapter> _adapters = <String, CoachAdapter>{};
  late String _activeAdapterId;

  List<CoachAdapter> get adapters =>
      List<CoachAdapter>.unmodifiable(_adapters.values);

  CoachAdapter get activeAdapter => _adapters[_activeAdapterId]!;

  String get activeAdapterId => _activeAdapterId;

  void register(CoachAdapter adapter, {bool activate = false}) {
    _adapters[adapter.providerId] = adapter;
    if (activate) {
      _activeAdapterId = adapter.providerId;
    }
    notifyListeners();
  }

  void selectAdapter(String providerId) {
    if (_adapters.containsKey(providerId) && _activeAdapterId != providerId) {
      _activeAdapterId = providerId;
      notifyListeners();
    }
  }

  void unregister(String providerId) {
    if (!_adapters.containsKey(providerId) || _adapters.length <= 1) {
      return;
    }
    _adapters.remove(providerId);
    if (_activeAdapterId == providerId) {
      _activeAdapterId = _adapters.keys.first;
    }
    notifyListeners();
  }
}
