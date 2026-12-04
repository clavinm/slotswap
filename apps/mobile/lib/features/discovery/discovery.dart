import 'package:material_ui/material_ui.dart';

import '../../preview/fixtures.dart';
import '../../shared/design.dart';
import '../../shared/motion.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.area,
    required this.onArea,
    required this.onAccount,
    required this.onSearch,
    required this.onExplore,
    required this.onVenue,
    required this.saved,
    required this.toggleSaved,
  });
  final String area;
  final VoidCallback onArea, onAccount, onSearch;
  final ValueChanged<Category?> onExplore;
  final ValueChanged<Venue> onVenue, toggleSaved;
  final Set<Venue> saved;

  @override
  Widget build(BuildContext context) {
    final nearby = area == 'Mangaluru'
        ? venues
        : venues.where((venue) => venue.area == area).toList();
    return SafeArea(
      bottom: false,
      child: ListView(
        key: const PageStorageKey('home'),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        children: [
          HomeMasthead(area: area, onArea: onArea, onAccount: onAccount),
          const SizedBox(height: 10),
          SearchEntry(onTap: onSearch),
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Align(alignment: Alignment.centerLeft, child: PreviewTag()),
          ),
          const SizedBox(height: 16),
          _HomeFeature(onTap: () => onVenue(nearby.first), venue: nearby.first),
          const SizedBox(height: 23),
          Text('Find your thing', style: type(23, weight: 800)),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final category in Category.values)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: category == Category.values.last ? 0 : 8,
                    ),
                    child: _CategoryTile(category, () => onExplore(category)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: Text('Openings near you', style: type(23, weight: 800)),
              ),
              TextButton(
                onPressed: () => onExplore(null),
                child: const Text('See all'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          for (final venue in nearby)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: DealTile(
                venue,
                horizontal: true,
                saved: saved.contains(venue),
                onOpen: () => onVenue(venue),
                onSave: () => toggleSaved(venue),
              ),
            ),
        ],
      ),
    );
  }
}

class HomeMasthead extends StatelessWidget {
  const HomeMasthead({
    super.key,
    required this.area,
    required this.onArea,
    required this.onAccount,
    this.onAlerts,
    this.unreadAlerts = 0,
  });

  final String area;
  final VoidCallback onArea, onAccount;
  final VoidCallback? onAlerts;
  final int unreadAlerts;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final live = onAlerts != null;
      final stacked =
          live &&
          (constraints.maxWidth < 310 ||
              MediaQuery.textScalerOf(context).scale(14) > 18);
      final label = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (area != 'Mangaluru')
                  Text(
                    'Mangaluru',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: type(
                      11,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                Text(
                  area,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: type(14, weight: 800),
                ),
              ],
            ),
          ),
          const SizedBox(width: 3),
          const Icon(Icons.keyboard_arrow_down_rounded, size: 17),
        ],
      );
      final style = TextButton.styleFrom(
        minimumSize: const Size(0, 48),
        padding: EdgeInsets.symmetric(horizontal: live ? 4 : 8),
      );
      final location = ConstrainedBox(
        constraints: BoxConstraints(maxWidth: live && !stacked ? 112 : 168),
        child: live && !stacked
            ? TextButton(onPressed: onArea, style: style, child: label)
            : TextButton.icon(
                onPressed: onArea,
                style: style,
                icon: const Icon(Icons.place_outlined, size: 19),
                label: label,
              ),
      );
      final header = Row(
        children: [
          Expanded(child: Wordmark(compact: live && !stacked)),
          if (!stacked) ...[const SizedBox(width: 4), location],
          if (live)
            IconButton(
              onPressed: onAlerts,
              tooltip: unreadAlerts > 0
                  ? 'Notifications, $unreadAlerts unread'
                  : 'Notifications',
              icon: Badge.count(
                count: unreadAlerts,
                isLabelVisible: unreadAlerts > 0,
                child: const Icon(Icons.notifications_none_rounded),
              ),
            ),
          IconButton(
            onPressed: onAccount,
            tooltip: 'Open account',
            icon: const Icon(Icons.person_outline_rounded),
          ),
        ],
      );
      if (!stacked) return header;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [header, location],
      );
    },
  );
}

