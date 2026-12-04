import 'dart:io';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';

import 'api_failure.dart';

const sessionRequired = 'slotswap.sessionRequired';
const omitSessionCookie = 'slotswap.omitSessionCookie';

class SessionCookies extends Interceptor {
  SessionCookies(this.origin, this.jar, this.onExpired);

  final Uri origin;
  final CookieJar jar;
  final void Function() onExpired;
  Future<void> _queue = Future.value();

  Future<T> _ordered<T>(Future<T> Function() operation) {
    final result = _queue.then((_) => operation());
    _queue = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  Future<void> clear() async {
    try {
      await _ordered(jar.deleteAll);
    } catch (_) {
      throw const ApiFailure(ApiFailureKind.storage);
    }
  }

  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (options.uri.origin != origin.origin) {
      handler.reject(
        DioException(
          requestOptions: options,
          error: const ApiFailure(ApiFailureKind.configuration),
        ),
      );
      return;
    }
    if (options.extra[omitSessionCookie] == true) {
      handler.next(options);
      return;
    }
    try {
      final cookies = await _ordered(() => jar.loadForRequest(options.uri));
      if (cookies.isNotEmpty) {
        options.headers[HttpHeaders.cookieHeader] = cookies
            .map((cookie) => '${cookie.name}=${cookie.value}')
            .join('; ');
      }
      handler.next(options);
    } catch (_) {
      handler.reject(
        DioException(
          requestOptions: options,
          error: const ApiFailure(ApiFailureKind.storage),
        ),
      );
    }
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) async {
    final cookies = <Cookie>[];
    for (final value
        in response.headers[HttpHeaders.setCookieHeader] ?? const <String>[]) {
      try {
        final cookie = Cookie.fromSetCookieValue(value);
        final domain = cookie.domain?.toLowerCase().replaceFirst(
          RegExp(r'^\.'),
          '',
        );
        if (domain == null || domain == origin.host) cookies.add(cookie);
      } on FormatException {
        continue;
      }
    }
    try {
      if (cookies.isNotEmpty) {
        await _ordered(
          () => jar.saveFromResponse(response.requestOptions.uri, cookies),
        );
      }
      handler.next(response);
    } catch (_) {
      handler.reject(
        DioException(
          requestOptions: response.requestOptions,
          error: const ApiFailure(ApiFailureKind.storage),
        ),
      );
    }
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    if (err.response?.statusCode == 401 &&
        err.requestOptions.extra[sessionRequired] == true) {
      final clearing = clear();
      onExpired();
      try {
        await clearing;
      } catch (_) {
        handler.reject(
          DioException(
            requestOptions: err.requestOptions,
            error: const ApiFailure(ApiFailureKind.storage),
          ),
        );
        return;
      }
    }
    handler.next(err);
  }
}
