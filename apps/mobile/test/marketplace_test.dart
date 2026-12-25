import 'dart:convert';
import 'dart:typed_data';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slotswap_mobile/app/slotswap_app.dart';
import 'package:slotswap_mobile/core/config/api_config.dart';
import 'package:slotswap_mobile/core/networking/api_client.dart';
import 'package:slotswap_mobile/core/networking/api_failure.dart';
import 'package:slotswap_mobile/core/storage/setup_preferences.dart';
import 'package:slotswap_mobile/features/discovery/marketplace.dart';

import 'package:slotswap_mobile/features/discovery/market_widgets.dart'
    show marketLinkLauncherProvider;

import 'support/app.dart';

final _origin = Uri.parse('https://slotswap.example.test');

Map<String, Object?> _offer(String name, String id) => {
  'id': id,
  'businessId': 'business-$id',
  'branchId': 'branch-$id',
  'business': name,
  'locality': 'Kadri',
  'category': 'Sports courts',
  'service': 'Court session',
  'resource': 'Court A',
  'timezone': 'Asia/Kolkata',
  'distance': 1.25,
  'price': 14995,
  'original': 20000,
  'discount': 25,
  'startsAt': '2026-12-04T23:55:00Z',
  'cutoffAt': '2026-12-04T23:45:00Z',
  'image': null,
};

ResponseBody _json(Object? data, {int status = 200}) => ResponseBody.fromString(
  jsonEncode(data),
  status,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

ResponseBody _page(
  List<Map<String, Object?>> items, {
  int page = 1,
  int pages = 1,
  int? total,
}) => _json({
  'items': items,
  'page': page,
  'pages': pages,
  'total': total ?? items.length,
});

class _MarketAdapter implements HttpClientAdapter {
  _MarketAdapter(this.respond, {this.categories = const ['Sports courts']});
  final ResponseBody Function(RequestOptions) respond;
  final List<String> categories;
  final seen = <RequestOptions>[];

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    seen.add(options);
    if (options.path == '/api/auth/get-session') return _json(null);
    if (options.path == '/api/marketplace/categories') {
      return _json({
        'items': [
          for (final category in categories) {'id': category, 'name': category},
        ],
      });
    }
    return respond(options);
  }
}

ApiClient _client(_MarketAdapter adapter) {
  final client = ApiClient(
    _origin,
    adapter: adapter,
    cookies: CookieJar(),
    onSessionExpired: () {},
  );
  addTearDown(client.close);
  return client;
}

Widget _app(ApiClient client) => ProviderScope(
  overrides: [
    setupStoreProvider.overrideWithValue(MemorySetupStore()),
    apiConfigProvider.overrideWithValue(
      ApiConfig.fromValue(_origin.toString()),
    ),
    apiClientProvider.overrideWithValue(client),
  ],
  child: const SlotSwapApp(),
);

