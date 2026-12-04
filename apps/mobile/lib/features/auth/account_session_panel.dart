import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/networking/api_failure.dart';
import '../../shared/design.dart';
import 'auth_session.dart';

class AccountSessionPanel extends ConsumerStatefulWidget {
  const AccountSessionPanel({super.key});

  @override
  ConsumerState<AccountSessionPanel> createState() =>
      _AccountSessionPanelState();
}

class _AccountSessionPanelState extends ConsumerState<AccountSessionPanel> {
  String? message;

  Future<void> _logout() async {
    setState(() => message = null);
    try {
      await ref.read(authSessionProvider.notifier).logout();
    } on ApiFailure catch (error) {
      if (mounted) setState(() => message = error.message);
    } catch (_) {
      if (mounted) setState(() => message = 'Could not sign out. Try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final session = ref.watch(authSessionProvider);
    final user = session.value;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (session.isLoading)
            const LinearProgressIndicator(
              semanticsLabel: 'Checking your session',
            )
          else if (session.hasError) ...[
            Text(
              session.error is ApiFailure
                  ? (session.error! as ApiFailure).message
                  : 'Could not check your session.',
            ),
            TextButton(
              onPressed: ref.read(authSessionProvider.notifier).refresh,
              child: const Text('Retry session check'),
            ),
          ] else if (user == null)
            Wrap(
              spacing: 8,
              children: [
                PrimaryAction(
                  'Sign in',
                  onPressed: () => context.push('/account/sign-in'),
                ),
                TextButton(
                  onPressed: () => context.push('/account/register'),
                  child: const Text('Create an account'),
                ),
              ],
            )
          else ...[
            Text(user.name, style: type(20, weight: 800)),
            Text(user.email, style: TextStyle(color: colors.onSurfaceVariant)),
            TextButton(onPressed: _logout, child: const Text('Sign out')),
          ],
          if (message != null)
            Semantics(
              liveRegion: true,
              child: Text(message!, style: TextStyle(color: colors.error)),
            ),
        ],
      ),
    );
  }
}
