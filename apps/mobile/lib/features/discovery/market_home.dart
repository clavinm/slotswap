import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/design.dart';
import '../../shared/motion.dart';
import 'category_art.dart';
import 'discovery.dart';
import '../customer/customer_data.dart';
import 'market_widgets.dart';
import 'marketplace.dart';

class MarketEntry {
  MarketEntry({
    this.focusSearch = false,
    this.category,
    this.collection,
    this.sort = MarketSort.soonest,
  });
  final bool focusSearch;
  final String? category;
  final MarketCollection? collection;
  final MarketSort sort;
}

final marketEntryProvider = NotifierProvider<MarketNavigation, MarketEntry>(
  MarketNavigation.new,
);

class MarketNavigation extends Notifier<MarketEntry> {
  @override
  MarketEntry build() => MarketEntry();

  void open(MarketEntry entry) => state = entry;
}

class MarketHome extends ConsumerWidget {
  const MarketHome({
    super.key,
    required this.location,
    required this.onArea,
    required this.onAccount,
    required this.onAlerts,
    required this.onSlotAlerts,
    required this.onExplore,
  });
  final String location;
  final VoidCallback onArea, onAccount, onAlerts, onSlotAlerts;
  final ValueChanged<MarketEntry> onExplore;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    MarketQuery query({
      MarketSort sort = MarketSort.soonest,
      MarketCollection? collection,
    }) => (
      location: location,
      keyword: '',
      category: null,
      filters: (
        date: null,
        minimum: null,
        maximum: null,
        discount: sort == MarketSort.discount ? 1 : 0,
        sort: sort,
        radius: null,
      ),
      collection: collection,
    );
    final nearby = marketFirstPageProvider(query(sort: MarketSort.distance));
    final tonight = marketFirstPageProvider(
      query(collection: MarketCollection.tonight),
    );
    final recovered = marketFirstPageProvider(
      query(collection: MarketCollection.recovered),
    );
    final savings = marketFirstPageProvider(query(sort: MarketSort.discount));
    final recommended = marketFirstPageProvider(query());
    final unread = ref.watch(customerIdProvider) == null
        ? 0
        : ref.watch(
            inboxProvider(1).select(
              (inbox) => inbox.isReloading ? 0 : inbox.value?.unread ?? 0,
            ),
          );
    final categories = ref.watch(marketCategoriesProvider);
    final near = ref.watch(nearby);
    final tonightItems =
        ref.watch(tonight.select((value) => value.value?.items)) ?? [];
    final recoveredItems =
        ref.watch(recovered.select((value) => value.value?.items)) ?? [];
    final deals =
        ref.watch(savings.select((value) => value.value?.items)) ?? [];
    final recommendations =
        ref.watch(recommended.select((value) => value.value?.items)) ?? [];
    Future<void> refresh() async {
      final updates = [
        ref.refresh(marketCategoriesProvider.future),
        for (final shelf in [nearby, tonight, recovered, savings, recommended])
          ref.refresh(shelf.future),
      ];
      await Future.wait(
        updates.map(
          (future) =>
              future.then<void>((_) {}, onError: (Object _, StackTrace _) {}),
        ),
      );
    }

