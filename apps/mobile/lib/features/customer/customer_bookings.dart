import '../../shared/activity_art.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/design.dart';
import '../../shared/motion.dart';
import '../discovery/marketplace.dart';
import '../discovery/market_widgets.dart';
import 'booking_history_card.dart';
import 'booking_review.dart';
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

class _BookingHistory extends StatefulWidget {
  const _BookingHistory();

  @override
  State<_BookingHistory> createState() => _BookingHistoryState();
}

class _BookingHistoryState extends State<_BookingHistory> {
  final _tabs = PageController(keepPage: false);
  int _selected = 0;
  static const _titles = {
    BookingHistory.upcoming: 'Upcoming',
    BookingHistory.completed: 'Completed',
    BookingHistory.cancelled: 'Cancelled',
  };

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _showTab(int index) {
    final duration = motionDuration(context, const Duration(milliseconds: 240));
    if (duration == Duration.zero) {
      _tabs.jumpToPage(index);
    } else {
      _tabs.animateToPage(
        index,
        duration: duration,
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 6, 2, 14),
                child: Text('My bookings', style: type(22, weight: 750)),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: AnimatedBuilder(
                          animation: _tabs,
                          builder: (context, highlight) {
                            final page = _tabs.hasClients ? _tabs.page : null;
                            final position = page ?? _selected.toDouble();
                            return Align(
                              alignment: AlignmentDirectional(position - 1, 0),
                              child: highlight,
                            );
                          },
                          child: FractionallySizedBox(
                            widthFactor: 1 / _titles.length,
                            heightFactor: 1,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: colors.surface,
                                borderRadius: BorderRadius.circular(13),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          for (final (index, title) in _titles.values.indexed)
                            Expanded(
                              child: Semantics(
                                selected: _selected == index,
                                inMutuallyExclusiveGroup: true,
                                child: TextButton(
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 3,
                                      vertical: 9,
                                    ),
                                    minimumSize: const Size(0, 48),
                                    backgroundColor: Colors.transparent,
                                    foregroundColor: _selected == index
                                        ? colors.primary
                                        : colors.onSurfaceVariant,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(13),
                                    ),
                                  ),
                                  onPressed: () => _showTab(index),
                                  child: Text(
                                    title,
                                    textAlign: TextAlign.center,
                                    style: type(12, weight: 800),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: PageView.builder(
            controller: _tabs,
            itemCount: _titles.length,
            onPageChanged: (index) => setState(() => _selected = index),
            itemBuilder: (context, index) {
              final group = BookingHistory.values[index];
              return _BookingHistoryPage(
                group: group,
                title: _titles[group]!,
                onUpcoming: () => _showTab(0),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _BookingHistoryPage extends ConsumerStatefulWidget {
  const _BookingHistoryPage({
    required this.group,
    required this.title,
    required this.onUpcoming,
  });

  final BookingHistory group;
  final String title;
  final VoidCallback onUpcoming;

  @override
  ConsumerState<_BookingHistoryPage> createState() =>
      _BookingHistoryPageState();
}

class _BookingHistoryPageState extends ConsumerState<_BookingHistoryPage> {
  int _page = 1;

  @override
  Widget build(BuildContext context) {
    final provider = bookingHistoryProvider((widget.group, _page));
    return CustomerList<BookingSummary>(
      result: ref.watch(provider),
      page: _page,
      endLabel: 'You have no more ${widget.title.toLowerCase()} bookings',
      onPage: (page) => setState(() => _page = page),
      refresh: () async {
        ref.invalidate(provider);
      },
      item: (booking) =>
          _BookingCard(booking, past: widget.group == BookingHistory.completed),
      empty: MarketStatus(
        art: ActivityArt.tickets,
        title: 'No ${widget.title.toLowerCase()} bookings',
        detail: widget.group == BookingHistory.upcoming
            ? 'Your next reservation will appear here.'
            : 'Bookings appear here as their status changes.',
        action: widget.group == BookingHistory.upcoming
            ? 'Explore openings'
            : 'View upcoming',
        onAction: () {
          if (widget.group == BookingHistory.upcoming) {
            context.go('/explore');
          } else {
            widget.onUpcoming();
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
    final status = switch (booking.status) {
      'RESERVED' => 'Reserved',
      'PAYMENT_PENDING' => 'Payment pending',
      'CONFIRMED' when past => 'Appointment ended',
      'CONFIRMED' => 'Confirmed',
      'COMPLETED' => 'Checked in',
      'CANCELLED' => 'Cancelled',
      'EXPIRED' => 'Hold expired',
      'REFUND_PENDING' => 'Refund pending',
      'REFUNDED' => 'Refunded',
      _ => 'Pending',
    };
    final action = switch (booking.status) {
      'CONFIRMED' when !past => 'View ticket',
      'RESERVED' || 'PAYMENT_PENDING' => 'Continue to payment',
      _ => 'View details',
    };
    void open() => context.push('/reservation/${booking.id}/details');
    final reserved = booking.timeline
        .where((event) => event.status == 'RESERVED')
        .firstOrNull;
    return BookingHistoryCard(
      dateLine: reserved == null
          ? 'Appointment · ${marketAppointment(booking.starts, booking.zone)}'
          : 'Booked on · ${marketAppointment(reserved.at, booking.zone)}',
      venue: booking.venue.name,
      service: booking.service,
      appointment: marketAppointment(booking.starts, booking.zone),
      locality: booking.venue.locality ?? '',
      total: 'Total ${marketMoney(booking.amount)}',
      status: status,
      action: action,
      onTap: open,
      photo: MarketImage(
        booking.venue.category ?? '',
        uri: booking.venue.photo,
        identity: booking.venue.id,
      ),
      details: Column(
        children: [
          if (booking.status == 'CONFIRMED' || booking.status == 'COMPLETED')
            BookingReviewAction(
              id: booking.id,
              venue: booking.venue.name,
              service: booking.service,
              appointment: marketAppointment(booking.starts, booking.zone),
              review: booking.review,
            ),
          ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(horizontal: 12),
            minTileHeight: 38,
            shape: const Border(),
            collapsedShape: const Border(),
            expansionAnimationStyle: sheetMotion(context),
            title: Text(
              'Ref. ${booking.id.split('-').first.toUpperCase()}',
              style: type(11, color: colors.onSurfaceVariant),
            ),
            childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SelectableText(booking.id, style: type(12)),
                    for (final event in booking.timeline)
                      Text(
                        '${event.status.toLowerCase().replaceAll('_', ' ')} · ${marketAppointment(event.at, booking.zone)}',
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
        ],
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
        art: ActivityArt.saved,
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
