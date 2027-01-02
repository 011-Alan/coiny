import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'api_client.dart';

HttpTransport createDefaultHttpTransport() => IoHttpTransport();

/// Native `dart:io` [HttpClient] transport supporting Android and Windows
/// with zero third-party networking package overhead.
class IoHttpTransport implements HttpTransport {
  IoHttpTransport({HttpClient? client}) : _client = client ?? HttpClient();

  final HttpClient _client;

  @override
  Future<HttpTransportResponse> send({
    required String method,
    required Uri uri,
    required Map<String, String> headers,
    String? body,
    required Duration timeout,
  }) async {
    _client.connectionTimeout = timeout;
    try {
      final request = await _client.openUrl(method, uri).timeout(timeout);
      headers.forEach((key, value) {
        request.headers.set(key, value);
      });
      if (body != null) {
        final bytes = utf8.encode(body);
        request.headers.set(HttpHeaders.contentLengthHeader, bytes.length);
        request.add(bytes);
      }
      final response = await request.close().timeout(timeout);
      final responseBody =
          await utf8.decoder.bind(response).join().timeout(timeout);
      final responseHeaders = <String, String>{};
      response.headers.forEach((name, values) {
        if (values.isNotEmpty) {
          responseHeaders[name.toLowerCase()] = values.join(', ');
        }
      });
      return HttpTransportResponse(
        statusCode: response.statusCode,
        body: responseBody,
        headers: responseHeaders,
      );
    } on SocketException {
      throw const ApiException(
        message:
            'Unable to reach the Coiny server. Check your internet connection and server address.',
        code: 'network_error',
        isNetworkError: true,
      );
    } on TimeoutException {
      throw const ApiException(
        message: 'The request timed out. Please try again.',
        code: 'timeout',
        isNetworkError: true,
      );
    } on HandshakeException {
      throw const ApiException(
        message:
            'Could not establish a secure HTTPS connection to the Coiny server.',
        code: 'tls_error',
        isNetworkError: true,
      );
    } on HttpException catch (e) {
      throw ApiException(
        message: 'Network error communicating with the server: ${e.message}',
        code: 'http_error',
        isNetworkError: true,
      );
    }
  }

  @override
  void close() {
    _client.close(force: false);
  }
}
