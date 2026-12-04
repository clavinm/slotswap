import 'package:material_ui/material_ui.dart';

import '../../preview/fixtures.dart';
import '../../shared/design.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.area,
    required this.onArea,
    required this.onAccount,
    required this.onExplore,
    required this.onVenue,
    required this.saved,
    required this.toggleSaved,
  });
  final String area;
  final VoidCallback onArea, onAccount;
  final ValueChanged<Category?> onExplore;
  final ValueChanged<Venue> onVenue, toggleSaved;
  final Set<Venue> saved;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final nearby = area == 'Mangaluru'
        ? venues
        : venues.where((venue) => venue.area == area).toList();
    return SafeArea(
      bottom: false,
      child: ListView(
        key: const PageStorageKey('home'),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  button: true,
                  label: 'Change location, $area',
                  child: InkWell(
                    onTap: onArea,
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: c.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: c.outlineVariant),
                            ),
                            child: Icon(
                              Icons.place_outlined,
                              size: 22,
                              color: c.primary,
                            ),
                          ),
                          const SizedBox(width: 7),
                          Flexible(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Explore near',
                                  style: type(11, color: c.onSurfaceVariant),
                                ),
                                Text(area, style: type(16, weight: 800)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 3),
                          const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 19,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const PreviewTag(),
              IconButton(
                tooltip: 'Account',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: onAccount,
                icon: const Icon(Icons.account_circle_outlined, size: 27),
              ),
            ],
          ),
          const SizedBox(height: 11),
          SearchEntry(onTap: () => onExplore(null)),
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

class SearchEntry extends StatelessWidget {
  const SearchEntry({super.key, required this.onTap});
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
                child: Text(
                  'Search courts, salons and more',
                  style: type(13, color: c.onSurfaceVariant),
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
    required this.onCategory,
    required this.onVenue,
    required this.saved,
    required this.toggleSaved,
  });
  final Category? category;
  final ValueChanged<Category?> onCategory;
  final ValueChanged<Venue> onVenue, toggleSaved;
  final Set<Venue> saved;
  @override
  State<ExploreScreen> createState() => _ExploreState();
}

class _ExploreState extends State<ExploreScreen> {
  String search = '';
  String sort = 'Nearest';
  int? maxPrice;
  bool grid = false;

  Future<void> filters() async {
    var localSort = sort;
    var localMax = maxPrice;
    final changed = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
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
                        onSelected: (_) => update(() => localSort = option),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text('Maximum price', style: type(14)),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final limit in <int?>[null, 500, 1000])
                      ChoiceChip(
                        label: Text(limit == null ? 'Any price' : money(limit)),
                        selected: localMax == limit,
                        onSelected: (_) => update(() => localMax = limit),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                PrimaryAction(
                  'Show openings',
                  onPressed: () => Navigator.pop(context, true),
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
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final query = search.trim().toLowerCase();
    final matches =
        venues
            .where(
              (venue) =>
                  (widget.category == null ||
                      widget.category == venue.category) &&
                  (maxPrice == null || venue.price <= maxPrice!) &&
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
                    onChanged: (value) => setState(() => search = value),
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
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${matches.length} ${matches.length == 1 ? 'opening' : 'openings'}',
                            style: type(17, weight: 800),
                          ),
                        ),
                        if (maxPrice != null || sort != 'Nearest')
                          TextButton(
                            onPressed: () => setState(() {
                              maxPrice = null;
                              sort = 'Nearest';
                            }),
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
    saved: widget.saved.contains(venue),
    onSave: () => widget.toggleSaved(venue),
    onOpen: () => widget.onVenue(venue),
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
  });
  final Venue venue;
  final bool saved, horizontal, compact;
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
            Text('Fri, 4 Dec · 6:00 PM', style: type(12, weight: 750)),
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
