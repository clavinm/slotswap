import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/discovery/market_explore.dart';
import '../features/discovery/market_home.dart';
import '../features/location/location_picker.dart';
import 'glass_navigation_bar.dart';

class SlotSwapShell extends StatelessWidget {
  const SlotSwapShell(this.navigation, {super.key, required this.isHomeFeed});
  final StatefulNavigationShell navigation;
  final bool isHomeFeed;

  @override
  Widget build(BuildContext context) {
    final tab = navigation.currentIndex;
    return PopScope(
      canPop: tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && tab != 0) navigation.goBranch(0);
      },
      child: Scaffold(
        extendBody: isHomeFeed,
        body: navigation,
        bottomNavigationBar: GlassNavigationBar(
          selected: tab,
          blurBackground: isHomeFeed,
          onSelected: (index) {
            FocusManager.instance.primaryFocus?.unfocus();
            navigation.goBranch(index);
          },
        ),
      ),
    );
  }
}

class HomeBranch extends ConsumerWidget {
  const HomeBranch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final location = ref.watch(marketAreaProvider);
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
}

class ExploreBranch extends ConsumerWidget {
  const ExploreBranch({super.key, this.dedicatedSearch = false});
  final bool dedicatedSearch;
  static final _searchEntry = MarketEntry(focusSearch: true);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MarketExplore(
      location: ref.watch(marketAreaProvider),
      entry: dedicatedSearch ? _searchEntry : ref.watch(marketEntryProvider),
      dedicatedSearch: dedicatedSearch,
      onArea: () => showAreaPicker(context),
    );
  }
}
