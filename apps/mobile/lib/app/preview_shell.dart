import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../core/config/api_config.dart';
import '../features/auth/account_session_panel.dart';
import '../features/auth/auth_session.dart';
import '../features/checkout/live_checkout_data.dart';
import '../features/discovery/discovery.dart';
import '../features/discovery/market_explore.dart';
import '../features/discovery/market_home.dart';
import '../features/discovery/market_widgets.dart';
import '../features/discovery/marketplace.dart';
import '../features/location/location_picker.dart';
import '../preview/fixtures.dart';
import '../preview/preview_state.dart';
import '../shared/design.dart';
import 'app_router.dart';

class PreviewShell extends StatelessWidget {
  const PreviewShell(this.navigation, {super.key});
  final StatefulNavigationShell navigation;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final reduced = MediaQuery.disableAnimationsOf(context);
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
            minimum: const EdgeInsets.fromLTRB(8, 3, 8, 4),
            child: Row(
              children: [
                for (final (i, item) in [
                  ('Home', Icons.home_outlined, Icons.home_rounded),
                  ('Explore', Icons.explore_outlined, Icons.explore_rounded),
                  (
                    'Bookings',
                    Icons.confirmation_number_outlined,
                    Icons.confirmation_number_rounded,
                  ),
                  (
                    'Account',
                    Icons.person_outline_rounded,
                    Icons.person_rounded,
                  ),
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
                                duration: reduced
                                    ? Duration.zero
                                    : const Duration(milliseconds: 150),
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
                                child: Icon(
                                  i == tab ? item.$3 : item.$2,
                                  size: 21,
                                  color: i == tab
                                      ? c.primary
                                      : c.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                item.$1,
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
        onExplore: (entry) {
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
        ref.read(previewDiscoveryProvider.notifier).search();
        context.go('/explore');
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
  const ExploreBranch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final discovery = ref.watch(previewDiscoveryProvider);
    if (ref.watch(liveMarketProvider)) {
      return MarketExplore(
        location: discovery.area,
        entry: ref.watch(marketEntryProvider),
        onArea: () => showAreaPicker(context),
      );
    }
    return ExploreScreen(
      category: discovery.category,
      area: discovery.area,
      searchRequests: discovery.searchRequests,
      onCategory: ref.read(previewDiscoveryProvider.notifier).browse,
      onVenue: (venue, day) =>
          context.push(venueLocation('/explore', venue, day)),
      saved: ref.watch(savedVenuesProvider),
      toggleSaved: ref.read(savedVenuesProvider.notifier).toggle,
    );
  }
}

class BookingsBranch extends ConsumerWidget {
  const BookingsBranch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final receipt = ref.watch(latestReceiptProvider);
    final live = ref.watch(liveMarketProvider);
    final origin = ref.watch(apiConfigProvider).origin;
    final customer = ref.watch(authSessionProvider).value;
    final latest = live && customer != null
        ? ref.watch(latestCheckoutProvider(customer.id)).value
        : null;
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _BranchHeading('Bookings', preview: !live),
          const SizedBox(height: 16),
          if (latest != null) ...[
            PrimaryAction(
              'Open latest booking',
              onPressed: () => context.push('/reservation/$latest/details'),
            ),
            const SizedBox(height: 12),
          ],
          if (receipt == null) ...[
            Text(
              live
                  ? 'View and manage existing bookings on SlotSwap web.'
                  : 'Try a demo booking to see your sample ticket here.',
            ),
            const SizedBox(height: 12),
            PrimaryAction(
              live && origin != null
                  ? 'Open My bookings on the web'
                  : 'Explore openings',
              onPressed: () {
                if (live && origin != null) {
                  openMarketLink(
                    context,
                    ref,
                    origin.replace(path: '/workspace/customer'),
                  );
                  return;
                }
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
    final live = ref.watch(liveMarketProvider);
    final marketSaved = ref.watch(marketSavedProvider);
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _BranchHeading('Account', preview: !live),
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
          if (ref.watch(apiConfigProvider).configured)
            ListTile(
              leading: const Icon(Icons.network_check),
              title: const Text('Connection diagnostics'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push('/account/connection'),
            ),
          if (live && marketSaved.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('Saved this session', style: type(19, weight: 800)),
            const SizedBox(height: 8),
            for (final venue in marketSaved.values)
              ListTile(
                title: Text(venue.name),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push(
                  liveVenueLocation(
                    venue.id,
                    branch: venue.branch,
                    slot: venue.slot,
                  ),
                ),
              ),
          ],
          if (!live && saved.isNotEmpty) ...[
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
      Expanded(child: Text(title, style: type(32, weight: 800))),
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
                    Text(booking.venue.name, style: type(16, weight: 800)),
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