void main() {
  test('query uses rupees, branch date, radius and a bounded collection', () {
    expect(
      MarketRepository.parameters((
        location: testArea,
        keyword: 'court',
        omitted: '',
        category: 'Sports courts',
        collection: MarketCollection.recovered,
        filters: (
          date: DateTime(2026, 12, 5),
          minimum: 100,
          maximum: 500,
          discount: 20,
          sort: MarketSort.price,
          radius: 3,
        ),
      ), 2),
      {
        'location': 'Custom',
        'lat': testArea.point.latitude,
        'lng': testArea.point.longitude,
        'q': 'court',
        'category': 'Sports courts',
        'collection': 'recovered',
        'date': '2026-12-05',
        'radius': 3.0,
        'sort': 'price',
        'discount': 20,
        'min': 100,
        'max': 500,
        'page': 2,
      },
    );
    expect(defaultRadius(testBejai), 8);
    expect(defaultRadius(testCity), 15);
  });

  test(
    'offer preserves exact paise, displays the branch date and encodes links',
    () {
      final offer = MarketOffer.decode({
        ..._offer('Venue', 'slot 1'),
        'image': 'http://untrusted.example.test/image.png',
        'rating': 4.6,
      });
      expect(marketMoney(offer.price), '₹149.95');
      expect(marketMoney(offer.savings), '₹50.05');
      expect(
        marketAppointment(offer.startsAt, offer.timezone),
        'Sat, 5 Dec · 5:25 AM',
      );
      expect(offer.image, isNull);
      expect(offer.rating, 4.6);
      expect(MarketOffer.decode(_offer('Unrated', 'slot 2')).rating, isNull);
      final uri = offer.detailUri(_origin);
      expect(uri.pathSegments, ['marketplace', 'business-slot 1']);
      expect(uri.queryParameters, {
        'branch': 'branch-slot 1',
        'slot': 'slot 1',
      });
    },
  );

  testWidgets(
    'venue guide can open a source when there are no bookable slots',
    (tester) async {
      final adapter = _MarketAdapter(
        (options) => _json({
          'items': [],
          'total': 0,
          'page': 1,
          'pages': 1,
          if (options.queryParameters['category'] == 'Restaurants')
            'guide': [
              {
                'name': 'Directory restaurant',
                'area': 'Bejai',
                'services': 'Vegetarian dining',
                'url': 'https://venue.example.test/dining',
              },
            ],
        }),
        categories: ['Restaurants'],
      );
      Uri? opened;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            setupStoreProvider.overrideWithValue(MemorySetupStore()),
            apiConfigProvider.overrideWithValue(
              ApiConfig.fromValue(_origin.toString()),
            ),
            apiClientProvider.overrideWithValue(_client(adapter)),
            marketLinkLauncherProvider.overrideWithValue((uri) async {
              opened = uri;
              return true;
            }),
          ],
          child: const SlotSwapApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Search courts, salons and more'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Restaurants'));
      await tester.pumpAndSettle();
      final guide = find.text('Mangaluru venue guide');
      await tester.ensureVisible(guide);
      await tester.tap(guide);
      await tester.pumpAndSettle();
      final venue = find.text('Directory restaurant');
      await tester.ensureVisible(venue);
      await tester.tap(venue);
      await tester.pumpAndSettle();
      expect(opened?.toString(), 'https://venue.example.test/dining');
      expect(find.text('0 openings'), findsOneWidget);
    },
  );

  test('invalid responses map to an invalid response failure', () async {
    final client = _client(
      _MarketAdapter(
        (_) => _json({'items': [], 'total': 0, 'page': 2, 'pages': 1}),
      ),
    );
    await expectLater(
      MarketRepository(client).search(
        (
          location: testCity,
          keyword: '',
          omitted: '',
          category: null,
          filters: defaultMarketFilters,
          collection: null,
        ),
        1,
        CancelToken(),
      ),
      throwsA(
        isA<ApiFailure>().having(
          (failure) => failure.kind,
          'kind',
          ApiFailureKind.invalidResponse,
        ),
      ),
    );
  });

  testWidgets(
    'Home uses catalogue shelves and opens the actual branch and slot',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 568);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      const id = 'b6b3a214-97a1-4eb6-a38e-ff16feaf09a3';
      final adapter = _MarketAdapter((options) {
        if (options.path == '/api/marketplace/categories') {
          return _json({
            'items': [
              {'id': 'sport', 'name': 'Sports courts'},
              {'id': 'studio', 'name': 'Film and portrait photography studios'},
              {'id': 'beauty', 'name': 'Salons and styling'},
              {'id': 'game', 'name': 'Gaming centres'},
            ],
          });
        }
        if (options.queryParameters['collection'] == 'tonight') {
          return _page([
            {
              ..._offer('Tonight Arena', id),
              'businessId': id,
              'branchId': id,
              'rating': 4.7,
              'reviewCount': 56,
            },
          ]);
        }
        if (options.path == '/api/marketplace/venues/$id') {
          return _json({
            'id': id,
            'name': 'Tonight Arena',
            'branch': {
              'id': id,
              'name': 'Terrace Test Branch',
              'locality': 'Kadri',
              'timezone': 'Asia/Kolkata',
              'latitude': 12.879,
              'longitude': 74.852,
            },
            'branches': [],
            'services': [],
            'resources': [],
            'hours': [],
            'holidays': [],
            'images': [],
            'today': '2026-12-04',
            'lastDate': '2027-01-17',
            'preferredDate': '2026-12-05',
            'dates': ['2026-12-05'],
            'rating': 5,
            'reviewCount': 1,
            'reviews': [
              {'rating': 5, 'body': 'Great court.'},
            ],
            'cancellation': {'leadMinutes': 60, 'refundBps': 7500},
          });
        }
        if (options.path == '/api/marketplace/venues/$id/availability') {
          expect(options.queryParameters['branch'], id);
          expect(options.queryParameters['date'], '2026-12-05');
          return _json({
            'date': '2026-12-05',
            'today': '2026-12-04',
            'lastDate': '2027-01-17',
            'observedAt': '2026-12-04T12:00:00Z',
            'page': 1,
            'nextPage': null,
            'items': [],
          });
        }
        if (options.queryParameters['collection'] == 'recovered') {
          return _page([]);
        }
        return _page([_offer('Court venue', 'nearby')]);
      });
      await tester.pumpWidget(_app(_client(adapter)));
      await tester.pumpAndSettle();
      final sports = find.text('Sports courts');
      if (sports.hitTestable().evaluate().isEmpty) {
        await tester.scrollUntilVisible(
          sports,
          100,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
      }
      expect(sports, findsOneWidget);
      expect(find.text('Recently cancelled slots'), findsNothing);
      final venue = find.text('Tonight Arena');
      await tester.scrollUntilVisible(
        venue.hitTestable(),
        110,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(RegExp(r'4\.7 out of 5, 56 reviews')),
        findsWidgets,
      );
      expect(find.bySemanticsLabel(RegExp(r', 0 reviews')), findsNothing);
      await tester.tap(venue.hitTestable());
      await tester.pumpAndSettle();
      expect(find.text('Terrace Test Branch · Kadri'), findsOneWidget);
      expect(find.text('5.0 · 1 review'), findsOneWidget);
      final details = adapter.seen.singleWhere(
        (options) => options.path == '/api/marketplace/venues/$id',
      );
      expect(details.queryParameters, {'branch': id, 'slot': id});
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Home shows category banners without tonight slots or deals', (
    tester,
  ) async {
    const campaigns = {
      'Sports courts': 'Find courts',
      'Gaming centres': 'Find gaming centres',
      'Salons': 'Find salons',
      'Studios': 'Find studios',
      'Coworking': 'Find workspaces',
      'Fitness': 'Find fitness sessions',
      'Restaurants': 'Find restaurants',
      'Hotels': 'Browse hotels',
    };
    final openings = [
      for (final category in campaigns.keys)
        {
          ..._offer('$category venue', category),
          'category': category,
          'discount': 0,
        },
    ];
    final adapter = _MarketAdapter((request) {
      final query = request.queryParameters;
      if (query.containsKey('collection') || query.containsKey('discount')) {
        return _page([]);
      }
      final category = query['category'];
      return _page(
        openings
            .where((offer) => category == null || offer['category'] == category)
            .toList(),
      );
    }, categories: campaigns.keys.toList());
    await tester.pumpWidget(_app(_client(adapter)));
    await tester.pumpAndSettle();
    expect(find.text('Explore openings'), findsOneWidget);
    await tester.tap(find.byTooltip('Voice search'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Close voice search'), findsOneWidget);
    expect(find.text('Spoken language'), findsNothing);
    await tester.tap(find.byTooltip('Close voice search'));
    await tester.pumpAndSettle();
    final carousel = find.byType(PageView).first;
    for (final label in campaigns.values) {
      await tester.fling(carousel, const Offset(-450, 0), 1000);
      await tester.pumpAndSettle();
      expect(
        find.widgetWithText(FilledButton, label).hitTestable(),
        findsOneWidget,
      );
    }
    await tester.tap(find.widgetWithText(FilledButton, 'Browse hotels'));
    await tester.pumpAndSettle();
    expect(find.text('Hotels venue'), findsOneWidget);
    expect(
      adapter.seen
          .lastWhere((request) => request.path == '/api/marketplace')
          .queryParameters['category'],
      'Hotels',
    );
  });

  testWidgets(
    'Explore appends deduplicated pages, changes category and recovers from empty results',
    (tester) async {
      var failedPage = false;
      final adapter = _MarketAdapter((options) {
        final params = options.queryParameters;
        if (params['q'] == 'absent') return _page([]);
        if (params['page'] == 2) {
          if (!failedPage) {
            failedPage = true;
            return _json({'error': 'bad page'}, status: 400);
          }
          return _page(
            [_offer('First venue', 'one'), _offer('Later venue', 'two')],
            page: 2,
            pages: 2,
            total: 2,
          );
        }
        return _page([_offer('First venue', 'one')], pages: 2, total: 2);
      });
      await tester.pumpWidget(_app(_client(adapter)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Search courts, salons and more'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus,
        isTrue,
      );
      await tester.tap(find.widgetWithText(ChoiceChip, 'Sports courts'));
      await tester.pumpAndSettle();
      expect(
        adapter.seen
            .lastWhere((request) => request.path == '/api/marketplace')
            .queryParameters['category'],
        'Sports courts',
      );
      final scroll = find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first;
      final more = find.text('Load more openings');
      await tester.scrollUntilVisible(more, 250, scrollable: scroll);
      await tester.pumpAndSettle();
      await tester.tap(more);
      await tester.pumpAndSettle();
      final retry = find.text('Retry loading more');
      await tester.scrollUntilVisible(retry, 250, scrollable: scroll);
      await tester.pumpAndSettle();
      await tester.tap(retry);
      await tester.pumpAndSettle();
      final view = tester.widget<CustomScrollView>(
        find.byType(CustomScrollView),
      );
      view.controller!.jumpTo(view.controller!.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(find.text('Later venue'), findsOneWidget);
      expect(find.text('Load more openings'), findsNothing);

      view.controller!.jumpTo(0);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Grid view'));
      await tester.pumpAndSettle();
      expect(find.text('First venue'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'absent');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text('No matching openings'), findsOneWidget);
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      expect(find.text('No matching openings'), findsNothing);
      expect(find.text('2 openings'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Explore shows only the count of applied sheet filters', (
    tester,
  ) async {
    final adapter = _MarketAdapter(
      (_) => _page([_offer('Court venue', 'one')]),
    );
    await tester.pumpWidget(_app(_client(adapter)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Explore'));
    await tester.pumpAndSettle();

    final filters = find.widgetWithText(OutlinedButton, 'Filters');
    final badge = find.descendant(of: filters, matching: find.byType(Badge));
    Future<void> tap(Finder target) async {
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    expect(badge, findsNothing);
    await tap(filters);
    await tap(find.widgetWithText(ChoiceChip, 'Lowest price'));
    await tap(find.text('Choose a date'));
    await tap(find.text('OK'));
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Minimum'),
      '100',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Maximum'),
      '500',
    );
    await tap(find.widgetWithText(ChoiceChip, '20%+'));
    await tap(find.widgetWithText(ChoiceChip, '3 km'));
    await tap(find.text('Show openings'));

    expect(
      find.descendant(of: badge, matching: find.text('6')),
      findsOneWidget,
    );
    expect(find.text('Lowest price'), findsNothing);
    expect(find.text('From ₹100'), findsNothing);
    expect(find.text('Clear all filters'), findsNothing);
    expect(
      adapter.seen
          .lastWhere((request) => request.path == '/api/marketplace')
          .queryParameters,
      containsPair('discount', 20),
    );

    await tap(filters);
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Lowest price'))
          .selected,
      isTrue,
    );
    await tap(find.text('Any date'));
    await tap(find.text('Show openings'));
    expect(
      find.descendant(of: badge, matching: find.text('5')),
      findsOneWidget,
    );

    await tap(filters);
    await tap(find.text('Clear all filters'));
    await tap(find.text('Show openings'));
    expect(badge, findsNothing);
  });
}
