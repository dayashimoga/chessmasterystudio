import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Bounded optional self-hosted HTTPS (or loopback test HTTP) sync POST request
/// returning the remote `StudioSyncBundle` JSON string.
Future<String> postSelfHostedSyncBundle(
  Uri endpoint,
  String jsonBody,
) async {
  final bool isHttps = endpoint.scheme == 'https';
  final bool isLoopback = endpoint.scheme == 'http' &&
      (endpoint.host == 'localhost' ||
          endpoint.host == '127.0.0.1' ||
          endpoint.host == '::1');
  if (!isHttps && !isLoopback) {
    throw const FormatException(
      'Self-hosted sync requires https:// (or loopback http://localhost / http://127.0.0.1).',
    );
  }

  final HttpClient client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 10);
  try {
    final HttpClientRequest request =
        await client.postUrl(endpoint).timeout(const Duration(seconds: 10));
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');
    request.headers.contentType = ContentType.json;
    request.add(utf8.encode(jsonBody));
    final HttpClientResponse response =
        await request.close().timeout(const Duration(seconds: 10));
    final String body = await response
        .transform(utf8.decoder)
        .join()
        .timeout(const Duration(seconds: 10));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException(
        'Self-hosted sync server returned HTTP ${response.statusCode}',
        uri: endpoint,
      );
    }
    return body;
  } finally {
    client.close(force: true);
  }
}
