import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/design.dart';
import '../../shared/motion.dart';
import 'live_venue_data.dart';

class VenueOpeningHours extends StatelessWidget {
  const VenueOpeningHours({super.key, required this.venue});

  final LiveVenue venue;

  String _hours(DateTime date) {
    if (venue.holidays.contains(date)) return 'Closed for a holiday';
    if (venue.hours.isEmpty) return 'Hours have not been posted.';
    final hours = venue.hours.where(
      (hours) => hours.weekday == date.weekday % 7,
    );
    if (hours.isEmpty) return 'Closed';
    return hours
        .map((hours) => '${_clock(hours.opens)} – ${_clock(hours.closes)}')
        .join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final today = venue.today;
    final dates = List.generate(
      7,
      (index) => DateTime(today.year, today.month, today.day + index),
    );
    final closures = venue.holidays
        .map(DateFormat('EEE, d MMM').format)
        .join(' · ');
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: colors.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.schedule_rounded,
                    color: colors.onPrimaryContainer,
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Today · ${DateFormat('EEEE').format(today)}',
                          style: type(
                            12,
                            weight: 700,
                            color: colors.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          _hours(today),
                          style: type(
                            15,
                            weight: 800,
                            color: colors.onPrimaryContainer,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (venue.hours.isNotEmpty || closures.isNotEmpty)
            ExpansionTile(
              title: Text('Weekly hours', style: type(13, weight: 800)),
              tilePadding: const EdgeInsets.symmetric(horizontal: 14),
              childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              shape: const Border(),
              collapsedShape: const Border(),
              expansionAnimationStyle: sheetMotion(context),
              children: [
                if (venue.hours.isNotEmpty)
                  for (final date in dates.skip(1))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              DateFormat('EEEE').format(date),
                              style: type(13, weight: 700),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            flex: 2,
                            child: Text(
                              _hours(date),
                              textAlign: TextAlign.end,
                              style: type(13, color: colors.onSurfaceVariant),
                            ),
                          ),
                        ],
                      ),
                    ),
                if (closures.isNotEmpty) ...[
                  const Divider(),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      'Holiday closures · $closures',
                      style: type(12, color: colors.onSurfaceVariant),
                    ),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class VenueCustomerReviews extends StatelessWidget {
  const VenueCustomerReviews({super.key, required this.venue});

  final LiveVenue venue;
  String get reviewCount =>
      '${venue.reviewCount} ${venue.reviewCount == 1 ? 'review' : 'reviews'}';

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final rating = venue.rating;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: colors.surfaceContainerHigh,
          ),
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Wrap(
              spacing: 14,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (rating != null)
                  Text(
                    rating.toStringAsFixed(1),
                    style: type(36, weight: 850, height: 1.05),
                  ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    VenueStars(rating: rating, size: 20),
                    const SizedBox(height: 4),
                    Text(
                      rating == null ? 'No customer reviews yet.' : reviewCount,
                      style: type(
                        13,
                        weight: 700,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        for (final review in venue.reviews)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border.all(color: colors.outlineVariant),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Padding(
                padding: const EdgeInsets.all(13),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    VenueStars(rating: review.rating.toDouble()),
                    if (review.body case final body?
                        when body.trim().isNotEmpty) ...[
                      const SizedBox(height: 7),
                      Text(
                        body,
                        style: type(14, height: 1.4, color: colors.onSurface),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        if (venue.reviews.isNotEmpty &&
            venue.reviews.length < venue.reviewCount)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Showing ${venue.reviews.length} of $reviewCount',
              style: type(12, color: colors.onSurfaceVariant),
            ),
          ),
      ],
    );
  }
}

class VenueStars extends StatelessWidget {
  const VenueStars({super.key, required this.rating, this.size = 16});

  final double? rating;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gold = theme.brightness == Brightness.dark
        ? const Color(0xffffcb70)
        : const Color(0xffa65b08);
    const alignment = AlignmentDirectional.centerStart;
    final outline = Icon(
      Icons.star_outline_rounded,
      color: theme.colorScheme.onSurfaceVariant,
      size: size,
    );
    final filled = Icon(Icons.star_rounded, color: gold, size: size);

    Widget star(int index) {
      final fill = ((rating ?? 0) - index).clamp(0.0, 1.0);
      if (fill == 0) return outline;
      if (fill == 1) return filled;
      return Stack(
        alignment: alignment,
        children: [
          outline,
          ClipRect(
            child: Align(
              alignment: alignment,
              widthFactor: fill,
              child: filled,
            ),
          ),
        ],
      );
    }

    return Semantics(
      label: rating == null
          ? 'Unrated'
          : '${NumberFormat('0.#').format(rating)} out of 5 stars',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var index = 0; index < 5; index++)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 2),
              child: star(index),
            ),
        ],
      ),
    );
  }
}

String _clock(int minute) =>
    DateFormat('h:mm a')
        .format(DateTime(2000, 1, 1, minute ~/ 60, minute % 60));
