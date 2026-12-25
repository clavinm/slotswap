import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';

import 'catalogue_search.dart';
import 'voice_search.dart';
import '../../core/networking/api_client.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/design.dart';
import '../../shared/ticket_refresh_indicator.dart';
import '../../shared/motion.dart';
import '../../core/storage/setup_preferences.dart';
import 'market_home.dart';
import 'market_widgets.dart';
import 'marketplace.dart';

typedef _FilterSelection = ({
  MarketFilters filters,
  MarketCollection? collection,
});

class MarketExplore extends ConsumerStatefulWidget {
  const MarketExplore({
    super.key,
    required this.location,
    required this.entry,
    required this.onArea,
    this.dedicatedSearch = false,
  });
  final MarketPlace? location;
  final MarketEntry entry;
  final bool dedicatedSearch;
  final VoidCallback onArea;

  @override
  ConsumerState<MarketExplore> createState() => _MarketExploreState();
}

class _MarketExploreState extends ConsumerState<MarketExplore> {
  final _search = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  Timer? _debounce;
  CancelToken? _moreRequest, _suggestRequest;
  String _omitted = '';
  String? _searchId;
  bool _explicitSort = false;
  MarketPage? _additional;
  Object? _moreError;
  MarketFilters _filters = defaultMarketFilters;
  String _keyword = '';
  String? _category;
  MarketCollection? _collection;
  bool _grid = false;

  MarketQuery get _query => (
    location: widget.location,
    keyword: _keyword,
    omitted: _omitted,
    category: _category,
    filters: _filters,
    collection: _collection,
  );

  @override
  void initState() {
    super.initState();
    _applyEntry();
  }

