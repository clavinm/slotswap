import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/design.dart';
import '../../shared/motion.dart';
import 'market_home.dart';
import 'market_widgets.dart';
import 'marketplace.dart';

class MarketExplore extends ConsumerStatefulWidget {
  const MarketExplore({
    super.key,
    required this.location,
    required this.entry,
    required this.onArea,
  });
  final String location;
  final MarketEntry entry;
  final VoidCallback onArea;

  @override
  ConsumerState<MarketExplore> createState() => _MarketExploreState();
}

class _MarketExploreState extends ConsumerState<MarketExplore> {
  final _search = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  Timer? _debounce;
  CancelToken? _moreRequest;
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
    if (entry.focusSearch) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && identical(entry, widget.entry)) _focus.requestFocus();
      });
    }
  }

  void _clear() {
    _debounce?.cancel();
    _search.clear();
    _keyword = '';
    _category = null;
    _collection = null;
    _filters = defaultMarketFilters;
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
    if (keyword != _keyword) _change(() => _keyword = keyword);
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
    final selected = await showModalBottomSheet<MarketFilters>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      sheetAnimationStyle: sheetMotion(context),
      builder: (_) =>
          _MarketFilterSheet(filters: _filters, area: widget.location),
    );
    if (mounted && selected != null && selected != _filters) {
      _change(() => _filters = selected);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _moreRequest?.cancel();
    _search.dispose();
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
    final active =
        _filters != defaultMarketFilters ||
        _category != null ||
        _keyword.isNotEmpty ||
        _collection != null;
    final day = _filters.date;
    final filterLabels = [
      if (_category case final name?) name,
      if (_collection case final collection?) collection.label,
      if (day != null) DateFormat('EEE, d MMM').format(day),
      if (_filters.minimum case final min?) 'From ${marketMoney(min * 100)}',
      if (_filters.maximum case final max?) 'Up to ${marketMoney(max * 100)}',
      if (_filters.discount > 0) '${_filters.discount}% off or more',
      if (_filters.radius case final radius?)
        '${radius.toStringAsFixed(0)} km radius',
      if (_filters.sort != MarketSort.soonest) _filters.sort.label,
    ];

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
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
              title: TextField(
                controller: _search,
                focusNode: _focus,
                textInputAction: TextInputAction.search,
                inputFormatters: [LengthLimitingTextInputFormatter(100)],
                onSubmitted: _submitSearch,
                onChanged: (value) {
                  _debounce?.cancel();
                  _debounce = Timer(
                    const Duration(milliseconds: 300),
                    () => _submitSearch(value),
                  );
                },
                decoration: InputDecoration(
                  hintText: 'Search openings',
                  prefixIcon: const Icon(Icons.search_rounded),
                  filled: true,
                  fillColor: colors.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: colors.outlineVariant),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: colors.outlineVariant),
                  ),
                  suffixIcon: ListenableBuilder(
                    listenable: _search,
                    builder: (_, _) => _search.text.isEmpty
                        ? const SizedBox.shrink()
                        : IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () {
                              _search.clear();
                              _submitSearch('');
                            },
                          ),
                  ),
                ),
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
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _showFilters,
                          icon: const Icon(Icons.tune_rounded, size: 18),
                          label: const Text('Filters'),
                        ),
                        TextButton.icon(
                          onPressed: widget.onArea,
                          icon: const Icon(Icons.place_outlined, size: 18),
                          label: Text(widget.location),
                        ),
                        if (categories.hasError && result.hasValue)
                          TextButton(
                            onPressed: () =>
                                ref.invalidate(marketCategoriesProvider),
                            child: const Text('Reload categories'),
                          ),
                      ],
                    ),
                    if (filterLabels.isNotEmpty)
                      Wrap(
                        spacing: 6,
                        children: [
                          for (final label in filterLabels)
                            Chip(
                              label: Text(label),
                              visualDensity: VisualDensity.compact,
                            ),
                        ],
                      ),
                    if (active)
                      TextButton(
                        onPressed: () => _change(_clear),
                        child: const Text('Clear all filters'),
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
                  detail: 'Try a different search, date or neighbourhood.',
                  action: active ? null : 'Change neighbourhood',
                  onAction: active ? null : widget.onArea,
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
                          key: ValueKey(cards[index].id),
                          size: MarketCardSize.grid,
                        ),
                      )
                    : SliverList.separated(
                        itemCount: cards.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (_, index) => MarketOfferCard(
                          cards[index],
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
  const _MarketFilterSheet({required this.filters, required this.area});
  final MarketFilters filters;
  final String area;

  @override
  State<_MarketFilterSheet> createState() => _MarketFilterSheetState();
}

class _MarketFilterSheetState extends State<_MarketFilterSheet> {
  final _form = GlobalKey<FormState>();
  late final _min = TextEditingController(
    text: widget.filters.minimum?.toString(),
  );
  late final _max = TextEditingController(
    text: widget.filters.maximum?.toString(),
  );
  late MarketSort _sort = widget.filters.sort;
  late int _discount = widget.filters.discount;
  late DateTime? _date = widget.filters.date;
  late double? _radius = widget.filters.radius;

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
    Navigator.pop<MarketFilters>(context, (
      date: _date,
      minimum: int.tryParse(_min.text),
      maximum: int.tryParse(_max.text),
      sort: _sort,
      discount: _discount,
      radius: _radius,
    ));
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
                    Text('Filters', style: type(27, weight: 800)),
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
                      'Distance from ${widget.area}',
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
                child: PrimaryAction('Show openings', onPressed: _apply),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
