/// Optional opt-in LLM Coach Adapter strictly grounded over `analysis_core`
/// + genuine UCI PVs (`REQUIREMENTS.md` FR-06, `SECURITY.md`).
library;

import 'dart:convert';

import '../bridge/studio_bridge.dart';
import 'coach_adapter.dart';
import 'coach_models.dart';
import 'llm_transport_native.dart'
    if (dart.library.js_interop) 'llm_transport_web.dart' as platform_http;

typedef LlmJsonTransport = Future<String> Function(
  Uri endpoint,
  Map<String, String> headers,
  String jsonBody,
);

/// Opt-in configuration for BYO OpenAI-compatible or local Ollama endpoint.
///
/// Secrets remain strictly in memory for the current session; zero keys are
/// committed or hardcoded (`SECURITY.md`).
class LlmEndpointConfig {
  const LlmEndpointConfig({
    this.enabled = false,
    this.endpointUrl = 'http://127.0.0.1:11434/v1/chat/completions',
    this.model = 'gpt-4o-mini',
    this.apiKey = '',
  });

  final bool enabled;
  final String endpointUrl;
  final String model;
  final String apiKey;

  Uri validateEndpointUri() {
    final String trimmed = endpointUrl.trim();
    final Uri? uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      throw const FormatException('Invalid LLM endpoint URL.');
    }
    final bool isHttps = uri.scheme == 'https';
    final bool isLoopbackHttp = uri.scheme == 'http' &&
        (uri.host == 'localhost' ||
            uri.host == '127.0.0.1' ||
            uri.host == '::1');
    if (!isHttps && !isLoopbackHttp) {
      throw const FormatException(
        'LLM endpoint must use HTTPS (or http://localhost / http://127.0.0.1 for local models).',
      );
    }
    return uri;
  }

  LlmEndpointConfig copyWith({
    bool? enabled,
    String? endpointUrl,
    String? model,
    String? apiKey,
  }) {
    return LlmEndpointConfig(
      enabled: enabled ?? this.enabled,
      endpointUrl: endpointUrl ?? this.endpointUrl,
      model: model ?? this.model,
      apiKey: apiKey ?? this.apiKey,
    );
  }
}

/// Optional LLM Coach Adapter consuming ONLY verified Rust `GroundedCoachFactSheet`
/// and genuine UCI PV bundles — never alters chess legality or invents evals.
class OptionalLlmCoachAdapter implements CoachAdapter {
  OptionalLlmCoachAdapter({
    required StudioBridge bridge,
    required LlmEndpointConfig config,
    LlmJsonTransport? transport,
  })  : _bridge = bridge,
        _config = config,
        _transport = transport ?? platform_http.postLlmJson;

  final StudioBridge _bridge;
  final LlmEndpointConfig _config;
  final LlmJsonTransport _transport;

  static final RegExp _squareRegex = RegExp(r'^[a-h][1-8]$');

  @override
  String get providerId => 'optional_llm_coach';

  @override
  String get displayName =>
      'BYO LLM (${_config.model.trim().isEmpty ? "Endpoint" : _config.model.trim()})';

  LlmEndpointConfig get config => _config;