class SearchEntry extends StatelessWidget {
  const SearchEntry({
    super.key,
    required this.onTap,
    this.prompt = 'Search courts, salons and more',
  });
  final String prompt;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: c.surface,
            border: Border.all(color: c.outlineVariant),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Icon(Icons.search_rounded, color: c.onSurface, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: AnimatedSwitcher(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 150),
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.centerLeft,
                    children: [...previous, if (current != null) current],
                  ),
                  child: Text(
                    prompt,
                    key: ValueKey(prompt),
                    style: type(13, color: c.onSurfaceVariant),
                  ),
                ),
              ),
              Icon(Icons.arrow_forward_rounded, color: c.primary, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeFeature extends StatelessWidget {
  const _HomeFeature({required this.onTap, required this.venue});
  final VoidCallback onTap;
  final Venue venue;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(19),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(19),
        child: Stack(
          children: [
            Positioned.fill(
              child: Photo(
                venue.photos.first,
                alignment: Alignment.centerRight,
              ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    stops: const [0.04, .57, 1],
                    colors: [
                      court,
                      court.withValues(alpha: .78),
                      court.withValues(alpha: .12),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 21, 18, 17),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Good things come\nlast minute.',
                    style: type(34, height: 1.02, weight: 800, color: cream),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    'Book a local opening for less.',
                    style: type(12, color: const Color(0xffd5e2d6)),
                  ),
                  const SizedBox(height: 15),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: orange,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 8,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              'See this opening',
                              style: type(12, weight: 800, color: ink),
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Icon(
                            Icons.north_east_rounded,
                            size: 14,
                            color: ink,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile(this.category, this.onTap);
  final Category category;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 1.55,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Photo(category.photo),
            ),
          ),
          const SizedBox(height: 5),
          Text(category.label, style: type(12, weight: 800)),
        ],
      ),
    ),
  );
}

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({
    super.key,
    required this.category,
    required this.area,
    required this.searchRequests,
    required this.onCategory,
    required this.onVenue,
    required this.saved,
    required this.toggleSaved,
  });
  final Category? category;
  final String area;
  final int searchRequests;
  final ValueChanged<Category?> onCategory;
  final void Function(Venue, int) onVenue;
  final ValueChanged<Venue> toggleSaved;
  final Set<Venue> saved;
  @override
  State<ExploreScreen> createState() => _ExploreState();
}

class _ExploreState extends State<ExploreScreen> {
  final searchField = TextEditingController();
  final searchFocus = FocusNode();
  String sort = 'Nearest';
  int? maxPrice, day, minDiscount;
  bool grid = false;

