import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../config/api_config.dart';
import '../storage/secure_cookie_storage.dart';
import 'api_failure.dart';
import 'session_cookies.dart';

final apiClientProvider = Provider<ApiClient>((ref) {
  final origin = ref.watch(apiConfigProvider).origin;
  if (origin == null) throw const ApiFailure(ApiFailureKind.configuration);
  final client = ApiClient(
    origin,
    cookies: PersistCookieJar(
      storage: SecureCookieStorage(const FlutterSecureStorage(), origin),
    ),
    onSessionExpired: () {
      if (ref.mounted) ref.read(sessionExpiredProvider.notifier).markExpired();
    },
  );
  ref.onDispose(client.close);
  return client;
});

final sessionExpiredProvider = NotifierProvider<SessionExpiry, int>(
  SessionExpiry.new,
);

class SessionExpiry extends Notifier<int> {
  @override
  int build() => 0;

  void markExpired() => state++;
}

class ApiClient {
  ApiClient(
    this._origin, {
    required CookieJar cookies,
    required void Function() onSessionExpired,
    HttpClientAdapter? adapter,
  }) : _dio = Dio(
         BaseOptions(
           baseUrl: _origin.origin,
           connectTimeout: const Duration(seconds: 5),
           sendTimeout: const Duration(seconds: 10),
           receiveTimeout: const Duration(seconds: 10),
           followRedirects: false,
           headers: {'Accept': 'application/json'},
         ),
       ) {
    if (adapter != null) _dio.httpClientAdapter = adapter;
    _session = SessionCookies(_origin, cookies, onSessionExpired);
    _dio.interceptors.add(_session);
  }

  final Uri _origin;
  final Dio _dio;
  late final SessionCookies _session;

  Future<Stream<List<int>>> eventStream({
    required bool personal,
    required CancelToken cancel,
  }) async {
    try {
      final response = await _dio.get<ResponseBody>(
        '/api/events',
        queryParameters: {'scope': personal ? 'personal' : 'marketplace'},
        cancelToken: cancel,
        options: Options(
          responseType: ResponseType.stream,
          receiveTimeout: const Duration(seconds: 35),
          headers: {'Accept': 'text/event-stream'},
          extra: {omitSessionCookie: !personal},
        ),
      );
      final type = response.headers.value(Headers.contentTypeHeader);
      if (type?.split(';').first.trim() != 'text/event-stream' ||
          response.data == null) {
        cancel.cancel();
        throw const ApiFailure(ApiFailureKind.invalidResponse);
      }
      return response.data!.stream;
    } on DioException catch (error) {
      throw ApiFailure.fromDio(error);
    }
  }

  Future<T> get<T>(
    String path,
    T Function(Object?) decode, {
    Map<String, dynamic>? query,
    bool authenticated = false,
    CancelToken? cancelToken,
  }) => _request(
    'GET',
    path,
    decode,
    query: query,
    authenticated: authenticated,
    cancelToken: cancelToken,
  );

  Future<T> post<T>(
    String path,
    Map<String, Object?> body,
    T Function(Object?) decode, {
    String? idempotencyKey,
    bool authenticated = false,
    CancelToken? cancelToken,
  }) => _request(
    'POST',
    path,
    decode,
    body: body,
    idempotencyKey: idempotencyKey,
    authenticated: authenticated,
    cancelToken: cancelToken,
  );

  Future<T> _request<T>(
    String method,
    String path,
    T Function(Object?) decode, {
    Map<String, dynamic>? query,
    Map<String, Object?>? body,
    String? idempotencyKey,
    required bool authenticated,
    CancelToken? cancelToken,
  }) async {
    final route = Uri.tryParse(path);
    if (route == null ||
        route.hasScheme ||
        route.hasAuthority ||
        route.hasQuery ||
        route.hasFragment ||
        !route.path.startsWith('/api/') ||
        route.path != path ||
        route.pathSegments.any(
          (segment) =>
              segment.contains('/') ||
              segment.contains('\\') ||
              segment == '..',
        )) {
      throw const ApiFailure(ApiFailureKind.configuration);
    }
    Future<Response<Object?>> send() => _dio.request<Object?>(
      path,
      data: body,
      queryParameters: query,
      cancelToken: cancelToken,
      options: Options(
        method: method,
        headers: {
          if (method == 'POST') 'Origin': _origin.origin,
          if (idempotencyKey != null) 'Idempotency-Key': idempotencyKey,
        },
        extra: {sessionRequired: authenticated},
      ),
    );

    try {
      Response<Object?> response;
      try {
        response = await send();
      } on DioException catch (error) {
        if (method != 'GET' ||
            !_canRetry(error) ||
            cancelToken?.isCancelled == true) {
          rethrow;
        }
        await Future<void>.delayed(const Duration(milliseconds: 200));
        response = await send();
      }
      return decode(response.data);
    } on DioException catch (error) {
      throw ApiFailure.fromDio(error);
    } on FormatException {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
  }

  bool _canRetry(DioException error) {
    if (error.response?.headers['retry-after']?.isNotEmpty == true) {
      return false;
    }
    return switch (error.type) {
      DioExceptionType.connectionError ||
      DioExceptionType.connectionTimeout ||
      DioExceptionType.receiveTimeout => true,
      DioExceptionType.badResponse => [
        502,
        503,
        504,
      ].contains(error.response?.statusCode),
      _ => false,
    };
  }

  Future<void> clearSession() => _session.clear();

  void close() => _dio.close(force: true);
}
