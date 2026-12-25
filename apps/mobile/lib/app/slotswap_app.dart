import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/auth/auth_session.dart';
import '../features/customer/account_screen.dart';
import '../features/customer/customer_data.dart';
import '../core/config/api_config.dart';
import '../features/discovery/festival.dart';
import '../features/live/foreground_alerts.dart';
import '../features/live/mobile_live.dart';
import '../shared/design.dart';
import '../shared/motion.dart';
import 'app_router.dart';
import 'launch_handoff.dart';

class SlotSwapApp extends ConsumerStatefulWidget {
  const SlotSwapApp({super.key});

  @override
  ConsumerState<SlotSwapApp> createState() => _AppState();
}

class _AppState extends ConsumerState<SlotSwapApp> {
  static final _lightTheme = slotTheme(Brightness.light);
  static final _darkTheme = slotTheme(Brightness.dark);
  late final AppLifecycleListener _lifecycle;
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  final _notifications = NoticeSnapshot();
  MobileLive? _live;
  ProviderSubscription<AsyncValue<InboxPage>>? _inbox;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onStateChange: _onLifecycle);
    if (ref.read(apiConfigProvider).origin != null) {
      ref.listenManual(festivalProvider, (_, next) {
        if (_foreground && next is AsyncData<Festival?>) {
          unawaited(updateAndroidIcon(next.value));
        }
      }, fireImmediately: true);
      ref.listenManual(customerIdProvider, (_, account) {
        _inbox?.close();
        _inbox = null;
        _notifications.reset(account);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _messenger.currentState?.removeCurrentSnackBar();
        });
        if (account == null) return;
        ref.read(foregroundBannersProvider);
        _inbox = ref.listenManual(inboxProvider(1), (_, result) {
          if (result.isLoading ||
              result.hasError ||
              ref.read(customerIdProvider) != account) {
            return;
          }
          final inbox = result.value;
          if (inbox == null) return;
          final newNotice = _notifications.hasNewUnread(
            account,
            inbox.page.items,
          );
          final banners = ref.read(foregroundBannersProvider).value ?? false;
          if (newNotice && banners && inbox.channels.contains('in_app')) {
            _showNotice(account);
          }
        }, fireImmediately: true);
      }, fireImmediately: true);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !_foreground ||
          ref.read(apiConfigProvider).origin == null) {
        return;
      }
      _live = ref.read<MobileLive>(mobileLiveProvider)..resume();
    });
  }

  void _onLifecycle(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _foreground = true;
      unawaited(ref.read(authSessionProvider.notifier).refresh());
      if (ref.read(apiConfigProvider).origin != null) {
        ref.invalidate(festivalProvider);
        (_live ??= ref.read<MobileLive>(mobileLiveProvider)).resume();
      }
    } else if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _foreground = false;
      _live?.pause();
      _messenger.currentState?.removeCurrentSnackBar();
    }
  }

  void _showNotice(String account) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_foreground || ref.read(customerIdProvider) != account) {
        return;
      }
      final router = ref.read(routerProvider);
      if (router.routerDelegate.currentConfiguration.uri.path ==
          '/account/notifications') {
        return;
      }
      _messenger.currentState?.showSnackBar(
        SnackBar(
          content: const Text('New SlotSwap notification'),
          action: SnackBarAction(
            label: 'Open inbox',
            onPressed: () {
              if (mounted && ref.read(customerIdProvider) == account) {
                router.push('/account/notifications');
              }
            },
          ),
        ),
        snackBarAnimationStyle:
            MediaQuery.disableAnimationsOf(_messenger.currentContext!)
            ? AnimationStyle.noAnimation
            : const AnimationStyle(
                duration: responseMotion,
                reverseDuration: responseMotion,
              ),
      );
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(apiConfigProvider).origin != null) {
      ref.watch(mobileLiveProvider);
    }
    final festival = ref.watch(activeFestivalProvider);
    return FestivalScope(
      festival: festival,
      child: MaterialApp.router(
        title: 'SlotSwap',
        debugShowCheckedModeBanner: false,
        scaffoldMessengerKey: _messenger,
        theme: festival == null
            ? _lightTheme
            : slotTheme(Brightness.light, festival: festival),
        darkTheme: festival == null
            ? _darkTheme
            : slotTheme(Brightness.dark, festival: festival),
        themeMode: ref.watch(appearanceProvider).value ?? ThemeMode.system,
        routerConfig: ref.watch(routerProvider),
        builder: (context, child) {
          final theme = Theme.of(context);
          final dark = theme.brightness == Brightness.dark;
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value:
                (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
                    .copyWith(
                      statusBarColor: Colors.transparent,
                      systemNavigationBarColor: theme.colorScheme.surface,
                      systemNavigationBarIconBrightness: dark
                          ? Brightness.light
                          : Brightness.dark,
                    ),
            child: LaunchHandoff(child: child!),
          );
        },
      ),
    );
  }
}
