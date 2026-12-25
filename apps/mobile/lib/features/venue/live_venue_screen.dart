import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/config/api_config.dart';
import '../../core/networking/api_failure.dart';
import '../../shared/design.dart';
import '../../shared/ticket_refresh_indicator.dart';
import '../../shared/motion.dart';
import '../discovery/market_widgets.dart';
import '../customer/favourite_button.dart';
import '../discovery/marketplace.dart';
import 'live_venue_data.dart';
import 'venue_visit_details.dart';

class LiveVenueScreen extends ConsumerWidget {
  const LiveVenueScreen({
    super.key,
    required this.venueKey,
    required this.onBack,
    required this.onBranch,
    required this.onChooseTime,
    this.requestedDate,
    this.entry,
  });
  final VenueKey venueKey;
  final VoidCallback onBack;
  final ValueChanged<String> onBranch;
  final void Function(LiveVenue, DateTime, String?) onChooseTime;
  final DateTime? requestedDate;
  final MarketVenueEntry? entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(venueDetailsProvider(venueKey));
    final venue = result.value;
    if (venue == null) {
      final seed = entry;
      return Scaffold(
        body: CustomScrollView(
          slivers: [
            if (seed == null)
              SliverAppBar(leading: BackButton(onPressed: onBack))
            else
              SliverAppBar(
                leading: BackButton(onPressed: onBack),
                expandedHeight: 238,
                flexibleSpace: FlexibleSpaceBar(
                  background: HeroMode(
                    enabled: !MediaQuery.disableAnimationsOf(context),
                    child: Hero(
                      tag: seed.heroTag,
                      child: MarketImage(
                        seed.offer.category,
                        service: seed.offer.service,
                        uri: seed.offer.image,
                        identity: seed.offer.businessId,
                      ),
                    ),
                  ),
                ),
              ),
            SliverToBoxAdapter(
              child: result.hasError
                  ? _VenueFailure(
                      error: result.error,
                      onRetry: () =>
                          ref.invalidate(venueDetailsProvider(venueKey)),
                    )
                  : const Padding(
                      padding: EdgeInsets.all(20),
                      child: MarketLoading(),
                    ),
            ),
          ],
        ),
      );
    }
    final date = venue.initialDate(requestedDate);
    final query = (
      id: venue.id,
      branch: venue.branch.id,
      date: date,
      service: null,
      resource: null,
      preferred: venueKey.slot,
    );
    final availability = ref.watch(venueSlotsProvider(query));
    final openings =
        availability.value?.items
            .where((slot) => slot.quote != null)
            .toList() ??
        [];
    final deals = openings
        .where((slot) => slot.quote!.price < slot.quote!.original)
        .take(3)
        .toList();
    final origin = ref.watch(apiConfigProvider).origin;
    final currency = marketMoney;
    final theme = Theme.of(context).colorScheme;
    return Scaffold(
      body: TicketRefreshIndicator(
        onRefresh: () async {
          await Future.wait([
            ref
                .refresh(venueDetailsProvider(venueKey).future)
                .then<void>((_) {}, onError: (Object _, StackTrace _) {}),
            ref
                .refresh(venueSlotsProvider(query).future)
                .then<void>((_) {}, onError: (Object _, StackTrace _) {}),
          ]);
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverAppBar(
              pinned: true,
              expandedHeight: 238,
              leading: _GalleryButton(
                tooltip: 'Back',
                icon: Icons.arrow_back_rounded,
                onPressed: onBack,
              ),
              actions: [
                if (origin != null)
                  Builder(
                    builder: (anchor) => _GalleryButton(
                      tooltip: 'Share venue',
                      icon: Icons.share_outlined,
                      onPressed: () =>
                          _share(anchor, venue.webUri(origin), venue.name),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.all(4),
                  child: FavouriteButton(
                    venue.id,
                    style: IconButton.styleFrom(
                      backgroundColor: theme.secondaryContainer,
                      foregroundColor: theme.onSecondaryContainer,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              flexibleSpace: FlexibleSpaceBar(
                background: _VenueGallery(
                  key: ValueKey(venue.branch.id),
                  venue: venue,
                  entry: entry,
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 17, 20, 24),
              sliver: SliverList.list(
                children: [
                  Text(
                    venue.category,
                    style: type(13, weight: 800, color: theme.primary),
                  ),
                  const SizedBox(height: 4),
                  Text(venue.name, style: type(31, weight: 800)),
                  const SizedBox(height: 6),
                  Text(
                    '${venue.branch.name} · ${venue.branch.locality}',
                    style: type(13, color: theme.onSurfaceVariant),
                  ),
                  Wrap(
                    spacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (venue.rating case final rating?)
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: theme.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.star_rounded,
                                  size: 17,
                                  color: theme.primary,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    '${rating.toStringAsFixed(1)} · ${venue.reviewCount} ${venue.reviewCount == 1 ? 'review' : 'reviews'}',
                                    style: type(13, weight: 800),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      TextButton.icon(
                        onPressed: () =>
                            openMarketLink(context, ref, _map(venue)),
                        icon: const Icon(Icons.near_me_outlined, size: 17),
                        label: const Text('Directions'),
                      ),
                    ],
                  ),
                  if (venue.branches.length > 1) ...[
                    const SizedBox(height: 6),
                    _HorizontalChoices(
                      children: [
                        for (final branch in venue.branches)
                          ChoiceChip(
                            label: Text(branch.locality),
                            tooltip: branch.name,
                            selected: branch.id == venue.branch.id,
                            onSelected: branch.id == venue.branch.id
                                ? null
                                : (_) => onBranch(branch.id),
                          ),
                      ],
                    ),
                  ],
                  _VenueSection(
                    'Available times',
                    children: [
                      Text(
                        DateFormat('EEEE, d MMMM').format(date),
                        style: type(13, color: theme.onSurfaceVariant),
                      ),
                      if (availability.isLoading && !availability.hasValue)
                        const LinearProgressIndicator(
                          semanticsLabel: 'Checking available times',
                        ),
                      if (availability.hasError)
                        TextButton(
                          onPressed: () =>
                              ref.invalidate(venueSlotsProvider(query)),
                          child: const Text('Retry available times'),
                        ),
                      if (availability.hasValue && openings.isEmpty)
                        const Text(
                          'No openings on this date. Choose a time to browse more dates.',
                        ),
                      if (openings.isNotEmpty)
                        _HorizontalChoices(
                          children: [
                            for (final slot in openings.take(4))
                              _OpeningTimeCard(
                                time: _time(slot.startsAt, venue.timezone),
                                price: currency(slot.quote!.price),
                                onTap: () => onChooseTime(venue, date, slot.id),
                              ),
                          ],
                        ),
                    ],
                  ),
                  if (deals.isNotEmpty)
                    _VenueSection(
                      'Active deals',
                      children: [
                        for (final deal in deals)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              Icons.local_offer_outlined,
                              color: theme.primary,
                            ),
                            title: Text(
                              '${deal.service} · ${_time(deal.startsAt, venue.timezone)}',
                            ),
                            subtitle: Text(
                              'Save ${currency(deal.quote!.original - deal.quote!.price)}',
                            ),
                            trailing: Text(
                              currency(deal.quote!.price),
                              style: type(16, weight: 800),
                            ),
                            onTap: () => onChooseTime(venue, date, deal.id),
                          ),
                      ],
                    ),
                  _VenueSection(
                    'Opening hours',
                    children: [VenueOpeningHours(venue: venue)],
                  ),
                  _VenueSection(
                    'Customer reviews',
                    children: [VenueCustomerReviews(venue: venue)],
                  ),
                  _VenueSection(
                    'About this venue',
                    children: [
                      Text(
                        venue.services.isEmpty
                            ? 'Appointments at ${venue.branch.name}.'
                            : '${venue.branch.name} offers ${venue.services.map((service) => service.name).join(', ')}.',
                      ),
                    ],
                  ),
                  _VenueSection(
                    'Services',
                    children: [
                      if (venue.services.isEmpty)
                        const Text('Services have not been posted.'),
                      for (final service in venue.services)
                        _VenueInfo(
                          service.name,
                          '${service.duration} min · ${currency(service.price)}',
                        ),
                    ],
                  ),
                  _VenueSection(
                    'Facilities and resources',
                    children: [
                      if (venue.resources.isEmpty)
                        const Text('Facilities have not been posted.'),
                      for (final resource in venue.resources)
                        _VenueInfo(
                          resource.name,
                          '${resource.capacity} ${resource.capacity == 1 ? 'guest' : 'guests'}',
                        ),
                    ],
                  ),
                  _VenueSection(
                    'Cancellation policy',
                    children: [
                      Text(
                        venue.cancellationLead == 0
                            ? 'Cancel a confirmed booking before it starts.'
                            : 'Cancel a confirmed booking more than ${venue.cancellationLead} minutes before it starts.',
                      ),
                      Text(
                        'Eligible cancellations receive ${NumberFormat.decimalPattern().format(venue.refundBps / 100)}% of the paid amount.',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: VenueDock(
        title: openings.isEmpty
            ? 'Appointments'
            : 'From ${currency(openings.map((s) => s.quote!.price).reduce((a, b) => a < b ? a : b))}',
        subtitle: openings.isEmpty
            ? venue.branch.locality
            : DateFormat('EEE, d MMM').format(date),
        action: 'Choose a time',
        onPressed: () => onChooseTime(venue, date, venueKey.slot),
      ),
    );
  }
}

Uri _map(LiveVenue venue) => Uri.https('www.openstreetmap.org', '/', {
  'mlat': '${venue.latitude}',
  'mlon': '${venue.longitude}',
}).replace(fragment: 'map=17/${venue.latitude}/${venue.longitude}');

Future<void> _share(BuildContext context, Uri link, String title) async {
  final box = context.findRenderObject() as RenderBox?;
  try {
    await SharePlus.instance.share(
      ShareParams(
        text: '$title\n$link',
        sharePositionOrigin: box == null
            ? null
            : box.localToGlobal(Offset.zero) & box.size,
      ),
    );
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open sharing. Try again.')),
      );
    }
  }
}

class _GalleryButton extends StatelessWidget {
  const _GalleryButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });
  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(4),
    child: IconButton.filledTonal(
      tooltip: tooltip,
      icon: Icon(icon, size: 19),
      onPressed: onPressed,
    ),
  );
}

class _VenueGallery extends StatefulWidget {
  const _VenueGallery({super.key, required this.venue, this.entry});
  final LiveVenue venue;
  final MarketVenueEntry? entry;
  @override
  State<_VenueGallery> createState() => _VenueGalleryState();
}

class _VenueGalleryState extends State<_VenueGallery> {
  int _photo = 0;
  @override
  Widget build(BuildContext context) {
    final venue = widget.venue;
    final entry = widget.entry;
    final images = venue.images;
    final stock = images.isEmpty
        ? marketCategoryPhotos(
            venue.category,
            venue.id,
            entry?.offer.service ?? venue.services.firstOrNull?.name,
          )
        : const <String>[];
    final count = images.isNotEmpty
        ? images.length
        : (stock.isEmpty ? 1 : stock.length);
    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          itemCount: count,
          onPageChanged: (index) => setState(() => _photo = index),
          itemBuilder: (_, index) {
            final image = stock.isNotEmpty
                ? Photo(stock[index])
                : MarketImage(
                    venue.category,
                    uri: images.elementAtOrNull(index),
                    identity: venue.id,
                  );
            return index == 0 &&
                    entry != null &&
                    !MediaQuery.disableAnimationsOf(context)
                ? Hero(tag: entry.heroTag, child: image)
                : image;
          },
        ),
        if (count > 1)
          Positioned(
            bottom: 12,
            right: 16,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: court.withValues(alpha: .89),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                child: Text(
                  '${stock.isNotEmpty ? 'Category photos · ' : ''}${_photo + 1} / $count',
                  semanticsLabel: 'Photo ${_photo + 1} of $count',
                  style: type(12, color: cream),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _VenueFailure extends StatelessWidget {
  const _VenueFailure({required this.error, required this.onRetry});
  final Object? error;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) {
    final missing =
        error is ApiFailure &&
        (error as ApiFailure).kind == ApiFailureKind.notFound;
    return MarketStatus(
      title: missing ? 'This venue is unavailable' : 'Venue couldn’t load',
      detail: missing
          ? 'Return to Explore to find another opening.'
          : marketError(error),
      action: missing ? null : 'Try again',
      onAction: missing ? null : onRetry,
    );
  }
}

class _OpeningTimeCard extends StatelessWidget {
  const _OpeningTimeCard({
    required this.time,
    required this.price,
    required this.onTap,
  });

  final String time, price;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        backgroundColor: colors.surface,
        side: BorderSide(color: colors.outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(time, style: type(14, weight: 800, color: colors.primary)),
          const SizedBox(height: 3),
          Text(
            price,
            style: type(12, weight: 700, color: colors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _VenueInfo extends StatelessWidget {
  const _VenueInfo(this.name, this.details);
  final String name, details;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Text(name)),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            details,
            textAlign: TextAlign.right,
            style: type(
              12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    ),
  );
}

class _VenueSection extends StatelessWidget {
  const _VenueSection(this.title, {required this.children});
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(),
        const SizedBox(height: 5),
        Text(title, style: type(21, weight: 800)),
        const SizedBox(height: 9),
        ...children,
      ],
    ),
  );
}

class _HorizontalChoices extends StatelessWidget {
  const _HorizontalChoices({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(spacing: 8, children: children),
  );
}

class VenueDock extends StatelessWidget {
  const VenueDock({
    super.key,
    required this.title,
    required this.subtitle,
    required this.action,
    this.onPressed,
    this.details,
  });
  final String? details;
  final String title, subtitle, action;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final summaryText = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        MotionValue(
          child: Text(
            title,
            key: ValueKey(title),
            style: type(18, weight: 800),
          ),
        ),
        Text(subtitle, style: type(12, color: colors.onSurfaceVariant)),
      ],
    );
    final summary = details == null
        ? summaryText
        : ExpansionTile(
            title: summaryText,
            tilePadding: EdgeInsets.zero,
            expansionAnimationStyle: sheetMotion(context),
            shape: const Border(),
            collapsedShape: const Border(),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Text(details!, style: type(12)),
              ),
            ],
          );
    final button = PrimaryAction(action, onPressed: onPressed);
    return MotionEntrance(
      duration: responseMotion,
      child: Material(
        color: colors.surface,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: colors.outlineVariant)),
          ),
          child: SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < 320 ||
                    MediaQuery.textScalerOf(context).scale(14) > 18) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [summary, const SizedBox(height: 9), button],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: summary),
                    const SizedBox(width: 10),
                    button,
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

String _time(DateTime instant, String timezone) =>
    DateFormat('h:mm a').format(marketLocalTime(instant, timezone));
