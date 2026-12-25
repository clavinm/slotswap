import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/networking/api_failure.dart';
import 'auth_session.dart';

class AccountSessionPanel extends ConsumerWidget {
  const AccountSessionPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authSessionProvider);
    if (session.isLoading) {
      return LinearProgressIndicator(
        color: Theme.of(context).colorScheme.primary,
        semanticsLabel: 'Checking your session',
      );
    }
    if (session.hasError) {
      final error = session.error;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            error is ApiFailure
                ? error.message
                : 'Could not check your session.',
            style: TextStyle(color: Theme.of(context).colorScheme.primary),
          ),
          TextButton(
            onPressed: ref.read(authSessionProvider.notifier).refresh,
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.primary,
            ),
            child: const Text('Retry session check'),
          ),
        ],
      );
    }
    return FilledButton(
      onPressed: () => context.push('/account/sign-in'),
      child: const Text('Sign in'),
    );
  }
}