  @override
  void didUpdateWidget(covariant ExploreScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.searchRequests != oldWidget.searchRequests) {
      searchFocus.requestFocus();
    }
  }

  @override
  void dispose() {
    searchField.dispose();
    searchFocus.dispose();
    super.dispose();
  }

  void clearFilters() {
    searchField.clear();
    widget.onCategory(null);
    setState(() {
      maxPrice = null;
      day = null;
      minDiscount = null;
      sort = 'Nearest';
    });
  }

  Future<void> filters() async {
    searchFocus.unfocus();
    var localSort = sort;
    var localMax = maxPrice;
    var localDay = day;
    var localDiscount = minDiscount;
    final changed = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      sheetAnimationStyle: sheetMotion(context),
      builder: (context) => StatefulBuilder(
        builder: (context, update) => SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * .84,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                    children: [
                      Text('Filters', style: type(26, weight: 800)),
                      const SizedBox(height: 16),
                      Text('Sort by', style: type(14)),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final option in [
                            'Nearest',
                            'Lowest price',
                            'Biggest savings',
                          ])
                            ChoiceChip(
                              label: Text(option),
                              selected: localSort == option,
                              onSelected: (_) =>
                                  update(() => localSort = option),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text('Appointment date', style: type(14)),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final offset in <int?>[
                              null,
                              0,
                              1,
                              2,
                              3,
                              4,
                              5,
                              6,
                            ])
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(
                                    offset == null
                                        ? 'Any day'
                                        : dateLabel(offset),
                                  ),
                                  selected: localDay == offset,
                                  onSelected: (_) =>
                                      update(() => localDay = offset),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text('Maximum price', style: type(14)),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final limit in <int?>[null, 500, 1000])
                            ChoiceChip(
                              label: Text(
                                limit == null ? 'Any price' : money(limit),
                              ),
                              selected: localMax == limit,
                              onSelected: (_) => update(() => localMax = limit),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text('Minimum discount', style: type(14)),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final discount in <int?>[null, 20, 30, 40])
                            ChoiceChip(
                              label: Text(
                                discount == null
                                    ? 'Any discount'
                                    : '$discount%',
                              ),
                              selected: localDiscount == discount,
                              onSelected: (_) =>
                                  update(() => localDiscount = discount),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  child: PrimaryAction(
                    'Show openings',
                    onPressed: () => Navigator.pop(context, true),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (changed == true && mounted) {
      setState(() {
        sort = localSort;
        maxPrice = localMax;
        day = localDay;
        minDiscount = localDiscount;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final query = searchField.text.trim().toLowerCase();
    final activeFilters = [
      if (day != null) dateLabel(day!),
      if (maxPrice != null) 'Up to ${money(maxPrice!)}',
      if (minDiscount != null) '$minDiscount% or more',
      if (sort != 'Nearest') sort,
    ];
    final matches =
        venues
            .where(
              (venue) =>
                  (widget.category == null ||
                      widget.category == venue.category) &&
                  (widget.area == 'Mangaluru' || widget.area == venue.area) &&
                  (maxPrice == null || venue.price <= maxPrice!) &&
                  (minDiscount == null ||
                      (venue.original - venue.price) * 100 >=
                          minDiscount! * venue.original) &&
                  '${venue.name} ${venue.area} ${venue.service} ${venue.category.label}'
                      .toLowerCase()
                      .contains(query),
            )
            .toList()
          ..sort(
            (a, b) => switch (sort) {
              'Lowest price' => a.price.compareTo(b.price),
              'Biggest savings' => (b.original - b.price).compareTo(
                a.original - a.price,
              ),
              _ => a.distance.compareTo(b.distance),
            },
          );
    final compactGrid =
        grid &&
        MediaQuery.sizeOf(context).width > 350 &&
        MediaQuery.textScalerOf(context).scale(14) < 19;
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 7),
            child: Row(
              children: [
                Expanded(child: Text('Explore', style: type(33, weight: 800))),
                const PreviewTag(),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: searchField,
                    focusNode: searchFocus,
                    autofocus: widget.searchRequests != 0,
                    onChanged: (_) => setState(() {}),
                    textInputAction: TextInputAction.search,
                    style: type(14),
                    decoration: InputDecoration(
                      labelText: 'Find a venue or service',
                      floatingLabelBehavior: FloatingLabelBehavior.never,
                      prefixIcon: const Icon(Icons.search_rounded, size: 21),
                      filled: true,
                      fillColor: c.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(13),
                        borderSide: BorderSide(color: c.outlineVariant),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(13),
                        borderSide: BorderSide(color: c.outlineVariant),
                      ),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.outlined(
                  onPressed: filters,
                  tooltip: 'Filters',
                  isSelected: activeFilters.isNotEmpty,
                  selectedIcon: const Icon(Icons.filter_alt_rounded, size: 21),
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  icon: const Icon(Icons.tune_rounded, size: 21),
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 2),
            child: Row(
              children: [
                for (final category in <Category?>[null, ...Category.values])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(category?.label ?? 'All'),
                      selected: widget.category == category,
                      onSelected: (_) => widget.onCategory(category),
                      showCheckmark: false,
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: CustomScrollView(
              key: const PageStorageKey('explore'),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${matches.length} ${matches.length == 1 ? 'opening' : 'openings'}${widget.area == 'Mangaluru' ? '' : ' in ${widget.area}'}',
                            style: type(17, weight: 800),
                          ),
                        ),
                        if (activeFilters.isNotEmpty ||
                            widget.category != null ||
                            query.isNotEmpty)
                          TextButton(
                            onPressed: clearFilters,
                            child: const Text('Clear filters'),
                          ),
                        IconButton(
                          tooltip: grid ? 'List view' : 'Grid view',
                          onPressed: () => setState(() => grid = !grid),
                          icon: Icon(
                            grid
                                ? Icons.view_agenda_outlined
                                : Icons.grid_view_rounded,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (activeFilters.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
                      child: Wrap(
                        spacing: 6,
                        children: [
                          for (final label in activeFilters)
                            ActionChip(label: Text(label), onPressed: filters),
                        ],
                      ),
                    ),
                  ),
                if (matches.isEmpty)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: Text(
                          'No openings match. Try another search or filter.',
                        ),
                      ),
                    ),
                  ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 2, 20, 16),
                  sliver: compactGrid
                      ? SliverGrid.builder(
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                mainAxisExtent: 246,
                                crossAxisSpacing: 8,
                                mainAxisSpacing: 8,
                              ),
                          itemCount: matches.length,
                          itemBuilder: (context, index) =>
                              buildDeal(matches[index], compact: true),
                        )
                      : SliverList.builder(
                          itemCount: matches.length,
                          itemBuilder: (context, index) => Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: buildDeal(matches[index]),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget buildDeal(Venue venue, {bool compact = false}) => DealTile(
    venue,
    compact: compact,
    day: day ?? 0,
    saved: widget.saved.contains(venue),
    onSave: () => widget.toggleSaved(venue),
    onOpen: () => widget.onVenue(venue, day ?? 0),
  );
}

class DealTile extends StatelessWidget {
  const DealTile(
    this.venue, {
    super.key,
    required this.saved,
    required this.onOpen,
    required this.onSave,
    this.horizontal = false,
    this.compact = false,
    this.day = 0,
  });
  final Venue venue;
  final bool saved, horizontal, compact;
  final int day;
  final VoidCallback onOpen, onSave;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final info = Padding(
      padding: const EdgeInsets.all(11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            venue.name,
            maxLines: horizontal || compact ? 2 : null,
            overflow: horizontal || compact ? TextOverflow.ellipsis : null,
            style: type(compact ? 14 : 17, weight: 800),
          ),
          const SizedBox(height: 4),
          Text(
            '${venue.area} · ${venue.distance} km',
            style: type(11, color: c.onSurfaceVariant),
          ),
          if (!compact) ...[
            const SizedBox(height: 7),
            Text('${dateLabel(day)} · 6:00 PM', style: type(12, weight: 750)),
          ],
          const SizedBox(height: 5),
          Wrap(
            spacing: 7,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(money(venue.price), style: type(18, weight: 800)),
              Text(
                money(venue.original),
                style: type(
                  11,
                  color: c.onSurfaceVariant,
                ).copyWith(decoration: TextDecoration.lineThrough),
              ),
            ],
          ),
        ],
      ),
    );
    final photo = Stack(
      children: [
        Positioned.fill(child: Photo(venue.photos.first)),
        Positioned(
          left: 8,
          bottom: 8,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
            decoration: BoxDecoration(
              color: court,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              'Save ${money(venue.original - venue.price)}',
              style: type(10, color: cream, weight: 800),
            ),
          ),
        ),
        Positioned(
          right: 4,
          top: 4,
          child: IconButton(
            tooltip: saved ? 'Remove from saved' : 'Save venue',
            onPressed: onSave,
            style: IconButton.styleFrom(
              backgroundColor: cream,
              foregroundColor: saved ? const Color(0xffa83514) : ink,
            ),
            icon: Icon(
              saved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              size: 20,
            ),
          ),
        ),
      ],
    );
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: c.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: horizontal
            ? Row(
                children: [
                  SizedBox(width: 112, height: 118, child: photo),
                  Expanded(child: info),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AspectRatio(aspectRatio: compact ? 1.35 : 1.9, child: photo),
                  info,
                ],
              ),
      ),
    );
  }
}
