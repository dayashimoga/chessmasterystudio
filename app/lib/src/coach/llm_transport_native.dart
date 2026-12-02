import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Posts JSON to an optional configured LLM endpoint on desktop/mobile (`dart:io`).
Future<String> postLlmJson(
  Uri endpoint,
  Map<String, String> headers,
  String jsonBody,
) async {
  final HttpClient client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 15);
  try {
    final HttpClientRequest request = await client.postUrl(endpoint);
    headers.forEach(request.headers.set);
    request.headers.contentType = ContentType.json;
    final List<int> bodyBytes = utf8.encode(jsonBody);
    request.contentLength = bodyBytes.length;
    request.add(bodyBytes);

    final HttpClientResponse response =
        await request.close().timeout(const Duration(seconds: 25));
    final String text = await utf8.decodeStream(response);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException(
        'LLM endpoint HTTP ${response.statusCode}: ${text.length > 240 ? text.substring(0, 240) : text}',
        uri: endpoint,
      );
    }
    return text;
  } finally {
    client.close();
  }
}
