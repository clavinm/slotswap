import 'dart:convert';
import 'dart:typed_data';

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

  Future<bool> searchPreferences({bool? enabled, bool clear = false}) =>
      _request(
        clear
            ? 'DELETE'
            : enabled == null
            ? 'GET'
            : 'POST',
        '/api/search/history',
        (json) {
          if (json case {'enabled': final bool value}) return value;
          throw const FormatException('Invalid search preferences');
        },
        query: enabled == null ? null : {'enabled': enabled},
        authenticated: true,
      );

  Future<Stream<String>> liveVoiceEvents(
    String language,
    CancelToken cancel,
  ) async {
    final response = await _dio.post<ResponseBody>(
      '/api/search/voice/live',
      queryParameters: {if (language.isNotEmpty) 'language': language},
      options: Options(
        responseType: ResponseType.stream,
        headers: {'Origin': _origin.origin},
      ),
      cancelToken: cancel,
    );
    return response.data!.stream
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter());
  }

  Future<void> liveVoiceChunk(
    String session,
    Uint8List? bytes,
    CancelToken cancel,
  ) async {
    await _dio.patch<void>(
      '/api/search/voice/live',
      data: bytes == null ? null : Stream.value(bytes),
      queryParameters: {if (bytes == null) 'action': 'finish'},
      options: Options(
        headers: {
          'X-Voice-Session': session,
          'Content-Type': 'application/octet-stream',
          if (bytes != null) 'Content-Length': bytes.length,
          'Origin': _origin.origin,
        },
      ),
      cancelToken: cancel,
    );
  }

  Future<String> transcribe(
    MultipartFile audio,
    CancelToken cancel, {
    String language = "",
  }) => _request(
    'POST',
    '/api/search/voice',
    (json) {
      if (json case {'transcript': final String text}
          when text.trim().isNotEmpty) {
        return ((json as Map)['searchQuery'] as String?) ?? text;
      }
      throw const FormatException('Missing transcript');
    },
    query: {if (language.isNotEmpty) 'language': language},
    body: FormData.fromMap({'audio': audio}),
    authenticated: false,
    cancelToken: cancel,
  );

  Future<String?> interpretSearch(String text, {bool voice = false}) =>
      _request<String?>(
        'POST',
        '/api/search/interpret',
        (json) => json is Map ? json['searchId'] as String? : null,
        query: {'q': text, 'source': voice ? 'voice' : 'text'},
        authenticated: false,
      );

  Future<void> searchEvent(
    String kind, {
    String? searchId,
    String? slot,
  }) async {
    try {
      await _request<void>(
        'POST',
        '/api/search/events',
        (_) {},
        query: {
          'type': kind,
          if (searchId != null && slot != null) ...{
            'searchId': searchId,
            'slot': slot,
          },
        },
        authenticated: false,
      );
    } on ApiFailure catch (_) {}
  }

  Future<T> _request<T>(
    String method,
    String path,
    T Function(Object?) decode, {
    Map<String, dynamic>? query,
    Object? body,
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
