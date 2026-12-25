import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/networking/api_client.dart';
import '../../core/networking/api_failure.dart';

class SessionUser {
  const SessionUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.phoneNumber,
  });
  final String id, name, email, role;
  final String? phoneNumber;
  String get contact => phoneNumber ?? email;

  static SessionUser? decode(Object? json) => switch (json) {
    null => null,
    {
      'user': {
        'id': final String id,
        'name': final String name,
        'email': final String email,
        'role': final String role,
      },
    }
        when id.isNotEmpty &&
            name.isNotEmpty &&
            email.isNotEmpty &&
            const {'CUSTOMER', 'OWNER', 'ADMIN'}.contains(role) =>
      SessionUser(
        id: id,
        name: name,
        email: email,
        role: role,
        phoneNumber: switch ((json as Map)['user']['phoneNumber']) {
          final String number when number.isNotEmpty => number,
          _ => null,
        },
      ),
    _ => throw const FormatException('Unexpected session response'),
  };
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(apiClientProvider)),
);

class AuthRepository {
  const AuthRepository(this._api);

  final ApiClient _api;

  Future<SessionUser?> restore() async {
    SessionUser? user;
    try {
      user = await _api.get('/api/auth/get-session', SessionUser.decode);
    } on ApiFailure catch (error) {
      if (error.kind != ApiFailureKind.signIn) rethrow;
    }
    if (user == null) await _api.clearSession();
    return user;
  }

  Future<SessionUser> authenticate(
    String email,
    String password, {
    String? name,
  }) async {
    await _api.post(
      name == null ? '/api/auth/sign-in/email' : '/api/auth/sign-up/email',
      {'email': email, 'password': password, if (name != null) 'name': name},
      _acknowledged,
    );
    return _establishedSession();
  }

  // A project ID means the native Firebase SDK should send the code.
  Future<String?> requestPhoneCode(String phone) => _api.post(
    '/api/auth/phone-number/send-otp',
    {'phoneNumber': phone},
    (json) => switch (json) {
      {'ok': true, 'provider': 'firebase', 'projectId': final String project} =>
        project,
      {'ok': true} => null,
      _ => throw const FormatException(
        'Unexpected phone authentication response',
      ),
    },
  );

  Future<SessionUser> authenticatePhone(String phone, String code) async {
    await _api.post('/api/auth/phone-number/verify', {
      'phoneNumber': phone,
      'code': code,
    }, _acknowledged);
    return _establishedSession();
  }

  Future<SessionUser> _establishedSession() async {
    final user = await restore();
    if (user == null) {
      throw const ApiFailure(
        ApiFailureKind.signIn,
        code: 'SESSION_NOT_ESTABLISHED',
      );
    }
    return user;
  }

  Future<void> logout() async {
    try {
      await _api.post('/api/auth/sign-out', {}, _acknowledged);
    } on ApiFailure catch (error) {
      if (error.kind != ApiFailureKind.signIn) rethrow;
    }
    await _api.clearSession();
  }

  static void _acknowledged(Object? json) {
    if (json case {'ok': true}) return;
    throw const FormatException('Unexpected authentication response');
  }
}
