import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/design.dart';
import '../../shared/motion.dart';
import '../discovery/marketplace.dart';
import '../discovery/market_widgets.dart';
import 'customer_data.dart';
import 'customer_widgets.dart';
import 'favourite_button.dart';

class CustomerBookingsScreen extends StatelessWidget {
  const CustomerBookingsScreen({super.key});
  @override
  Widget build(BuildContext context) => const SafeArea(
    bottom: false,
    child: CustomerGate(child: _BookingHistory()),
  );
}

class _BookingHistory extends ConsumerStatefulWidget {
  const _BookingHistory();
  @override
  ConsumerState<_BookingHistory> createState() => _BookingHistoryState();
}

class _BookingHistoryState extends ConsumerState<_BookingHistory> {
  int _page = 1;
  BookingHistory _group = BookingHistory.upcoming;
  static const _titles = {
    BookingHistory.upcoming: 'Upcoming',
    BookingHistory.completed: 'Completed',
    BookingHistory.cancelled: 'Cancelled',
  };

  @override
  Widget build(BuildContext context) {
    final provider = bookingHistoryProvider((_group, _page));
    final colors = Theme.of(context).colorScheme;
    return CustomerList<BookingSummary>(
      result: ref.watch(provider),
      page: _page,
      onPage: (page) => setState(() => _page = page),
      refresh: () async {
        ref.invalidate(provider);
      },
      header: [
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 6, 2, 14),
          child: Text('My bookings', style: type(31, weight: 800)),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Row(
              children: [
                for (final entry in _titles.entries)
                  Expanded(
                    child: Semantics(
                      selected: _group == entry.key,
                      child: TextButton(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 3,
                            vertical: 9,
                          ),
                          minimumSize: const Size(0, 48),
                          backgroundColor: _group == entry.key
                              ? colors.surface
                              : Colors.transparent,
                          foregroundColor: _group == entry.key
                              ? colors.primary
                              : colors.onSurfaceVariant,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                        ),
                        onPressed: () => setState(() {
                          _group = entry.key;
                          _page = 1;
                        }),
                        child: Text(
                          entry.value,
                          textAlign: TextAlign.center,
                          style: type(12, weight: 800),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 13),
      ],
      item: (booking) =>
          _BookingCard(booking, past: _group == BookingHistory.completed),
      empty: MarketStatus(
        title: 'No ${_titles[_group]!.toLowerCase()} bookings',
        detail: _group == BookingHistory.upcoming
            ? 'Your next reservation will appear here.'
            : 'Bookings appear here as their status changes.',
        action: _group == BookingHistory.upcoming
            ? 'Explore openings'
            : 'View upcoming',
        onAction: () {
          if (_group == BookingHistory.upcoming) {
            context.go('/explore');
          } else {
            setState(() => _group = BookingHistory.upcoming);
          }
        },
      ),
    );
  }
}

class _BookingCard extends StatelessWidget {
  const _BookingCard(this.booking, {required this.past});
  final BookingSummary booking;
  final bool past;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (status, icon) = switch (booking.status) {
      'RESERVED' => ('Reserved', Icons.timer_outlined),
      'PAYMENT_PENDING' => ('Payment pending', Icons.schedule_rounded),
      'CONFIRMED' when past => (
        'Appointment ended',
        Icons.event_available_rounded,
      ),
      'CONFIRMED' => ('Confirmed', Icons.check_circle_outline_rounded),
      'COMPLETED' => ('Checked in', Icons.check_circle_outline_rounded),
      'CANCELLED' => ('Cancelled', Icons.cancel_outlined),
      'EXPIRED' => ('Hold expired', Icons.timer_off_outlined),
      'REFUND_PENDING' => ('Refund pending', Icons.schedule_rounded),
      'REFUNDED' => ('Refunded', Icons.price_check_rounded),
      _ => ('Pending', Icons.schedule_rounded),
    };
    final action = switch (booking.status) {
      'CONFIRMED' when !past => 'View ticket',
      'RESERVED' || 'PAYMENT_PENDING' => 'Continue to payment',
      _ => 'View details',
    };
    void open() => context.push('/reservation/${booking.id}/details');
    return CustomerSurface(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(11, 11, 11, 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                VenueThumbnail(booking.venue),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(booking.venue.name, style: type(16, weight: 800)),
                      Text(
                        booking.service,
                        style: type(12, color: colors.onSurfaceVariant),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        marketAppointment(booking.starts, booking.zone),
                        style: type(12, weight: 750),
                      ),
                      Text(
                        booking.venue.locality ?? '',
                        style: type(11, color: colors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            Wrap(
              spacing: 10,
              runSpacing: 5,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.secondaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 5,
                    ),
                    child: Wrap(
                      spacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Icon(
                          icon,
                          color: colors.onSecondaryContainer,
                          size: 14,
                        ),
                        MotionValue(
                          child: Text(
                            status,
                            key: ValueKey(status),
                            style: type(
                              11,
                              weight: 800,
                              color: colors.onSecondaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Text(
                  'Total ${marketMoney(booking.amount)}',
                  style: type(15, weight: 800),
                ),
              ],
            ),
            const SizedBox(height: 5),
            const Divider(height: 6),
            Row(
              children: [
                Expanded(
                  child: ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    shape: const Border(),
                    collapsedShape: const Border(),
                    expansionAnimationStyle: sheetMotion(context),
                    title: Text(
                      'Ref. ${booking.id.split('-').first.toUpperCase()}',
                      style: type(11, color: colors.onSurfaceVariant),
                    ),
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Booking reference',
                              style: type(11, weight: 800),
                            ),
                            SelectableText(booking.id, style: type(12)),
                            for (final event in booking.timeline)
                              MotionEntrance(
                                key: ValueKey((event.at, event.status)),
                                travel: 3,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 3,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.circle,
                                        size: 7,
                                        color: colors.secondary,
                                      ),
                                      const SizedBox(width: 7),
                                      Expanded(
                                        child: Text(
                                          '${event.status.toLowerCase().replaceAll('_', ' ')} · ${marketAppointment(event.at, booking.zone)}',
                                          style: type(11),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            Text(
                              'Starts ${marketAppointment(booking.starts, booking.zone)}',
                              style: type(12),
                            ),
                            Text(
                              'Ends ${marketAppointment(booking.ends, booking.zone)}',
                              style: type(12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(onPressed: open, child: Text(action)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class SavedVenuesScreen extends StatelessWidget {
  const SavedVenuesScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Saved venues')),
    body: const CustomerGate(child: _SavedVenues()),
  );
}

class _SavedVenues extends ConsumerStatefulWidget {
  const _SavedVenues();
  @override
  ConsumerState<_SavedVenues> createState() => _SavedVenuesState();
}

class _SavedVenuesState extends ConsumerState<_SavedVenues> {
  int _page = 1;
  @override
  Widget build(BuildContext context) {
    final provider = savedListProvider(_page);
    return CustomerList<VenueSummary>(
      result: ref.watch(provider),
      page: _page,
      onPage: (page) => setState(() => _page = page),
      refresh: () async {
        ref.invalidate(provider);
      },
      empty: MarketStatus(
        title: 'No saved venues',
        detail: 'Tap the heart on a venue to keep it here.',
        action: 'Explore venues',
        onAction: () => context.go('/explore'),
      ),
      item: (venue) => SavedVenueRow(venue),
    );
  }
}

class SavedVenueRow extends StatelessWidget {
  const SavedVenueRow(this.venue, {super.key});
  final VenueSummary venue;
  @override
  Widget build(BuildContext context) => CustomerSurface(
    child: InkWell(
      onTap: () =>
          context.push(liveVenueLocation(venue.id, branch: venue.branch)),
      child: Padding(
        padding: const EdgeInsets.all(9),
        child: Row(
          children: [
            VenueThumbnail(venue),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(venue.name, style: type(16, weight: 800)),
                  if (venue.locality != null)
                    Text(venue.locality!, style: type(12)),
                  if (venue.category != null)
                    Text(venue.category!, style: type(11)),
                ],
              ),
            ),
            FavouriteButton(venue.id, knownSaved: true),
          ],
        ),
      ),
    ),
  );
}
