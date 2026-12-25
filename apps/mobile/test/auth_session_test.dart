import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slotswap_mobile/features/auth/auth_screen.dart';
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

  testWidgets('mobile sign-in normalizes the number and verifies an SMS code', (
    tester,
  ) async {
    final repo = _MemoryAuth(null);
    final container = _container(repo);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const AuthScreen(returnToCaller: true),
                ),
              ),
              child: const Text('Open sign-in'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open sign-in'));
    await tester.pumpAndSettle();
    expect(find.text('Create an account'), findsNothing);
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid Indian mobile number.'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('auth-phone')),
      '9876500123',
    );
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(repo.sentTo, '+919876500123');
    expect(find.text('Check your messages'), findsOneWidget);
    final codeField = find.byKey(const ValueKey('auth-sms-code'));
    await tester.enterText(codeField, '000000');
    await tester.pumpAndSettle();
    expect(find.textContaining('incorrect or expired'), findsOneWidget);
    await tester.enterText(codeField, '123456');
    await tester.pumpAndSettle();
    expect(container.read(authSessionProvider).value, customer);
    expect(find.text('Open sign-in'), findsOneWidget);
  });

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
  String? sentTo;

  @override
  Future<String?> requestPhoneCode(String phone) async {
    sentTo = phone;
    return null;
  }

  @override
  Future<SessionUser> authenticatePhone(String phone, String code) async {
    if (phone != sentTo || code != '123456') {
      throw const ApiFailure(ApiFailureKind.invalidInput);
    }
    return user = customer;
  }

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