  @override
  Future<CoachExplanationDto> explainPosition({
    required String fen,
    String? engineName,
    List<GroundedPvSummaryDto> pvLines = const <GroundedPvSummaryDto>[],
    String? focusQuestion,
    CoachPersonaDto persona = CoachPersonaDto.beginner,
  }) async {
    if (!_config.enabled) {
      throw StateError('Optional LLM adapter is currently disabled.');
    }
    final Uri uri = _config.validateEndpointUri();
    final String model = _config.model.trim();
    if (model.isEmpty) {
      throw const FormatException('LLM model name must not be empty.');
    }

    // Step 1: Obtain authoritative Rust baseline & sanitized prompt payload.
    final CoachExplanationDto base = await _bridge.explainPosition(
      fen: fen,
      engineName: engineName,
      pvLines: pvLines,
      focusQuestion: focusQuestion,
      persona: persona,
    );
    final GroundedLlmPromptDto prompt = await _bridge.buildLlmCoachPrompt(
      fen: fen,
      engineName: engineName,
      pvLines: pvLines,
      focusQuestion: focusQuestion,
      persona: persona,
    );

    final Map<String, String> headers = <String, String>{};
    final String trimmedKey = _config.apiKey.trim();
    if (trimmedKey.isNotEmpty) {
      headers['Authorization'] = 'Bearer $trimmedKey';
    }

    final String requestBody = jsonEncode(<String, dynamic>{
      'model': model,
      'temperature': 0.2,
      'messages': <Map<String, String>>[
        <String, String>{'role': 'system', 'content': prompt.systemPrompt},
        <String, String>{'role': 'user', 'content': prompt.userPromptJson},
      ],
    });

    final String rawResponse = await _transport(uri, headers, requestBody);
    final _ParsedLlmContent parsed = _parseResponsePayload(rawResponse);

    final List<String> safeSquares = parsed.highlightedSquares
        .where(_squareRegex.hasMatch)
        .toList(growable: false);

    return CoachExplanationDto(
      providerId: providerId,
      providerKind: CoachProviderKindDto.customExternalAdapter,
      // Strictly preserve Rust's engine_grounded vs structural_facts_only honesty!
      provenanceTag: base.provenanceTag,
      summary: parsed.summary.isNotEmpty ? parsed.summary : base.summary,
      keyTakeaways: parsed.keyTakeaways.isNotEmpty
          ? parsed.keyTakeaways
          : base.keyTakeaways,
      tacticalAlerts: base.tacticalAlerts,
      positionalFactors: base.positionalFactors,
      engineNotes: <String>[
        'LLM narration grounded strictly in Rust fact sheet (${base.provenanceTag}) via model "$model".',
        ...base.engineNotes,
      ],
      highlightedSquares:
          safeSquares.isNotEmpty ? safeSquares : base.highlightedSquares,
      factSheet: base.factSheet,
      persona: persona,
      visualArrows: base.visualArrows,
    );
  }

  static _ParsedLlmContent _parseResponsePayload(String rawResponse) {
    final dynamic decoded = jsonDecode(rawResponse);
    String content = rawResponse;
    if (decoded is Map<String, dynamic>) {
      if (decoded['choices'] is List &&
          (decoded['choices'] as List<dynamic>).isNotEmpty) {
        final dynamic firstChoice =
            (decoded['choices'] as List<dynamic>).first;
        if (firstChoice is Map<String, dynamic> &&
            firstChoice['message'] is Map<String, dynamic>) {
          final Map<String, dynamic> msg =
              firstChoice['message'] as Map<String, dynamic>;
          content = (msg['content'] as String? ?? '').trim();
        }
      } else if (decoded.containsKey('summary')) {
        return _ParsedLlmContent.fromMap(decoded);
      }
    }

    // Strip optional ```json ... ``` markdown fences around structured output.
    String cleaned = content.trim();
    if (cleaned.startsWith('```')) {
      final int firstNewline = cleaned.indexOf('\n');
      if (firstNewline != -1) {
        cleaned = cleaned.substring(firstNewline + 1);
      }
      if (cleaned.endsWith('```')) {
        cleaned = cleaned.substring(0, cleaned.length - 3).trim();
      }
    }

    try {
      final dynamic inner = jsonDecode(cleaned);
      if (inner is Map<String, dynamic>) {
        return _ParsedLlmContent.fromMap(inner);
      }
    } catch (_) {
      // Plain-text fallback preserves full grounded summary safely.
    }

    return _ParsedLlmContent(
      summary: cleaned,
      keyTakeaways: const <String>[],
      highlightedSquares: const <String>[],
    );
  }
}

class _ParsedLlmContent {
  const _ParsedLlmContent({
    required this.summary,
    required this.keyTakeaways,
    required this.highlightedSquares,
  });

  factory _ParsedLlmContent.fromMap(Map<String, dynamic> map) {
    return _ParsedLlmContent(
      summary: (map['summary'] as String? ?? '').trim(),
      keyTakeaways: (map['key_takeaways'] as List<dynamic>? ?? const <dynamic>[])
          .map((dynamic e) => e.toString())
          .toList(growable: false),
      highlightedSquares:
          (map['highlighted_squares'] as List<dynamic>? ?? const <dynamic>[])
              .map((dynamic e) => e.toString())
              .toList(growable: false),
    );
  }

  final String summary;
  final List<String> keyTakeaways;
  final List<String> highlightedSquares;
}
