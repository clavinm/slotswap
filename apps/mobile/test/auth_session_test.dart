import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:slotswap_mobile/core/config/api_config.dart';
import 'package:slotswap_mobile/core/networking/api_client.dart';
import 'package:slotswap_mobile/core/networking/api_failure.dart';
import 'package:slotswap_mobile/features/auth/auth_repository.dart';
import 'package:slotswap_mobile/features/auth/auth_session.dart';

const customer = SessionUser(
  id: 'fixture-id',
  name: 'Test Customer',
  email: 'fixture@example.test',
  role: 'CUSTOMER',
);

void main() {
  test('session decoding accepts a guest or a recognized server role', () {
    expect(SessionUser.decode(null), isNull);
    expect(
      SessionUser.decode({
        'user': {
          'id': 'fixture-id',
          'name': 'Test',
          'email': 'fixture@example.test',
          'role': 'OWNER',
        },
      })?.role,
      'OWNER',
    );
    expect(
      () => SessionUser.decode({
        'user': {'role': 'UNKNOWN'},
      }),
      throwsFormatException,
    );
  });

  test(
    'restores a session and clears it on every independent expiry signal',
    () async {
      final repository = _MemoryAuth(customer);
      final container = _container(repository);
      expect(await container.read(authSessionProvider.future), customer);
      final session = container.read(authSessionProvider.notifier);
      final expiry = container.read(sessionExpiredProvider.notifier);
      expiry.markExpired();
      expect(container.read(authSessionProvider).value, isNull);
      await session.authenticate('fixture@example.test', 'fixture-password');
      expect(container.read(authSessionProvider).value, customer);
      expiry.markExpired();
      expect(container.read(authSessionProvider).value, isNull);
    },
  );

  test('failed logout preserves the session until the server accepts the next attempt', () async {
    final repository = _MemoryAuth(customer)..failLogout = true;
    final container = _container(repository);
    await container.read(authSessionProvider.future);
    final session = container.read(authSessionProvider.notifier);
    await expectLater(session.logout(), throwsA(isA<ApiFailure>()));
    expect(container.read(authSessionProvider).value, customer);
    repository.failLogout = false;
    await session.logout();
    expect(container.read(authSessionProvider).value, isNull);
  });
}

ProviderContainer _container(AuthRepository repository) {
  final container = ProviderContainer(
    overrides: [
      apiConfigProvider.overrideWithValue(
        ApiConfig.fromValue('https://slotswap.example.test'),
      ),
      authRepositoryProvider.overrideWithValue(repository),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

class _MemoryAuth implements AuthRepository {
  _MemoryAuth(this.user);
  SessionUser? user;
  bool failLogout = false;

  @override
  Future<SessionUser?> restore() async => user;

  @override
  Future<SessionUser> authenticate(
    String email,
    String password, {
    String? name,
  }) async => user = customer;

  @override
  Future<void> logout() async {
    if (failLogout) throw const ApiFailure(ApiFailureKind.offline);
    user = null;
  }
}
