import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slotswap_mobile/core/config/api_config.dart';
import 'package:slotswap_mobile/core/networking/api_client.dart';
import 'package:slotswap_mobile/core/networking/live_stream.dart';
import 'package:slotswap_mobile/features/venue/live_slot_screen.dart';
import 'package:slotswap_mobile/features/venue/live_venue_data.dart';
import 'package:slotswap_mobile/features/venue/venue_live_updates.dart';
import 'package:slotswap_mobile/features/venue/venue_visit_details.dart';
import 'package:slotswap_mobile/shared/design.dart';

const _id = '86f54d13-1c27-41eb-b6d3-d65ba25d6d9d';
const _branch = 'bc6754a6-117d-4b4c-8dce-539fe89f6738';
const _slot = 'a8384fb6-1cf0-47b0-ae67-0a34937542c8';
const _date = '2026-12-06';

Map<String, Object?> _item({String status = 'AVAILABLE', int price = 78000}) =>
    {
      'id': _slot,
      'status': status,
      'startsAt': '2026-12-06T03:30:00Z',
      'endsAt': '2026-12-06T04:30:00Z',
      'service': 'Court session',
      'resource': 'Centre Court',
      'serviceId': _id,
      'resourceId': _branch,
      'capacity': 4,
      'quote': status == 'AVAILABLE'
          ? {
              'dealId': _slot,
              'price': price,
              'original': 120000,
              'discount': 35,
              'cutoffAt': '2026-12-06T03:30:00Z',
              'nextPriceAt': null,
            }
          : null,
    };

LiveVenue _venue([Map<String, Object?> overrides = const {}]) =>
    LiveVenue.decode({
      'id': _id,
      'name': 'Terrace Sports Club',
      'branch': {
        'id': _branch,
        'name': 'Terrace Courts',
        'locality': 'Kadri',
        'timezone': 'Asia/Kolkata',
        'latitude': 12.879,
        'longitude': 74.852,
      },
      'branches': [],
      'resources': [],
      'services': [],
      'images': [],
      'hours': [],
      'holidays': [],
      'today': '2026-12-05',
      'lastDate': '2027-01-18',
      'dates': [_date],
      'preferredDate': _date,
      'rating': null,
      'reviewCount': 0,
      'reviews': [],
      'cancellation': {'leadMinutes': 60, 'refundBps': 7500},
      ...overrides,
    });

class _InventoryAdapter implements HttpClientAdapter {
  String status = 'AVAILABLE';
  int price = 78000;
  final filters = <Map<String, dynamic>>[];
  @override
  void close({bool force = false}) {}
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    filters.add(options.queryParameters);
    return ResponseBody.fromString(
      jsonEncode({
        'date': options.queryParameters['date'],
        'page': 1,
        'nextPage': null,
        'today': '2026-12-05',
        'lastDate': '2027-01-18',
        'observedAt': '2026-12-05T08:00:00Z',
        'items': options.queryParameters['date'] == _date
            ? [_item(status: status, price: price)]
            : [],
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

void main() {
  testWidgets('venue hours show holiday overrides and feedback uses stars', (
    tester,
  ) async {
    final venue = _venue({
      'hours': [
        {'weekday': 6, 'openMinute': 540, 'closeMinute': 720},
        {'weekday': 6, 'openMinute': 840, 'closeMinute': 1080},
      ],
      'holidays': ['2026-12-05', '2026-12-07'],
      'rating': 4.6,
      'reviewCount': 12,
      'reviews': [
        {'rating': 5, 'body': 'Easy to find, and the court was well kept.'},
      ],
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: slotTheme(Brightness.dark),
        home: Scaffold(
          body: ListView(
            children: [
              VenueOpeningHours(venue: venue),
              VenueCustomerReviews(venue: venue),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Today · Saturday'), findsOneWidget);
    expect(find.text('Closed for a holiday'), findsOneWidget);
    expect(find.text('4.6'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp(r'4\.6 out of 5 stars')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp(r'\b5 out of 5 stars')),
      findsOneWidget,
    );
    expect(find.text('Showing 1 of 12 reviews'), findsOneWidget);
    await tester.tap(find.text('Weekly hours'));
    await tester.pumpAndSettle();
    expect(find.text('Monday'), findsOneWidget);
    expect(find.text('Closed for a holiday'), findsNWidgets(2));
    expect(find.textContaining('Holiday closures'), findsOneWidget);
  });

  test('invalid calendar days and inconsistent slot quotes are rejected', () {
    expect(venueRouteDate('2026-02-30'), isNull);
    expect(venueRouteDate('2026-2-3'), isNull);
    expect(LiveSlot.decode(_item(status: 'HELD')).quote, isNull);
    expect(
      () => LiveSlot.decode({..._item(), 'status': 'BOOKED'}),
      throwsFormatException,
    );
  });

  test('SSE parses split CRLF frames and ignores incomplete events', () async {
    final frames = Stream<List<int>>.fromIterable([
      utf8.encode(': heartbeat\r\nevent: avai'),
      utf8.encode(
        'lability.changed\r\ndata: {}\r\n\r\nevent: booking.updated\ndata: {}\n\nevent: sync\ndata: {}\n\nevent: deal.updated',
      ),
    ]);
    expect(await liveFrames(frames).map((frame) => frame.signal).toList(), [
      LiveSignal.marketplace,
      LiveSignal.bookings,
      LiveSignal.sync,
    ]);
  });

  testWidgets('live refresh clears held selections and changed quotes', (
    tester,
  ) async {
    final endpoint = Uri.parse('https://slotswap.example.test');
    final adapter = _InventoryAdapter();
    final client = ApiClient(
      endpoint,
      cookies: CookieJar(),
      onSessionExpired: () {},
      adapter: adapter,
    );
    final events = StreamController<void>();
    addTearDown(client.close);
    addTearDown(events.close);
    final venue = _venue();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          apiClientProvider.overrideWithValue(client),
          apiConfigProvider.overrideWithValue(
            ApiConfig.fromValue(endpoint.toString()),
          ),
          venueLiveUpdatesProvider.overrideWithValue(() => events.stream),
        ],
        child: MaterialApp(
          theme: slotTheme(Brightness.light),
          home: LiveSlotScreen(
            venue: venue,
            date: venue.preferredDate!,
            preferredSlot: _slot,
            onBack: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Selected'), findsOneWidget);
    final action = find.widgetWithText(FilledButton, 'Review booking');
    expect(tester.widget<FilledButton>(action).onPressed, isNotNull);

    adapter.status = 'HELD';
    events.add(null);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(
      find.text('That time is unavailable. Choose another opening.'),
      findsOneWidget,
    );
    expect(find.text('Held'), findsOneWidget);
    expect(tester.widget<FilledButton>(action).onPressed, isNull);

    adapter.status = 'AVAILABLE';
    events.add(null);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    await tester.tap(find.text('9:00 AM'));
    await tester.pumpAndSettle();
    adapter.price = 82000;
    events.add(null);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'The price changed. Select the time again to accept the new price.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(ChoiceChip, 'Mon 7'));
    await tester.pumpAndSettle();
    expect(find.text('No times on this date'), findsOneWidget);
    expect(tester.widget<FilledButton>(action).onPressed, isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(events.hasListener, isFalse);
    expect(tester.takeException(), isNull);
  });
}
