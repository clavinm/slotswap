import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/api_config.dart';
import '../../core/networking/api_client.dart';
import 'auth_repository.dart';

final authSessionProvider = AsyncNotifierProvider<AuthSession, SessionUser?>(
  AuthSession.new,
  retry: (_, _) => null,
);

class AuthSession extends AsyncNotifier<SessionUser?> {
  bool _busy = false;
  int _generation = 0;

  @override
  Future<SessionUser?> build() async {
    ref.listen(sessionExpiredProvider, (before, after) {
      if (before == after) return;
      _generation++;
      state = const AsyncData(null);
    });
    if (ref.watch(apiConfigProvider).origin == null) return null;
    return ref.watch(authRepositoryProvider).restore();
  }

  Future<void> refresh() async {
    if (_busy ||
        state.isLoading ||
        ref.read(apiConfigProvider).origin == null) {
      return;
    }
    final generation = _generation;
    state = const AsyncLoading();
    final result = await AsyncValue.guard(
      ref.read(authRepositoryProvider).restore,
    );
    if (ref.mounted && generation == _generation) state = result;
  }

  Future<void> authenticate(String email, String password, {String? name}) =>
      _change((repo) => repo.authenticate(email, password, name: name));

  Future<void> authenticatePhone(String phone, String code) =>
      _change((repo) => repo.authenticatePhone(phone, code));

  Future<void> logout() => _change((repo) async {
    await repo.logout();
    return null;
  });

  Future<void> _change(
    Future<SessionUser?> Function(AuthRepository) operation,
  ) async {
    if (_busy) return;
    _busy = true;
    try {
      if (state.isLoading) {
        await future.then<void>((_) {}, onError: (Object _, StackTrace _) {});
      }
      if (!ref.mounted) return;
      final previous = state.value;
      final generation = _generation;
      state = const AsyncLoading();
      try {
        final user = await operation(ref.read(authRepositoryProvider));
        if (ref.mounted && generation == _generation) state = AsyncData(user);
      } catch (_) {
        if (ref.mounted && generation == _generation) {
          state = AsyncData(previous);
        }
        rethrow;
      }
    } finally {
      _busy = false;
    }
  }
}
