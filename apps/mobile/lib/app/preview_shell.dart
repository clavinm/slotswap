import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../core/config/api_config.dart';
import '../features/auth/account_session_panel.dart';
import '../features/customer/account_screen.dart';
import '../features/customer/customer_bookings.dart';
import '../features/discovery/discovery.dart';
import '../features/discovery/market_explore.dart';
import '../features/discovery/market_home.dart';
import '../features/discovery/marketplace.dart';
import '../features/location/location_picker.dart';
import '../preview/fixtures.dart';
import '../preview/preview_state.dart';
import '../shared/design.dart';
import '../shared/motion.dart';
import 'app_router.dart';
import 'navigation_icon.dart';

class PreviewShell extends StatelessWidget {
  const PreviewShell(this.navigation, {super.key});
  final StatefulNavigationShell navigation;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final tab = navigation.currentIndex;
    return PopScope(
      canPop: tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && tab != 0) navigation.goBranch(0);
      },
      child: Scaffold(
        body: navigation,
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            color: c.surface,
            border: Border(top: BorderSide(color: c.outlineVariant)),
          ),
          child: SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(8, 3, 8, 3),
            child: Row(
              children: [
                for (final (i, item) in [
                  'Home',
                  'Explore',
                  'Bookings',
                  'Account',
                ].indexed)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: i == tab,
                      child: InkWell(
                        onTap: () {
                          FocusManager.instance.primaryFocus?.unfocus();
                          navigation.goBranch(i);
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 4,
                            horizontal: 3,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AnimatedContainer(
                                duration: motionDuration(
                                  context,
                                  responseMotion,
                                ),
                                curve: motionCurve,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: i == tab
                                      ? orange.withValues(alpha: .18)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: MotionValue(
                                  alignment: Alignment.center,
                                  child: SlotNavIcon(
                                    SlotTab.values[i],
                                    selected: i == tab,
                                    key: ValueKey(i == tab),
                                    color: i == tab
                                        ? c.primary
                                        : c.onSurfaceVariant,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                item,
                                textAlign: TextAlign.center,
                                style: type(
                                  11,
                                  weight: i == tab ? 800 : 650,
                                  color: i == tab
                                      ? c.primary
                                      : c.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class HomeBranch extends ConsumerWidget {
  const HomeBranch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final location = ref.watch(previewDiscoveryProvider).area;
    if (ref.watch(liveMarketProvider)) {
      return MarketHome(
        location: location,
        onArea: () => showAreaPicker(context),
        onAccount: () => context.go('/account'),
        onAlerts: () => context.push('/account/notifications'),
        onSlotAlerts: () => context.push('/account/alerts'),
        onExplore: (entry) {
          if (entry.focusSearch) {
            context.push('/home/search');
            return;
          }
          ref.read(marketEntryProvider.notifier).open(entry);
          context.go('/explore');
        },
      );
    }
    return HomeScreen(
      area: location,
      onArea: () => showAreaPicker(context),
      onAccount: () => context.go('/account'),
      onSearch: () {
        ref.read(previewDiscoveryProvider.notifier).browse(null);
        context.push('/home/search');
      },
      onExplore: (category) {
        ref.read(previewDiscoveryProvider.notifier).browse(category);
        context.go('/explore');
      },
      onVenue: (venue) => context.push(venueLocation('/home', venue)),
      saved: ref.watch(savedVenuesProvider),
      toggleSaved: ref.read(savedVenuesProvider.notifier).toggle,
    );
  }
}

class ExploreBranch extends ConsumerWidget {
  const ExploreBranch({super.key, this.dedicatedSearch = false});
  final bool dedicatedSearch;
  static final _searchEntry = MarketEntry(focusSearch: true);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final discovery = ref.watch(previewDiscoveryProvider);
    if (ref.watch(liveMarketProvider)) {
      return MarketExplore(
        location: discovery.area,
        entry: dedicatedSearch ? _searchEntry : ref.watch(marketEntryProvider),
        dedicatedSearch: dedicatedSearch,
        onArea: () => showAreaPicker(context),
      );
    }
    return ExploreScreen(
      category: discovery.category,
      dedicatedSearch: dedicatedSearch,
      area: discovery.area,
      searchRequests: dedicatedSearch ? 1 : discovery.searchRequests,
      onCategory: ref.read(previewDiscoveryProvider.notifier).browse,
      onVenue: (venue, day) => context.push(
        venueLocation(dedicatedSearch ? '/home' : '/explore', venue, day),
      ),
      saved: ref.watch(savedVenuesProvider),
      toggleSaved: ref.read(savedVenuesProvider.notifier).toggle,
    );
  }
}

class BookingsBranch extends ConsumerWidget {
  const BookingsBranch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(liveMarketProvider)) return const CustomerBookingsScreen();
    final receipt = ref.watch(latestReceiptProvider);
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const _BranchHeading('Bookings', preview: true),
          const SizedBox(height: 16),
          if (receipt == null) ...[
            const Text('Try a demo booking to see your sample ticket here.'),
            const SizedBox(height: 12),
            PrimaryAction(
              'Explore openings',
              onPressed: () {
                ref.read(previewDiscoveryProvider.notifier).browse(null);
                context.go('/explore');
              },
            ),
          ] else
            _SampleBooking(
              receipt,
              onTap: () => context.push('/bookings/ticket'),
            ),
        ],
      ),
    );
  }
}

class AccountBranch extends ConsumerWidget {
  const AccountBranch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final area = ref.watch(previewDiscoveryProvider).area;
    final saved = ref.watch(savedVenuesProvider);
    final appearance = ref.watch(appearanceProvider).value ?? ThemeMode.system;
    if (ref.watch(liveMarketProvider)) return const CustomerAccountScreen();
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const _BranchHeading('Account', preview: true),
          const SizedBox(height: 10),
          const AccountSessionPanel(),
          ListTile(
            leading: const Icon(Icons.bolt_rounded),
            title: const Text('Preview onboarding'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => context.push('/account/onboarding'),
          ),
          ListTile(
            leading: const Icon(Icons.place_outlined),
            title: Text(area),
            subtitle: const Text('Neighbourhood'),
            onTap: () => showAreaPicker(context),
          ),
          ListTile(
            leading: const Icon(Icons.contrast_outlined),
            title: const Text('Appearance'),
            subtitle: Text(themeModeLabel(appearance)),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => chooseTheme(context, ref, appearance),
          ),
          if (ref.watch(apiConfigProvider).configured)
            ListTile(
              leading: const Icon(Icons.network_check),
              title: const Text('Connection diagnostics'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push('/account/connection'),
            ),
          if (saved.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('Saved in this preview', style: type(19, weight: 800)),
            for (final venue in saved)
              ListTile(
                title: Text(venue.name),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push(venueLocation('/account', venue)),
              ),
          ],
        ],
      ),
    );
  }
}

class _BranchHeading extends StatelessWidget {
  const _BranchHeading(this.title, {required this.preview});
  final String title;
  final bool preview;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: type(
            28,
            weight: 800,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ),
      if (preview) const PreviewTag(),
    ],
  );
}

class _SampleBooking extends StatelessWidget {
  const _SampleBooking(this.receipt, {required this.onTap});
  final PreviewReceipt receipt;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final booking = receipt.booking;
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: SizedBox(
                  width: 60,
                  height: 68,
                  child: Photo(booking.venue.photos.first),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      booking.venue.name,
                      style: type(16, weight: 800, color: colors.onSurface),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "${DateFormat('EEE, d MMM').format(booking.date)} · ${booking.slot.label}",
                      style: type(12, color: colors.onSurfaceVariant),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'View sample ticket',
                      style: type(12, color: colors.primary),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: colors.primary),
            ],
          ),
        ),
      ),
    );
  }
}
