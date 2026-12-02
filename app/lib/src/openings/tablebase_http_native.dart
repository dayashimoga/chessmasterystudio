import 'dart:convert';
import 'dart:io';

/// Performs a bounded HTTPS GET request on native platforms for opt-in Syzygy
/// tablebase queries (`SECURITY.md`: HTTPS or loopback test server only, 10s timeout).
Future<String> fetchTablebaseJsonGet(Uri endpoint) async {
  final bool isHttps = endpoint.scheme == 'https';
  final bool isLoopback = endpoint.scheme == 'http' &&
      (endpoint.host == 'localhost' ||
          endpoint.host == '127.0.0.1' ||
          endpoint.host == '::1');
  if (!isHttps && !isLoopback) {
    throw const FormatException(
      'Online Syzygy tablebase probe requires HTTPS (or loopback test URL).',
    );
  }

  final HttpClient client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 10);
  try {
    final HttpClientRequest req =
        await client.getUrl(endpoint).timeout(const Duration(seconds: 10));
    req.headers.set(HttpHeaders.acceptHeader, 'application/json');
    final HttpClientResponse res =
        await req.close().timeout(const Duration(seconds: 10));
    final String body = await res
        .transform(utf8.decoder)
        .join()
        .timeout(const Duration(seconds: 10));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw HttpException(
        'Tablebase endpoint returned HTTP ${res.statusCode}',
        uri: endpoint,
      );
    }
    return body;
  } finally {
    client.close(force: true);
  }
}
