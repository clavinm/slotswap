import 'category_art.dart' show CategoryButton;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/design.dart';
import '../../shared/ticket_refresh_indicator.dart';

import 'package:go_router/go_router.dart';

import '../location/location_data.dart';
import '../../core/storage/setup_preferences.dart';
import 'festival.dart';
import 'home_masthead.dart';
import 'home_campaign.dart';
import 'voice_search.dart';
import '../../core/networking/api_client.dart';
import '../customer/customer_data.dart';
import 'market_widgets.dart';
import 'marketplace.dart';

class MarketEntry {
  MarketEntry({
    this.focusSearch = false,
    this.voiceQuery,
    this.category,
    this.collection,
    this.sort = MarketSort.soonest,
  });
  final bool focusSearch;
  final String? voiceQuery;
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
  final MarketPlace? location;
  final VoidCallback onArea, onAccount, onAlerts, onSlotAlerts;
  final ValueChanged<MarketEntry> onExplore;

  static const _categoryCampaigns = [
    (
      category: 'Sports courts',
      mood: CampaignMood.sports,
      headline: 'Hit the court',
      label: 'Find courts',
    ),
    (
      category: 'Gaming centres',
      mood: CampaignMood.gaming,
      headline: 'Game on',
      label: 'Find gaming centres',
    ),
    (
      category: 'Salons',
      mood: CampaignMood.salon,
      headline: 'Time for a trim',
      label: 'Find salons',
    ),
    (
      category: 'Studios',
      mood: CampaignMood.studio,
      headline: 'Set the scene',
      label: 'Find studios',
    ),
    (
      category: 'Coworking',
      mood: CampaignMood.coworking,
      headline: 'A desk for the day',
      label: 'Find workspaces',
    ),
    (
      category: 'Fitness',
      mood: CampaignMood.fitness,
      headline: 'Make time to move',
      label: 'Find fitness sessions',
    ),
    (
      category: 'Restaurants',
      mood: CampaignMood.dining,
      headline: 'Go out to eat',
      label: 'Find restaurants',
    ),
    (
      category: 'Hotels',
      mood: CampaignMood.hotel,
      headline: 'Find your next stay',
      label: 'Browse hotels',
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    MarketQuery query({
      MarketSort sort = MarketSort.soonest,
      MarketCollection? collection,
    }) => (
      location: location,
      keyword: '',
      omitted: '',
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
    final localVenues = venuePinsProvider((term: '', origin: location?.point));
    final venues = ref.watch(localVenues).value ?? [];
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
    final festival = ref.watch(activeFestivalProvider);
    final near = ref.watch(nearby);
    final tonightItems =
        ref.watch(tonight.select((value) => value.value?.items)) ?? [];
    final recoveredItems =
        ref.watch(recovered.select((value) => value.value?.items)) ?? [];
    final deals =
        ref.watch(savings.select((value) => value.value?.items)) ?? [];
    final recommendations =
        ref.watch(recommended.select((value) => value.value?.items)) ?? [];
    final categoryPromos = <HomePromotion>[];
    for (final campaign in _categoryCampaigns) {
      final category = categories.value
          ?.where((item) => item.name == campaign.category)
          .firstOrNull;
      if (category == null) continue;
      categoryPromos.add((
        mood: campaign.mood,
        headline: campaign.headline,
        detail: null,
        label: campaign.label,
        action: () => onExplore(MarketEntry(category: category.name)),
      ));
    }
    Future<void> refresh() async {
      final updates = [
        ref.refresh(marketCategoriesProvider.future),
        ref.refresh(festivalProvider.future),
        ref.refresh(localVenues.future),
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

    return TicketRefreshIndicator(
      onRefresh: refresh,
      child: CustomScrollView(
        key: const PageStorageKey('market-home'),
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          CampaignShowcase(
            festival: festival,
            onVoice: () async {
              final query = await showVoiceSearch(
                context,
                ref.read(apiClientProvider),
              );
              if (context.mounted && query != null && query.isNotEmpty) {
                onExplore(MarketEntry(voiceQuery: query));
              }
            },
            onSearch: () => onExplore(MarketEntry(focusSearch: true)),
            masthead: HomeMasthead(
              area: location?.tag.isNotEmpty == true
                  ? location!.tag
                  : location?.name ?? 'Choose location',
              detail: location?.detail,
              onArea: onArea,
              onAccount: onAccount,
              onAlerts: onAlerts,
              unreadAlerts: unread,
            ),
            promos: [
              if (festival != null)
                (
                  mood: CampaignMood.signature,
                  headline: festival.headline,
                  detail: null,
                  label: festival.button,
                  action: () =>
                      onExplore(MarketEntry(category: festival.destination)),
                ),
              (
                mood: CampaignMood.signature,
                headline: 'Big plans.\nSmall prices.',
                detail: 'Good things come last minute.',
                label: deals.isEmpty ? 'Explore openings' : 'Explore deals',
                action: () => onExplore(
                  MarketEntry(
                    sort: deals.isEmpty
                        ? MarketSort.soonest
                        : MarketSort.discount,
                  ),
                ),
              ),
              ...categoryPromos,
            ],
            content: [
              if (categories.value case final values?
                  when values.isNotEmpty) ...[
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
                      final scale =
                          MediaQuery.textScalerOf(context).scale(12) / 12;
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
                    if (venues.isNotEmpty && location != null) ...[
                      Text(
                        'Venues near ${location!.tag.isEmpty ? location!.name : location!.tag}',
                        style: type(22, weight: 800),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height:
                            MediaQuery.textScalerOf(context).scale(16) * 3 + 42,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: venues.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (context, i) {
                            final v = venues[i];
                            return SizedBox(
                              width: 245,
                              child: Card(
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  onTap: () => context.push(
                                    liveVenueLocation(
                                      v.businessId,
                                      branch: v.branchId,
                                    ),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(10),
                                    child: Row(
                                      children: [
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          child: SizedBox.square(
                                            dimension: 46,
                                            child: MarketImage(
                                              v.category,
                                              identity: v.businessId,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                v.place.name,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: type(14, weight: 800),
                                              ),
                                              Text(
                                                '${v.locality} · ${v.km!.toStringAsFixed(1)} km',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: type(
                                                  12,
                                                  color: Theme.of(context)
                                                      .colorScheme
                                                      .onSurfaceVariant,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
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
                        title:
                            'No openings near ${location?.name ?? 'you'} right now',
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
              SliverToBoxAdapter(
                child: SizedBox(height: MediaQuery.paddingOf(context).bottom),
              ),
            ],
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
  Widget build(BuildContext context) => CategoryButton(
    category.name,
    onTap: onTap,
    art: SizedBox(
      width: double.infinity,
      height: 68,
      child: MarketImage(category.name),
    ),
  );
}
