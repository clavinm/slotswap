import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/storage/setup_preferences.dart';
import '../features/auth/auth_session.dart';
import '../preview/preview_state.dart';
import '../shared/design.dart';
import 'links.dart';

class LaunchScreen extends ConsumerStatefulWidget {
  const LaunchScreen({super.key, this.link});
  final String? link;

  @override
  ConsumerState<LaunchScreen> createState() => _LaunchScreenState();
}

class _LaunchScreenState extends ConsumerState<LaunchScreen> {
  bool failed = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(_initialize);
  }

  Future<void> _initialize() async {
    if (!mounted) return;
    setState(() => failed = false);
    final restoring = ref
        .read(authSessionProvider.future)
        .then<void>((_) {}, onError: (Object _, StackTrace _) {});
    try {
      final setup = await ref.read(setupPreferencesProvider.future);
      await restoring;
      if (!mounted) return;
      ref.read(previewDiscoveryProvider.notifier).chooseArea(setup.area);
      final destination = incomingDestination(widget.link);
      if (setup.completed) {
        context.go(destination ?? '/home');
      } else {
        context.go(
          Uri(
            path: '/welcome',
            queryParameters: destination == null
                ? null
                : {'link': widget.link!},
          ).toString(),
        );
      }
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light,
    child: Scaffold(
      backgroundColor: court,
      body: SafeArea(
        child: Center(
          child: SizedBox(
            width: 260,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: .9, end: 1),
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 240),
                  curve: Curves.easeOut,
                  builder: (_, scale, child) =>
                      Transform.scale(scale: scale, child: child),
                  child: const Wordmark(light: true),
                ),
                const SizedBox(height: 24),
                if (failed) ...[
                  const Text(
                    'Could not load your preferences.',
                    style: TextStyle(color: cream),
                  ),
                  const SizedBox(height: 12),
                  PrimaryAction(
                    'Retry',
                    onPressed: () {
                      ref.invalidate(setupPreferencesProvider);
                      _initialize();
                    },
                  ),
                  TextButton(
                    onPressed: () => context.go('/home'),
                    style: TextButton.styleFrom(foregroundColor: cream),
                    child: const Text('Continue as guest'),
                  ),
                ] else
                  const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      color: orange,
                      strokeWidth: 2,
                      semanticsLabel: 'Starting SlotSwap',
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
