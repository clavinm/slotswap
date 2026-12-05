import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/auth/auth_screen.dart';
import '../features/checkout/checkout.dart';
import '../features/checkout/live_checkout_screen.dart';
import '../features/discovery/market_widgets.dart';
import '../features/discovery/marketplace.dart';
import '../features/customer/account_screen.dart';
import '../features/customer/customer_bookings.dart';
import '../features/customer/inbox_screen.dart';
import '../features/customer/slot_alerts.dart';
import '../features/location/location_picker.dart';
import '../features/onboarding/onboarding.dart';
import '../features/status/connection_status.dart';
import '../features/venue/venue.dart';
import '../features/venue/live_venue_data.dart';
import '../features/venue/live_venue_screen.dart';
import '../features/venue/live_slot_screen.dart';
import '../preview/fixtures.dart';
import '../preview/preview_state.dart';
import '../shared/design.dart';
import 'launch_screen.dart';
import 'links.dart';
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
    redirect: (_, state) {
      final uri = state.uri;
      if (!uri.hasScheme && !uri.hasAuthority) return null;
      if (!ref.read(liveMarketProvider) ||
          incomingDestination(uri.toString()) == null) {
        return '/launch';
      }
      return Uri(
        path: '/launch',
        queryParameters: {'link': uri.toString()},
      ).toString();
    },
    errorPageBuilder: (_, state) => MaterialPage<void>(
      key: state.pageKey,
      child: const _RouteUnavailable(),
    ),
    routes: [
      GoRoute(path: '/', redirect: (_, _) => '/launch'),
      _materialRoute(
        path: '/launch',
        builder: (_, state) =>
            LaunchScreen(link: state.uri.queryParameters['link']),
      ),
      _materialRoute(
        path: '/welcome',
        builder: (context, state) => OnboardingPreview(
          onDone: () => context.push(
            state.uri.replace(path: '/welcome/location').toString(),
          ),
        ),
        routes: [
          _materialRoute(
            path: 'location',
            builder: (_, state) => FirstLocationScreen(
              destination: incomingDestination(
                state.uri.queryParameters['link'],
              ),
            ),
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
                routes: [
                  _materialRoute(
                    path: 'search',
                    builder: (_, _) =>
                        const ExploreBranch(dedicatedSearch: true),
                  ),
                  venueRoute(),
                ],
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
                    path: 'saved',
                    parentNavigatorKey: root,
                    builder: (_, _) => const SavedVenuesScreen(),
                  ),
                  _materialRoute(
                    path: 'alerts',
                    parentNavigatorKey: root,
                    builder: (_, _) => const SlotAlertsScreen(),
                  ),
                  _materialRoute(
                    path: 'profile',
                    parentNavigatorKey: root,
                    builder: (_, _) => const ProfileScreen(),
                  ),
                  _materialRoute(
                    path: 'help',
                    parentNavigatorKey: root,
                    builder: (_, _) => const AccountHelpScreen(),
                  ),
                  _materialRoute(
                    path: 'privacy',
                    parentNavigatorKey: root,
                    builder: (_, _) => const AccountHelpScreen(privacy: true),
                  ),
                  _materialRoute(
                    path: 'notifications',
                    parentNavigatorKey: root,
                    builder: (_, _) => const InboxScreen(),
                    routes: [
                      _materialRoute(
                        path: 'preferences',
                        parentNavigatorKey: root,
                        builder: (_, _) =>
                            const NotificationPreferencesScreen(),
                      ),
                    ],
                  ),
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
        path: '/venues/:id',
        builder: (context, state) {
          final key = _liveVenue(state);
          if (key == null) {
            return const _RouteUnavailable(
              recovery: '/explore',
              action: 'Back to Explore',
            );
          }
          return LiveVenueScreen(
            venueKey: key,
            requestedDate: venueRouteDate(state.uri.queryParameters['date']),
            entry: state.extra is MarketVenueEntry
                ? state.extra as MarketVenueEntry
                : null,
            onBack: () => _back(context, '/explore'),
            onBranch: (branch) => context.pushReplacement(
              liveVenueLocation(key.id, branch: branch),
            ),
            onChooseTime: (venue, date, slot) {
              final target = Uri.parse(
                liveVenueLocation(
                  venue.id,
                  branch: venue.branch.id,
                  slot: slot,
                  date: venueDateKey(date),
                ),
              );
              context.push(
                target.replace(path: '${target.path}/times').toString(),
              );
            },
          );
        },
        routes: [
          _materialRoute(
            path: 'times',
            builder: (context, state) {
              final key = _liveVenue(state);
              if (key == null) {
                return const _RouteUnavailable(
                  recovery: '/explore',
                  action: 'Back to Explore',
                );
              }
              return LiveSlotRoute(
                venueKey: key,
                date: venueRouteDate(state.uri.queryParameters['date']),
                onBack: () => _back(
                  context,
                  liveVenueLocation(key.id, branch: key.branch, slot: key.slot),
                ),
              );
            },
          ),
        ],
      ),
      _materialRoute(
        path: '/booking-sign-in',
        builder: (_, _) => const AuthScreen(returnToCaller: true),
      ),
      _materialRoute(
        path: '/reservation/:id',
        builder: (_, state) => _checkout(state),
        routes: [
          _materialRoute(
            path: 'details',
            builder: (_, state) => _checkout(state, details: true),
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

VenueKey? _liveVenue(GoRouterState state) {
  final id = state.pathParameters['id'];
  final branch = state.uri.queryParameters['branch'];
  final slot = state.uri.queryParameters['slot'];
  if (id == null ||
      !venueIdPattern.hasMatch(id) ||
      (branch != null && !venueIdPattern.hasMatch(branch)) ||
      (slot != null && !venueIdPattern.hasMatch(slot))) {
    return null;
  }
  return (id: id, branch: branch, slot: slot);
}

void _back(BuildContext context, String fallback) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(fallback);
  }
}

Widget _checkout(GoRouterState state, {bool details = false}) {
  final id = state.pathParameters['id'];
  return id != null && venueIdPattern.hasMatch(id)
      ? LiveCheckoutScreen(id, details: details)
      : const _RouteUnavailable(
          recovery: '/bookings',
          action: 'Back to bookings',
        );
}