    return SafeArea(
      bottom: false,
      child: _HomeRefresh(
        onRefresh: refresh,
        child: CustomScrollView(
          key: const PageStorageKey('market-home'),
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverAppBar(
              floating: true,
              automaticallyImplyLeading: false,
              primary: false,
              titleSpacing: 20,
              toolbarHeight:
                  MediaQuery.textScalerOf(context).scale(14) > 18 ||
                      MediaQuery.sizeOf(context).width < 350
                  ? 102
                  : 58,
              title: HomeMasthead(
                area: location,
                onArea: onArea,
                onAccount: onAccount,
                onAlerts: onAlerts,
                unreadAlerts: unread,
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              sliver: SliverToBoxAdapter(
                child: MotionEntrance(
                  key: const ValueKey('home-entrance'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 8),
                      _MarketSearch(
                        onTap: () => onExplore(MarketEntry(focusSearch: true)),
                      ),
                      const SizedBox(height: 14),
                      _MarketPromotions(
                        promos: [
                          (
                            headline: 'Good things come last minute.',
                            photo: 'clay-court',
                            label: 'Explore openings',
                            action: () => onExplore(MarketEntry()),
                          ),
                          if (tonightItems.isNotEmpty)
                            (
                              headline: 'Make a plan for tonight.',
                              photo: 'football',
                              label: 'See tonight’s openings',
                              action: () => onExplore(
                                MarketEntry(
                                  collection: MarketCollection.tonight,
                                ),
                              ),
                            ),
                          if (deals.isNotEmpty)
                            (
                              headline: 'Discover more for less.',
                              photo: 'salon-cut',
                              label: 'Find the best savings',
                              action: () => onExplore(
                                MarketEntry(sort: MarketSort.discount),
                              ),
                            ),
                          (
                            headline: 'Waiting for the right slot?',
                            photo: 'gaming-desk',
                            label: 'Set a slot alert',
                            action: onSlotAlerts,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (categories.value case final values? when values.isNotEmpty) ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 9),
                  child: Text('Find your thing', style: type(23, weight: 800)),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                sliver: SliverLayoutBuilder(
                  builder: (context, constraints) {
                    final scale =
                        MediaQuery.textScalerOf(context).scale(12) / 12;
                    return SliverGrid.builder(
                      itemCount: values.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: constraints.crossAxisExtent >= 580
                            ? 4
                            : (scale > 1.6 ? 2 : 3),
                        mainAxisExtent: 68 + 16 + 32 * scale,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                      ),
                      itemBuilder: (context, index) {
                        final category = values[index];
                        return _MarketCategoryTile(
                          category,
                          key: ValueKey(category.id),
                          onTap: () =>
                              onExplore(MarketEntry(category: category.name)),
                        );
                      },
                    );
                  },
                ),
              ),
            ] else if (categories.hasError && near.hasValue)
              SliverToBoxAdapter(
                child: TextButton(
                  onPressed: () => ref.invalidate(marketCategoriesProvider),
                  child: const Text('Reload categories'),
                ),
              ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              sliver: SliverList.list(
                children: [
                  _MarketShelf(
                    MarketCollection.tonight.label,
                    tonightItems,
                    onMore: () => onExplore(
                      MarketEntry(collection: MarketCollection.tonight),
                    ),
                  ),
                  _MarketShelf(
                    MarketCollection.recovered.label,
                    recoveredItems,
                    onMore: () => onExplore(
                      MarketEntry(collection: MarketCollection.recovered),
                    ),
                  ),
                  _MarketShelf(
                    'Nearby experiences',
                    near.value?.items ?? [],
                    onMore: () =>
                        onExplore(MarketEntry(sort: MarketSort.distance)),
                  ),
                  if (near.isLoading && !near.hasValue)
                    const MarketLoading(
                      layout: LoadingLayout.listings,
                      label: 'Loading nearby openings',
                    ),
                  if (near.hasError && !near.hasValue)
                    MarketStatus(
                      title: 'Openings couldn’t load',
                      detail: marketError(near.error),
                      action: 'Try again',
                      icon: Icons.cloud_off_outlined,
                      onAction: refresh,
                    ),
                  if (near.value?.items.isEmpty == true)
                    MarketStatus(
                      title: 'No openings near $location right now',
                      action: 'Change neighbourhood',
                      onAction: onArea,
                    ),
                  _MarketShelf(
                    'Best savings',
                    deals,
                    onMore: () =>
                        onExplore(MarketEntry(sort: MarketSort.discount)),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 18),
                    child: Card(
                      margin: EdgeInsets.zero,
                      elevation: 0,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Get an alert when a slot opens',
                              style: type(17, weight: 800),
                            ),
                            const SizedBox(height: 5),
                            const Text(
                              'Pick the activity, area and time that work for you.',
                            ),
                            TextButton.icon(
                              onPressed: onSlotAlerts,
                              icon: const Icon(
                                Icons.notifications_outlined,
                                size: 18,
                              ),
                              label: const Text('Manage Slot Alerts'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (recommendations.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Text('Coming up near you', style: type(22, weight: 800)),
                    const SizedBox(height: 8),
                    for (final offer in uniqueBusinesses(
                      recommendations,
                    ).take(3))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: MarketOfferCard(
                          offer,
                          key: ValueKey(offer.id),
                          size: MarketCardSize.compact,
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Iterable<MarketOffer> uniqueBusinesses(List<MarketOffer> offers) sync* {
  final seen = <String>{};
  for (final offer in offers) {
    if (seen.add(offer.businessId)) yield offer;
  }
}

class _HomeRefresh extends StatefulWidget {
  const _HomeRefresh({required this.onRefresh, required this.child});
  final Future<void> Function() onRefresh;
  final Widget child;
  @override
  State<_HomeRefresh> createState() => _HomeRefreshState();
}

class _HomeRefreshState extends State<_HomeRefresh> {
  RefreshIndicatorStatus? status;
  @override
  Widget build(BuildContext context) {
    final active =
        status != null &&
        status != RefreshIndicatorStatus.canceled &&
        status != RefreshIndicatorStatus.done;
    return Stack(
      children: [
        RefreshIndicator.noSpinner(
          onRefresh: widget.onRefresh,
          semanticsLabel: 'Refresh openings',
          onStatusChange: (next) {
            if (mounted) setState(() => status = next);
          },
          child: widget.child,
        ),
        if (active)
          Positioned(
            top: 8,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Center(
                child: Semantics(
                  liveRegion: true,
                  label: status == RefreshIndicatorStatus.refresh
                      ? 'Refreshing openings'
                      : 'Pull to refresh',
                  child: MotionEntrance(
                    child: Material(
                      color: Theme.of(context).colorScheme.surface,
                      elevation: 3,
                      shape: const CircleBorder(),
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: TicketMark(
                          size: 28,
                          progress: status == RefreshIndicatorStatus.drag
                              ? .35
                              : 1,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _MarketShelf extends StatelessWidget {
  const _MarketShelf(this.title, this.items, {required this.onMore});
  final String title;
  final List<MarketOffer> items;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final venues = uniqueBusinesses(items).toList(growable: false);
    final extraHeight =
        100 *
        (MediaQuery.textScalerOf(context).scale(14) / 14 - 1).clamp(0.0, 2.0);
    return Padding(
      padding: const EdgeInsets.only(top: 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: type(21, weight: 800))),
              TextButton(onPressed: onMore, child: const Text('See all')),
            ],
          ),
          SizedBox(
            height: 302 + extraHeight,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: venues.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) => SizedBox(
                key: ValueKey(venues[index].id),
                width: 230,
                child: MarketOfferCard(venues[index]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MarketCategoryTile extends StatelessWidget {
  const _MarketCategoryTile(this.category, {super.key, required this.onTap});
  final MarketCategory category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              height: 68,
              width: double.infinity,
              child: CategoryArt(
                category.name,
                fallback: MarketImage(category.name),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(category.name, style: type(12, weight: 800)),
        ],
      ),
    ),
  );
}

class _MarketSearch extends StatefulWidget {
  const _MarketSearch({required this.onTap});
  final VoidCallback onTap;

  @override
  State<_MarketSearch> createState() => _MarketSearchState();
}

class _MarketSearchState extends State<_MarketSearch> {
  static const prompts = [
    'Search courts, salons and more',
    'Football turfs near you',
    'Badminton courts tonight',
    'Salon deals today',
    'Gaming sessions',
  ];
  Timer? _rotation;
  int _index = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _rotation?.cancel();
    if (TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context)) {
      _rotation = Timer.periodic(
        const Duration(seconds: 4),
        (_) => setState(() => _index = (_index + 1) % prompts.length),
      );
    }
  }

  @override
  void dispose() {
    _rotation?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      SearchEntry(onTap: widget.onTap, prompt: prompts[_index]);
}

typedef _Promotion = ({
  String headline,
  String photo,
  String label,
  VoidCallback action,
});

class _MarketPromotions extends StatefulWidget {
  const _MarketPromotions({required this.promos});
  final List<_Promotion> promos;

  @override
  State<_MarketPromotions> createState() => _MarketPromotionsState();
}

class _MarketPromotionsState extends State<_MarketPromotions> {
  int _page = 0;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      SizedBox(
        height:
            176 +
            105 *
                (MediaQuery.textScalerOf(context).scale(14) / 14 - 1).clamp(
                  0.0,
                  2.0,
                ),
        child: PageView.builder(
          itemCount: widget.promos.length,
          onPageChanged: (value) => setState(() => _page = value),
          itemBuilder: (context, index) {
            final promo = widget.promos[index];
            return ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Photo(promo.photo, alignment: Alignment.centerRight),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Color(0xff26170f),
                          Color(0xd9332317),
                          Color(0x301b1410),
                        ],
                        stops: [0, .52, 1],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Flexible(
                          child: Text(
                            promo.headline,
                            style: type(30, weight: 800, color: cream),
                          ),
                        ),
                        const SizedBox(height: 8),
                        FilledButton(
                          onPressed: promo.action,
                          style: FilledButton.styleFrom(
                            backgroundColor: orange,
                            foregroundColor: ink,
                          ),
                          child: Text(
                            promo.label,
                            style: type(12, weight: 800),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
      if (widget.promos.length > 1)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Semantics(
            label:
                'Promotion ${_page.clamp(0, widget.promos.length - 1) + 1} of ${widget.promos.length}',
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < widget.promos.length; i++)
                  AnimatedContainer(
                    duration: motionDuration(context, responseMotion),
                    curve: motionCurve,
                    width: i == _page ? 15 : 5,
                    height: 5,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: i == _page
                          ? orange
                          : Theme.of(context).colorScheme.outlineVariant,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
              ],
            ),
          ),
        ),
    ],
  );
}
