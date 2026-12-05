import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/design.dart';
import '../../shared/motion.dart';
import 'category_art.dart';
import 'discovery.dart';
import 'home_campaign.dart';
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

    return _HomeRefresh(
      onRefresh: refresh,
      child: CustomScrollView(
        key: const PageStorageKey('market-home'),
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          CampaignSearchHeader(
            onSearch: () => onExplore(MarketEntry(focusSearch: true)),
            masthead: HomeMasthead(
              area: location,
              onArea: onArea,
              onAccount: onAccount,
              onAlerts: onAlerts,
              unreadAlerts: unread,
            ),
          ),
          SliverToBoxAdapter(
            child: _MarketPromotions(
              promos: [
                (
                  mood: CampaignMood.signature,
                  headline: 'Big plans.\nSmall prices.',
                  detail: 'Good things come last minute.',
                  photo: 'clay-court',
                  label: 'Explore deals',
                  action: () => onExplore(
                    MarketEntry(
                      sort: deals.isEmpty
                          ? MarketSort.soonest
                          : MarketSort.discount,
                    ),
                  ),
                ),
                if (tonightItems.isNotEmpty)
                  (
                    mood: CampaignMood.sports,
                    headline: 'Your evening, sorted.',
                    detail: null,
                    photo: 'football',
                    label: 'Available tonight',
                    action: () => onExplore(
                      MarketEntry(collection: MarketCollection.tonight),
                    ),
                  ),
                if (deals.isNotEmpty)
                  (
                    mood: CampaignMood.salon,
                    headline: 'Discover more. Spend less.',
                    detail: null,
                    photo: 'salon-cut',
                    label: 'See best savings',
                    action: () =>
                        onExplore(MarketEntry(sort: MarketSort.discount)),
                  ),
              ],
            ),
          ),
          if (categories.value case final values? when values.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 9),
                child: Text(
                  "What's your plan today?",
                  style: type(22, weight: 800),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverLayoutBuilder(
                builder: (context, constraints) {
                  final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
                  return SliverGrid.builder(
                    itemCount: values.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: constraints.crossAxisExtent >= 580
                          ? 6
                          : (scale > 1.5 || values.length < 4 ? 3 : 4),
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
                  detail: 'Someone cancelled. You get the deal.',
                  onMore: () => onExplore(
                    MarketEntry(collection: MarketCollection.recovered),
                  ),
                ),
                _MarketShelf(
                  'Nearby experiences',
                  near.value?.items ?? [],
                  vertical: true,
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
                  'Best savings near you',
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
                            'Missed your favourite slot?',
                            style: type(17, weight: 800),
                          ),
                          const SizedBox(height: 5),
                          const Text(
                            'Get notified when a time that works for you opens up.',
                          ),
                          TextButton.icon(
                            onPressed: onSlotAlerts,
                            icon: const Icon(
                              Icons.notifications_outlined,
                              size: 18,
                            ),
                            label: const Text('Create a Slot Alert'),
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
                  for (final offer in uniqueBusinesses(recommendations).take(3))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: MarketOfferCard(
                        offer,
                        key: ValueKey(offer.id),
                        size: MarketCardSize.compact,
                      ),
                    ),
                ],
                const SizedBox(height: 24),
                Text(
                  'Good things come last minute.',
                  style: type(
                    28,
                    weight: 800,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                const Wordmark(compact: true),
              ],
            ),
          ),
        ],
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
  const _MarketShelf(
    this.title,
    this.items, {
    required this.onMore,
    this.vertical = false,
    this.detail,
  });
  final bool vertical;
  final String? detail;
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
          if (detail case final note?)
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Text(
                note,
                style: type(
                  13,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          if (vertical)
            for (final offer in venues.take(4))
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: MarketOfferCard(
                  offer,
                  key: ValueKey(offer.id),
                  size: MarketCardSize.compact,
                ),
              )
          else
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
      onTap: () {
        selectionFeedback(context);
        onTap();
      },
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
          Text(
            category.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: type(12, weight: 800),
          ),
        ],
      ),
    ),
  );
}

typedef _Promotion = ({
  CampaignMood mood,
  String headline,
  String? detail,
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
      LayoutBuilder(
        builder: (context, size) => SizedBox(
          height: widget.promos
              .map(
                (promo) => CampaignHero.heightFor(
                  context,
                  size.maxWidth,
                  promo.headline,
                  promo.detail,
                  promo.label,
                ),
              )
              .reduce((a, b) => a > b ? a : b),
          child: PageView.builder(
            itemCount: widget.promos.length,
            onPageChanged: (page) => setState(() => _page = page),
            itemBuilder: (context, index) {
              final promo = widget.promos[index];
              return Align(
                alignment: Alignment.topCenter,
                child: CampaignHero(
                  mood: promo.mood,
                  headline: promo.headline,
                  detail: promo.detail,
                  photo: promo.photo,
                  label: promo.label,
                  action: promo.action,
                ),
              );
            },
          ),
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
