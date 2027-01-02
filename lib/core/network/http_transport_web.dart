import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'api_client.dart';

@JS('fetch')
external JSPromise<JSObject> _jsFetch(JSString url, JSObject init);

@JS('document.cookie')
external JSString get _documentCookie;

HttpTransport createDefaultHttpTransport() => BrowserHttpTransport();

String? _readBrowserCookie(String name) {
  final raw = _documentCookie.toDart;
  if (raw.isEmpty) return null;
  for (final part in raw.split(';')) {
    final trimmed = part.trim();
    final eq = trimmed.indexOf('=');
    if (eq > 0 && trimmed.substring(0, eq) == name) {
      return Uri.decodeComponent(trimmed.substring(eq + 1));
    }
  }
  return null;
}

/// Browser `fetch` transport for Flutter Web.
///
/// Sends `credentials: 'include'` so FastAPI's `HttpOnly; SameSite` session
/// cookies work without storing long-lived tokens in browser `localStorage`.
class BrowserHttpTransport implements HttpTransport {
  String? _cachedCsrfToken;

  @override
  Future<HttpTransportResponse> send({
    required String method,
    required Uri uri,
    required Map<String, String> headers,
    String? body,
    required Duration timeout,
  }) async {
    try {
      final jsHeaders = JSObject();
      headers.forEach((key, value) {
        jsHeaders.setProperty(key.toJS, value.toJS);
      });
      if (method == 'POST' ||
          method == 'PUT' ||
          method == 'PATCH' ||
          method == 'DELETE') {
        final csrfToken =
            _readBrowserCookie('coiny_csrf_token') ?? _cachedCsrfToken;
        if (csrfToken != null && csrfToken.isNotEmpty) {
          jsHeaders.setProperty('X-CSRF-Token'.toJS, csrfToken.toJS);
        }
      }

      final init = JSObject();
      init.setProperty('method'.toJS, method.toJS);
      init.setProperty('headers'.toJS, jsHeaders);
      init.setProperty('credentials'.toJS, 'include'.toJS);
      if (body != null) {
        init.setProperty('body'.toJS, body.toJS);
      }

      final response =
          await _jsFetch(uri.toString().toJS, init).toDart.timeout(timeout);
      final status =
          (response.getProperty<JSNumber>('status'.toJS)).toDartInt;
      final textPromise = response.callMethod<JSPromise<JSString>>('text'.toJS);
      final responseBody = (await textPromise.toDart.timeout(timeout)).toDart;

      final responseHeaders = <String, String>{};
      final headersObj = response.getProperty<JSObject?>('headers'.toJS);
      if (headersObj != null) {
        final retryAfter =
            headersObj.callMethod<JSString?>('get'.toJS, 'retry-after'.toJS);
        if (retryAfter != null) {
          responseHeaders['retry-after'] = retryAfter.toDart;
        }
        final csrfHeader =
            headersObj.callMethod<JSString?>('get'.toJS, 'x-csrf-token'.toJS);
        if (csrfHeader != null && csrfHeader.toDart.trim().isNotEmpty) {
          _cachedCsrfToken = csrfHeader.toDart.trim();
          responseHeaders['x-csrf-token'] = _cachedCsrfToken!;
        }
      }

      return HttpTransportResponse(
        statusCode: status,
        body: responseBody,
        headers: responseHeaders,
      );
    } on TimeoutException {
      throw const ApiException(
        message: 'The request timed out. Please try again.',
        code: 'timeout',
        isNetworkError: true,
      );
    } catch (_) {
      throw const ApiException(
        message:
            'Unable to reach the Coiny server. Check your internet connection and CORS/HTTPS configuration.',
        code: 'network_error',
        isNetworkError: true,
      );
    }
  }

  @override
  void close() {}
}
