import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/networking/api_client.dart';
import '../../core/networking/api_failure.dart';

class SessionUser {
  const SessionUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
  });
  final String id, name, email, role;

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
      SessionUser(id: id, name: name, email: email, role: role),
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
