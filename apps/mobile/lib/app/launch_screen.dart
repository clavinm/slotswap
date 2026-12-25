import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/storage/setup_preferences.dart';
import '../features/auth/auth_session.dart';
import '../features/location/location_picker.dart';
import '../shared/design.dart';
import '../shared/launch_brand.dart';
import 'launch_handoff.dart';
import 'launch_scenery.dart';

import 'package:flutter/services.dart';

import 'links.dart';

class LaunchScreen extends ConsumerStatefulWidget {
  const LaunchScreen({super.key, this.link});
  final String? link;

  @override
  ConsumerState<LaunchScreen> createState() => _LaunchScreenState();
}

class _LaunchScreenState extends ConsumerState<LaunchScreen>
    with SingleTickerProviderStateMixin {
  bool failed = false;
  final _introDone = Completer<void>();
  final _stage = GlobalKey();
  late final _reveal = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_introDone.isCompleted) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _reveal.value = 1;
      _introDone.complete();
    } else if (!_reveal.isAnimating) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _introDone.isCompleted || _reveal.isAnimating) return;
        _reveal.forward().then((_) {
          if (!_introDone.isCompleted) _introDone.complete();
        });
      });
    }
  }

  @override
  void dispose() {
    _reveal.dispose();
    if (!_introDone.isCompleted) _introDone.complete();
    super.dispose();
  }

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
      await _introDone.future;
      if (!mounted) return;
      ref.read(marketAreaProvider.notifier).choose(setup.area);
      final destination = incomingDestination(widget.link);
      if (setup.completed && setup.area == null) {
        context.go(
          Uri(
            path: '/welcome/location',
            queryParameters: widget.link == null
                ? null
                : {'link': widget.link!},
          ).toString(),
        );
      } else if (setup.completed) {
        final stage = _stage.currentContext?.findRenderObject();
        if ((destination == null || destination == '/home') &&
            stage is RenderBox &&
            !MediaQuery.disableAnimationsOf(context)) {
          LaunchHandoff.of(context)?.depart(stage, Festival.of(context));
        }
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
      await _introDone.future;
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final event = failed ? null : Festival.of(context);
    return Scaffold(
      backgroundColor: failed ? null : event?.sky ?? SlotColors.canvas,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: event == null
            ? SystemUiOverlayStyle.dark
            : SystemUiOverlayStyle.light,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (event != null)
              AnimatedBuilder(
                animation: _reveal,
                builder: (_, _) =>
                    LaunchScenery(event: event, progress: _reveal.value),
              ),
            Center(
              child: failed
                  ? SafeArea(
                      child: SizedBox(
                        width: 260,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('Could not load your preferences.'),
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
                              child: const Text('Continue as guest'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : SizedBox.fromSize(
                      key: _stage,
                      size: BrandReveal.size,
                      child: AnimatedBuilder(
                        animation: _reveal,
                        builder: (_, _) => BrandReveal(progress: _reveal.value),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