  @override
  void didUpdateWidget(MarketExplore oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.entry != oldWidget.entry) {
      _applyEntry();
    } else if (widget.location != oldWidget.location) {
      _resetPages();
    }
  }

  void _applyEntry() {
    final entry = widget.entry;
    _clear();
    _category = entry.category;
    _collection = entry.collection;
    _filters = (
      date: null,
      minimum: null,
      maximum: null,
      discount: entry.sort == MarketSort.discount ? 1 : 0,
      sort: entry.sort,
      radius: null,
    );
    _resetPages();
    if (entry.voiceQuery case final query?) {
      _search.text = query;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            identical(entry, widget.entry) &&
            _search.text == query) {
          _confirmSearch(query, true);
        }
      });
    } else if (entry.focusSearch) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && identical(entry, widget.entry)) _focus.requestFocus();
      });
    }
  }

  Future<void> _confirmSearch(String q, bool voice) async {
    _submitSearch(q);
    if (q.isEmpty) return;
    try {
      final id = await ref
          .read(apiClientProvider)
          .interpretSearch(q, voice: voice);
      if (mounted && _keyword == q) {
        _searchId = id;
        ref.invalidate(marketFirstPageProvider(_query));
      }
    } on Object catch (_) {}
  }

  void _clear() {
    _debounce?.cancel();
    _search.clear();
    _keyword = '';
    _omitted = '';
    _category = null;
    _collection = null;
    _filters = defaultMarketFilters;
    _explicitSort = false;
  }

  void _resetPages({bool scrollToTop = true}) {
    _moreRequest?.cancel();
    _moreRequest = null;
    _additional = null;
    _moreError = null;
    if (scrollToTop && _scroll.hasClients) _scroll.jumpTo(0);
  }

  void _change(VoidCallback change) => setState(() {
    change();
    _resetPages();
  });

  void _submitSearch(String input) {
    _debounce?.cancel();
    final keyword = input.trim();
    if (keyword != _keyword) {
      _change(() {
        if (!_explicitSort &&
            ((_keyword.isEmpty && _filters.sort == MarketSort.soonest) ||
                (keyword.isEmpty && _filters.sort == MarketSort.relevance))) {
          _filters = (
            date: _filters.date,
            minimum: _filters.minimum,
            maximum: _filters.maximum,
            discount: _filters.discount,
            sort: keyword.isEmpty ? MarketSort.soonest : MarketSort.relevance,
            radius: _filters.radius,
          );
        }
        _keyword = keyword;
        _searchId = null;
        _omitted = '';
      });
    }
  }

  Future<void> _refresh() async {
    _change(() {});
    await ref
        .refresh(marketFirstPageProvider(_query).future)
        .then<void>((_) {}, onError: (Object _, StackTrace _) {});
    ref.invalidate(marketCategoriesProvider);
  }

  Future<void> _loadMore(MarketPage current) async {
    if (_moreRequest != null || current.page >= current.pages) return;
    final query = _query;
    final cancel = CancelToken();
    setState(() {
      _moreRequest = cancel;
      _moreError = null;
    });
    try {
      final next = await ref
          .read(marketRepositoryProvider)
          .search(query, current.page + 1, cancel);
      if (!mounted || _moreRequest != cancel) return;
      final offers = {for (final item in current.items) item.id: item};
      for (final item in next.items) {
        offers[item.id] = item;
      }
      setState(
        () => _additional = (
          items: offers.values.toList(growable: false),
          guide: next.guide,
          intentChips: next.intentChips,
          needsLocation: next.needsLocation,
          correctedQuery: next.correctedQuery,
          total: next.total,
          page: next.page,
          pages: next.pages,
        ),
      );
    } catch (error) {
      if (mounted && _moreRequest == cancel) setState(() => _moreError = error);
    } finally {
      if (mounted && _moreRequest == cancel) {
        setState(() => _moreRequest = null);
      }
    }
  }

  Future<void> _showFilters() async {
    _focus.unfocus();
    _submitSearch(_search.text);
    final selected = await showModalBottomSheet<_FilterSelection>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      sheetAnimationStyle: sheetMotion(context),
      builder: (_) => _MarketFilterSheet(
        selection: (filters: _filters, collection: _collection),
        area: widget.location,
      ),
    );
    if (mounted &&
        selected != null &&
        selected != (filters: _filters, collection: _collection)) {
      _change(() {
        if (_filters.sort != selected.filters.sort) _explicitSort = true;
        _filters = selected.filters;
        _collection = selected.collection;
      });
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _moreRequest?.cancel();
    _search.dispose();
    _suggestRequest?.cancel();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(inventoryRefreshProvider, (_, _) {
      setState(() => _resetPages(scrollToTop: false));
    });
    final result = ref.watch(marketFirstPageProvider(_query));
    final categories = ref.watch(marketCategoriesProvider);
    final page = _additional ?? result.value;
    final cards = page?.items ?? [];
    final colors = Theme.of(context).colorScheme;
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final filterCount = [
      _filters.date != null,
      _filters.minimum != null,
      _filters.maximum != null,
      _filters.discount != defaultMarketFilters.discount,
      _filters.radius != null,
      _filters.sort !=
          (_keyword.isEmpty ? MarketSort.soonest : MarketSort.relevance),
      _collection != null,
    ].where((selected) => selected).length;
    final active = filterCount > 0 || _category != null || _keyword.isNotEmpty;

    return SafeArea(
      bottom: false,
      child: TicketRefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverAppBar(
              pinned: true,
              automaticallyImplyLeading: false,
              titleSpacing: 16,
              backgroundColor: Theme.of(context).scaffoldBackgroundColor,
              toolbarHeight: 66,
              title: CatalogueSearch(
                key: ValueKey(widget.location),
                controller: _search,
                focus: _focus,
                hint: 'Search openings',
                sharedEntry: widget.dedicatedSearch,
                options: {
                  for (final item in categories.value ?? <MarketCategory>[])
                    item.name,
                  for (final offer in cards) ...[
                    offer.business,
                    offer.service,
                    offer.locality,
                  ],
                },
                suggest: (q) async {
                  _suggestRequest?.cancel();
                  _suggestRequest = CancelToken();
                  return ref
                      .read(apiClientProvider)
                      .get(
                        '/api/search/suggestions',
                        (data) {
                          if (data case {'suggestions': final List items}) {
                            return [
                              for (final item in items)
                                if (item case {'label': final String label})
                                  (
                                    label: label,
                                    category: item['category'] as String?,
                                  ),
                            ];
                          }
                          throw const FormatException(
                            'Invalid suggestion list',
                          );
                        },
                        query: {'q': q},
                        cancelToken: _suggestRequest,
                      );
                },
                onVoice: () =>
                    showVoiceSearch(context, ref.read(apiClientProvider)),
                onSuggestion: () => unawaited(
                  ref.read(apiClientProvider).searchEvent('suggestionSelected'),
                ),
                discover: () => ref.read(apiClientProvider).get(
                  '/api/search/trending',
                  (json) {
                    if (json case {
                      'items': final List labels,
                      'source': final String source,
                    }) {
                      return [
                        (
                          title: source == 'trending'
                              ? 'Trending searches'
                              : 'Explore by category',
                          labels: labels.whereType<String>().toList(),
                        ),
                        if ((json as Map)['groups'] case final List groups)
                          for (final group in groups)
                            if (group case {
                              'title': final String title,
                              'labels': final List items,
                            })
                              (
                                title: title,
                                labels: items.whereType<String>().toList(),
                              ),
                      ];
                    }
                    throw const FormatException('Invalid discovery groups');
                  },
                  query: {
                    if (widget.location case final area?) ...{
                      'lat': area.point.latitude,
                      'lng': area.point.longitude,
                    },
                  },
                ),
                onSubmitted: _confirmSearch,
                onChanged: (value) {
                  _debounce?.cancel();
                  if (value.isEmpty) {
                    _submitSearch('');
                    return;
                  }
                  _debounce = Timer(
                    const Duration(milliseconds: 250),
                    () => _submitSearch(value),
                  );
                },
              ),
            ),
            SliverToBoxAdapter(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    ChoiceChip(
                      chipAnimationStyle: chipMotion(context),
                      label: const Text('All'),
                      selected: _category == null,
                      onSelected: (_) {
                        if (_category == null) return;
                        selectionFeedback(context);
                        _change(() => _category = null);
                      },
                    ),
                    for (final item in categories.value ?? <MarketCategory>[])
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: ChoiceChip(
                          chipAnimationStyle: chipMotion(context),
                          label: Text(item.name),
                          selected: _category == item.name,
                          onSelected: (_) {
                            selectionFeedback(context);
                            _change(
                              () => _category = _category == item.name
                                  ? null
                                  : item.name,
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (page?.correctedQuery case final String corrected)
                      TextButton(
                        onPressed: () {
                          _search.text = corrected;
                          _submitSearch(corrected);
                        },
                        child: Text('Showing results for $corrected'),
                      ),
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _showFilters,
                          icon: const Icon(Icons.tune_rounded, size: 18),
                          label: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('Filters'),
                              if (filterCount > 0) ...[
                                const SizedBox(width: 8),
                                Semantics(
                                  label:
                                      '$filterCount active ${filterCount == 1 ? 'filter' : 'filters'}',
                                  excludeSemantics: true,
                                  child: Badge.count(
                                    count: filterCount,
                                    backgroundColor: colors.primary,
                                    textColor: colors.onPrimary,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        TextButton.icon(
                          onPressed: widget.onArea,
                          icon: const Icon(Icons.place_outlined, size: 18),
                          label: Text(
                            widget.location?.name ?? 'Choose location',
                          ),
                        ),
                        if (categories.hasError && result.hasValue)
                          TextButton(
                            onPressed: () =>
                                ref.invalidate(marketCategoriesProvider),
                            child: const Text('Reload categories'),
                          ),
                      ],
                    ),
                    if (page != null && page.intentChips.isNotEmpty)
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final chip in page.intentChips.entries)
                            InputChip(
                              label: Text(chip.value),
                              onDeleted: () => _change(() {
                                _omitted = [
                                  if (_omitted.isNotEmpty) _omitted,
                                  chip.key,
                                ].join(',');
                              }),
                            ),
                        ],
                      ),
                    if (page != null)
                      Row(
                        children: [
                          Expanded(
                            child: Semantics(
                              liveRegion: true,
                              child: Text(
                                '${page.total} ${page.total == 1 ? 'opening' : 'openings'}',
                                style: type(18, weight: 800),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'List view',
                            isSelected: !_grid,
                            onPressed: () => setState(() => _grid = false),
                            icon: const Icon(Icons.view_agenda_outlined),
                            selectedIcon: Icon(
                              Icons.view_agenda_rounded,
                              color: colors.primary,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Grid view',
                            isSelected: _grid,
                            onPressed: () => setState(() => _grid = true),
                            icon: const Icon(Icons.grid_view_outlined),
                            selectedIcon: Icon(
                              Icons.grid_view_rounded,
                              color: colors.primary,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            if (page != null && page.guide.isNotEmpty)
              SliverToBoxAdapter(
                child: ExpansionTile(
                  key: ValueKey((_category, _keyword)),
                  title: const Text('Mangaluru venue guide'),
                  subtitle: const Text(
                    'Check availability directly with these venues.',
                  ),
                  children: [
                    for (final venue in page.guide)
                      ListTile(
                        title: Text(venue.name),
                        subtitle: Text('${venue.area} · ${venue.services}'),
                        trailing: const Icon(Icons.language_rounded),
                        onTap: () => openMarketLink(context, ref, venue.url),
                      ),
                  ],
                ),
              ),
            if (result.isLoading && page == null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: MarketLoading(
                    layout: _grid && textScale <= 1.5
                        ? LoadingLayout.grid
                        : LoadingLayout.listings,
                    label: 'Loading openings',
                  ),
                ),
              ),
            if (result.hasError)
              SliverToBoxAdapter(
                child: MarketStatus(
                  title: 'Openings couldn’t load',
                  detail: marketError(result.error),
                  action: 'Try again',
                  icon: Icons.cloud_off_outlined,
                  onAction: _refresh,
                ),
              ),
            if (page != null && cards.isEmpty)
              SliverToBoxAdapter(
                child: MarketStatus(
                  title: 'No matching openings',
                  detail: page.needsLocation
                      ? 'Choose your location to see nearby openings.'
                      : 'Try a different search, date or neighbourhood.',
                  action: active && !page.needsLocation
                      ? null
                      : 'Change neighbourhood',
                  onAction: active && !page.needsLocation
                      ? null
                      : widget.onArea,
                ),
              ),
            if (cards.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: _grid && textScale <= 1.5
                    ? SliverGrid.builder(
                        itemCount: cards.length,
                        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 240,
                          mainAxisExtent:
                              256 + (textScale - 1).clamp(0.0, .5) * 160,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                        ),
                        itemBuilder: (_, index) => MarketOfferCard(
                          cards[index],
                          onOpen: _keyword.isEmpty
                              ? null
                              : () => unawaited(
                                  ref
                                      .read(apiClientProvider)
                                      .searchEvent(
                                        "resultOpened",
                                        searchId: _searchId,
                                        slot: cards[index].id,
                                      ),
                                ),
                          key: ValueKey(cards[index].id),
                          size: MarketCardSize.grid,
                        ),
                      )
                    : SliverList.separated(
                        itemCount: cards.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (_, index) => MarketOfferCard(
                          cards[index],
                          onOpen: _keyword.isEmpty
                              ? null
                              : () => unawaited(
                                  ref
                                      .read(apiClientProvider)
                                      .searchEvent(
                                        "resultOpened",
                                        searchId: _searchId,
                                        slot: cards[index].id,
                                      ),
                                ),
                          key: ValueKey(cards[index].id),
                        ),
                      ),
              ),
            if (page != null && page.page < page.pages)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      if (_moreError case final error?)
                        Text(marketError(error)),
                      if (_moreRequest != null)
                        const MotionProgress('Loading more openings')
                      else
                        OutlinedButton(
                          onPressed: () => _loadMore(page),
                          child: Text(
                            _moreError == null
                                ? 'Load more openings'
                                : 'Retry loading more',
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 18)),
          ],
        ),
      ),
    );
  }
}

class _MarketFilterSheet extends StatefulWidget {
  const _MarketFilterSheet({required this.selection, required this.area});
  final _FilterSelection selection;
  final MarketPlace? area;

  @override
  State<_MarketFilterSheet> createState() => _MarketFilterSheetState();
}

class _MarketFilterSheetState extends State<_MarketFilterSheet> {
  final _form = GlobalKey<FormState>();
  MarketFilters get _initial => widget.selection.filters;
  late final _min = TextEditingController(text: _initial.minimum?.toString());
  late final _max = TextEditingController(text: _initial.maximum?.toString());
  late MarketSort _sort = _initial.sort;
  late int _discount = _initial.discount;
  late DateTime? _date = _initial.date;
  late double? _radius = _initial.radius;
  late MarketCollection? _collection = widget.selection.collection;

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  Future<void> _chooseDate() async {
    final today = marketToday();
    final date = await showDatePicker(
      context: context,
      firstDate: today,
      lastDate: DateTime(today.year + 1, today.month, today.day),
      initialDate: _date != null && !_date!.isBefore(today) ? _date : today,
      currentDate: today,
    );
    if (mounted && date != null) setState(() => _date = date);
  }

  String? _maximumError(String? value) {
    final min = int.tryParse(_min.text);
    final max = int.tryParse(value ?? '');
    if (min != null && max != null && min > max) return 'Below minimum';
    return null;
  }

  Widget _amount(
    String label,
    TextEditingController controller, {
    String? Function(String?)? validate,
  }) => TextFormField(
    controller: controller,
    keyboardType: TextInputType.number,
    decoration: InputDecoration(
      labelText: label,
      prefixText: '₹',
      border: const OutlineInputBorder(),
    ),
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(8),
    ],
    validator: validate,
  );

  void _apply() {
    if (!_form.currentState!.validate()) return;
    Navigator.pop<_FilterSelection>(context, (
      filters: (
        date: _date,
        minimum: int.tryParse(_min.text),
        maximum: int.tryParse(_max.text),
        sort: _sort,
        discount: _discount,
        radius: _radius,
      ),
      collection: _collection,
    ));
  }

  void _clearFilters() {
    _form.currentState!.reset();
    setState(() {
      _min.clear();
      _max.clear();
      _date = defaultMarketFilters.date;
      _sort = defaultMarketFilters.sort;
      _discount = defaultMarketFilters.discount;
      _radius = defaultMarketFilters.radius;
      _collection = null;
    });
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FractionallySizedBox(
        heightFactor: .84,
        child: Column(
          children: [
            Expanded(
              child: Form(
                key: _form,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text('Filters', style: type(27, weight: 800)),
                        TextButton(
                          onPressed: _clearFilters,
                          child: const Text('Clear all filters'),
                        ),
                      ],
                    ),
                    if (_collection case final collection?)
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: InputChip(
                          label: Text(collection.label),
                          onDeleted: () => setState(() => _collection = null),
                        ),
                      ),
                    const SizedBox(height: 14),
                    Text('Sort by', style: type(16, weight: 800)),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final sort in MarketSort.values)
                          ChoiceChip(
                            label: Text(sort.label),
                            selected: _sort == sort,
                            onSelected: (_) => setState(() => _sort = sort),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text('Appointment date', style: type(16, weight: 800)),
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _chooseDate,
                          icon: const Icon(
                            Icons.calendar_today_outlined,
                            size: 17,
                          ),
                          label: Text(
                            _date == null
                                ? 'Choose a date'
                                : DateFormat('EEE, d MMM').format(_date!),
                          ),
                        ),
                        if (_date != null)
                          TextButton(
                            onPressed: () => setState(() => _date = null),
                            child: const Text('Any date'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text('Price per opening', style: type(16, weight: 800)),
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: _amount('Minimum', _min)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _amount(
                            'Maximum',
                            _max,
                            validate: _maximumError,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text('Minimum discount', style: type(16, weight: 800)),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final value in [0, 1, 10, 20, 30, 40, 50])
                          ChoiceChip(
                            label: Text(switch (value) {
                              0 => 'Any',
                              1 => 'Deals only',
                              _ => '$value%+',
                            }),
                            selected: _discount == value,
                            onSelected: (_) =>
                                setState(() => _discount = value),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Distance from ${widget.area?.name ?? 'selected location'}',
                      style: type(16, weight: 800),
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        ChoiceChip(
                          label: Text(
                            'Default (${defaultRadius(widget.area).toInt()} km)',
                          ),
                          selected: _radius == null,
                          onSelected: (_) => setState(() => _radius = null),
                        ),
                        for (final distance in [1.0, 3.0, 5.0, 10.0, 20.0])
                          ChoiceChip(
                            label: Text('${distance.toInt()} km'),
                            selected: _radius == distance,
                            onSelected: (_) =>
                                setState(() => _radius = distance),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
              child: SizedBox(
                width: double.infinity,
                child: PrimaryAction(
                  'Show openings',
                  icon: Icons.tune_rounded,
                  onPressed: _apply,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
