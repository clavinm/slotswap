import 'dart:convert';
import 'dart:typed_data';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:slotswap_mobile/core/config/api_config.dart';
import 'package:slotswap_mobile/core/networking/api_client.dart';
import 'package:slotswap_mobile/core/networking/api_failure.dart';
import 'package:slotswap_mobile/core/storage/secure_cookie_storage.dart';
import 'package:slotswap_mobile/features/status/connection_status.dart';

void main() {
  final origin = Uri.parse('https://slotswap.example.test');
  const safeBody = {'postgres': true, 'redis': true};
  ResponseBody healthy() => _json(200, safeBody);

  ApiClient client(
    _Adapter adapter, {
    CookieJar? jar,
    void Function()? expired,
    Uri? at,
  }) {
    final client = ApiClient(
      at ?? origin,
      cookies: jar ?? CookieJar(),
      onSessionExpired: expired ?? () {},
      adapter: adapter,
    );
    addTearDown(client.close);
    return client;
  }

  test('config accepts HTTPS and explicitly enabled local debug HTTP', () {
    expect(ApiConfig.fromValue('').configured, isFalse);
    expect(
      ApiConfig.fromValue('https://slotswap.example.test/').origin,
      origin,
    );
    for (final value in [
      'https://example.test/api',
      'https://user:password@example.test',
      'https://example.test?debug=1',
      'http://10.0.2.2:3478',
      'https://example.test:invalid',
    ]) {
      expect(ApiConfig.fromValue(value).origin, isNull, reason: value);
    }
    expect(
      ApiConfig.fromValue(
        'http://10.0.2.2:3478',
        allowLocalHttp: true,
      ).origin?.host,
      '10.0.2.2',
    );
    expect(
      ApiConfig.fromValue(
        'http://192.168.1.12:3478',
        allowLocalHttp: true,
      ).origin?.port,
      3478,
    );
    expect(
      ApiConfig.fromValue('http://example.test', allowLocalHttp: true).origin,
      isNull,
    );
  });

  test('health v1 requires boolean fields and malformed payloads produce safe failures', () async {
    final adapter = _Adapter([
      healthy(),
      _json(200, {'postgres': true, 'redis': 'yes'}),
    ]);
    final api = client(adapter);
    final status = await api.get('/api/health', HealthV1.fromJson);
    expect(status.postgres && status.redis, isTrue);
    await expectLater(
      api.get('/api/health', HealthV1.fromJson),
      throwsA(_failure(ApiFailureKind.invalidResponse)),
    );
  });

  test(
    'rejects cross-origin, query-bearing and non-API paths without transport',
    () async {
      final adapter = _Adapter([]);
      final api = client(adapter);
      for (final path in [
        'https://outside.example.test/api/x',
        '//outside.example.test/api/x',
        '/api/../outside',
        '/api/x?q=secret',
        '/outside',
      ]) {
        await expectLater(
          api.get(path, (value) => value),
          throwsA(_failure(ApiFailureKind.configuration)),
        );
      }
      expect(adapter.requests, isEmpty);
    },
  );

  test('one transient read retry, no write retry, and no redirects', () async {
    final adapter = _Adapter([
      _json(503, {'error': 'temporary'}),
      healthy(),
      _json(503, {'error': 'temporary'}),
      _json(
        302,
        {},
        headers: {
          'location': ['https://outside.example.test'],
        },
      ),
    ]);
    final api = client(adapter);
    expect((await api.get('/api/health', HealthV1.fromJson)).redis, isTrue);
    await expectLater(
      api.post(
        '/api/bookings/reserve',
        {'slotId': 'fixture'},
        (value) => value,
        idempotencyKey: 'fixture-key',
      ),
      throwsA(_failure(ApiFailureKind.unavailable)),
    );
    await expectLater(
      api.get('/api/health', (value) => value),
      throwsA(_failure(ApiFailureKind.unexpected)),
    );
    expect(adapter.requests.map((request) => request.method), [
      'GET',
      'GET',
      'POST',
      'GET',
    ]);
    expect(adapter.requests[2].headers['Origin'], origin.origin);
    expect(adapter.requests[2].headers['Idempotency-Key'], 'fixture-key');
    expect(
      adapter.requests.every((request) => request.followRedirects == false),
      isTrue,
    );
  });

  test('cancellation stops a read before transport', () async {
    final adapter = _Adapter([]);
    final token = CancelToken()..cancel('fixture');
    await expectLater(
      client(adapter).get('/api/health', HealthV1.fromJson, cancelToken: token),
      throwsA(_failure(ApiFailureKind.cancelled)),
    );
    expect(adapter.requests, isEmpty);
  });

  test(
    'secure persistence is origin-scoped and an authenticated 401 clears it',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      const storage = FlutterSecureStorage();
      CookieJar jar(Uri target) =>
          PersistCookieJar(storage: SecureCookieStorage(storage, target));
      final other = Uri.parse('https://another.example.test');
      final setCookie = _json(
        200,
        {},
        headers: {
          'set-cookie': [
            'session=opaque-fixture; Path=/; Secure; HttpOnly',
            'outside=discarded; Domain=outside.example.test; Path=/; Secure',
          ],
        },
      );
      await client(
        _Adapter([setCookie]),
        jar: jar(origin),
      ).post('/api/auth/sign-in/email', {}, (value) => value);

      final anotherAdapter = _Adapter([healthy()]);
      await client(
        anotherAdapter,
        jar: jar(other),
        at: other,
      ).get('/api/health', HealthV1.fromJson);
      expect(anotherAdapter.requests.single.headers['cookie'], isNull);

      var expirations = 0;
      final adapter = _Adapter([
        _json(401, {'error': 'raw private detail'}),
        _json(401, {'error': 'raw private detail', 'code': 'SIGN_IN_REQUIRED'}),
        healthy(),
      ]);
      final api = client(
        adapter,
        jar: jar(origin),
        expired: () => expirations++,
      );
      await expectLater(
        api.post('/api/auth/sign-in/email', {}, (value) => value),
        throwsA(_failure(ApiFailureKind.signIn)),
      );
      expect(expirations, 0);
      await expectLater(
        api.get('/api/bookings/fixture', (value) => value, authenticated: true),
        throwsA(
          _failure(ApiFailureKind.signIn)
              .having((error) => error.code, 'code', 'SIGN_IN_REQUIRED')
              .having(
                (error) => error.toString(),
                'diagnostic',
                isNot(contains('raw private detail')),
              ),
        ),
      );
      await api.get('/api/health', HealthV1.fromJson);
      expect(expirations, 1);
      expect(adapter.requests[0].headers['cookie'], 'session=opaque-fixture');
      expect(adapter.requests[1].headers['cookie'], 'session=opaque-fixture');
      expect(adapter.requests[2].headers['cookie'], isNull);
    },
  );

  test('rate limits stay structured and do not retry', () async {
    final adapter = _Adapter([
      _json(
        429,
        {'error': 'retry'},
        headers: {
          'retry-after': ['10'],
        },
      ),
    ]);
    await expectLater(
      client(adapter).get('/api/health', (value) => value),
      throwsA(_failure(ApiFailureKind.rateLimited)),
    );
    expect(adapter.requests, hasLength(1));
  });
}

TypeMatcher<ApiFailure> _failure(ApiFailureKind kind) =>
    isA<ApiFailure>().having((error) => error.kind, 'kind', kind);

ResponseBody _json(
  int status,
  Map<String, Object?> body, {
  Map<String, List<String>> headers = const {},
}) => ResponseBody.fromString(
  jsonEncode(body),
  status,
  headers: {
    'content-type': ['application/json'],
    ...headers,
  },
);

class _Adapter implements HttpClientAdapter {
  _Adapter(this.responses);

  final List<ResponseBody> responses;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return responses.removeAt(0);
  }

  @override
  void close({bool force = false}) {}
}
