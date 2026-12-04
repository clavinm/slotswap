import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/auth/auth_screen.dart';
import '../features/checkout/checkout.dart';
import '../features/location/location_picker.dart';
import '../features/onboarding/onboarding.dart';
import '../features/status/connection_status.dart';
import '../features/venue/venue.dart';
import '../preview/fixtures.dart';
import '../preview/preview_state.dart';
import '../shared/design.dart';
import 'launch_screen.dart';
import 'preview_shell.dart';

String venueLocation(String branch, Venue venue, [int day = 0]) => Uri(
  path: '$branch/venue/${venue.id}',
  queryParameters: day == 0 ? null : {'day': '$day'},
).toString();

final routerProvider = Provider<GoRouter>((ref) {
  final root = GlobalKey<NavigatorState>(debugLabel: 'root');

  GoRoute venueRoute() => _materialRoute(
    path: 'venue/:id',
    parentNavigatorKey: root,
    builder: (context, state) {
      final venue = _venue(state);
      if (venue == null) return const _RouteUnavailable();
      return Consumer(
        builder: (context, ref, _) => VenueScreen(
          venue,
          day: _day(state),
          saved: ref.watch(savedVenuesProvider).contains(venue),
          onSave: () => ref.read(savedVenuesProvider.notifier).toggle(venue),
          onChooseTime: () => context.push(
            state.uri.replace(path: '${state.uri.path}/times').toString(),
          ),
        ),
      );
    },
    routes: [
      _materialRoute(
        path: 'times',
        parentNavigatorKey: root,
        builder: (context, state) {
          final venue = _venue(state);
          if (venue == null) return const _RouteUnavailable();
          return SlotScreen(
            venue,
            day: _day(state),
            onContinue: (booking) => context.push('/checkout', extra: booking),
          );
        },
      ),
    ],
  );

  final router = GoRouter(
    navigatorKey: root,
    initialLocation: '/launch',
    errorPageBuilder: (_, state) => MaterialPage<void>(
      key: state.pageKey,
      child: const _RouteUnavailable(),
    ),
    routes: [
      GoRoute(path: '/', redirect: (_, _) => '/launch'),
      _materialRoute(path: '/launch', builder: (_, _) => const LaunchScreen()),
      _materialRoute(
        path: '/welcome',
        builder: (context, _) =>
            OnboardingPreview(onDone: () => context.push('/welcome/location')),
        routes: [
          _materialRoute(
            path: 'location',
            builder: (_, _) => const FirstLocationScreen(),
          ),
        ],
      ),
      StatefulShellRoute.indexedStack(
        pageBuilder: (context, state, navigation) => NoTransitionPage<void>(
          key: state.pageKey,
          child: PreviewShell(navigation),
        ),
        branches: [
          StatefulShellBranch(
            routes: [
              _materialRoute(
                path: '/home',
                builder: (_, _) => const HomeBranch(),
                routes: [venueRoute()],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              _materialRoute(
                path: '/explore',
                builder: (_, _) => const ExploreBranch(),
                routes: [venueRoute()],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              _materialRoute(
                path: '/bookings',
                builder: (_, _) => const BookingsBranch(),
                routes: [
                  _materialRoute(
                    path: 'ticket',
                    parentNavigatorKey: root,
                    builder: (context, _) => Consumer(
                      builder: (context, ref, _) {
                        final receipt = ref.watch(latestReceiptProvider);
                        if (receipt == null) {
                          return const _RouteUnavailable(
                            recovery: '/bookings',
                            action: 'Back to bookings',
                          );
                        }
                        return ConfirmationScreen(
                          receipt,
                          fromBookings: true,
                          onDone: (_) => context.pop(),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              _materialRoute(
                path: '/account',
                builder: (_, _) => const AccountBranch(),
                routes: [
                  venueRoute(),
                  _materialRoute(
                    path: 'onboarding',
                    parentNavigatorKey: root,
                    builder: (context, _) =>
                        OnboardingPreview(onDone: () => context.pop()),
                  ),
                  _materialRoute(
                    path: 'sign-in',
                    parentNavigatorKey: root,
                    builder: (_, _) => const AuthScreen(),
                  ),
                  _materialRoute(
                    path: 'register',
                    parentNavigatorKey: root,
                    builder: (_, _) => const AuthScreen(registration: true),
                  ),
                  _materialRoute(
                    path: 'connection',
                    parentNavigatorKey: root,
                    builder: (_, _) => const ConnectionStatusScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      _materialRoute(
        path: '/checkout',
        builder: (context, state) {
          final booking = state.extra;
          if (booking is! PreviewBooking) return const _RouteUnavailable();
          return CheckoutScreen(
            booking,
            onPaid: (receipt) {
              ref.read(latestReceiptProvider.notifier).remember(receipt);
              context.pushReplacement('/confirmation', extra: receipt);
            },
          );
        },
      ),
      _materialRoute(
        path: '/confirmation',
        builder: (context, state) {
          final receipt = state.extra;
          if (receipt is! PreviewReceipt) return const _RouteUnavailable();
          return ConfirmationScreen(
            receipt,
            onDone: (viewBooking) =>
                context.go(viewBooking ? '/bookings' : '/home'),
          );
        },
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

GoRoute _materialRoute({
  required String path,
  required GoRouterWidgetBuilder builder,
  GlobalKey<NavigatorState>? parentNavigatorKey,
  List<RouteBase> routes = const [],
}) => GoRoute(
  path: path,
  parentNavigatorKey: parentNavigatorKey,
  routes: routes,
  pageBuilder: (context, state) =>
      MaterialPage<void>(key: state.pageKey, child: builder(context, state)),
);

Venue? _venue(GoRouterState state) {
  final id = state.pathParameters['id'];
  return venues.where((venue) => venue.id == id).firstOrNull;
}

int _day(GoRouterState state) =>
    (int.tryParse(state.uri.queryParameters['day'] ?? '') ?? 0).clamp(0, 6);

class _RouteUnavailable extends StatelessWidget {
  const _RouteUnavailable({
    this.recovery = '/home',
    this.action = 'Back to home',
  });
  final String recovery, action;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Page unavailable')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('Open the preview from SlotSwap to continue.'),
          const SizedBox(height: 16),
          PrimaryAction(action, onPressed: () => context.go(recovery)),
        ],
      ),
    ),
  );
}
