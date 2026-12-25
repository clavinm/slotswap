import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:timezone/data/latest.dart' as zone_data;
import 'package:timezone/timezone.dart' as zone;

import '../../core/storage/setup_preferences.dart';
import '../../core/networking/api_client.dart';

enum MarketSort {
  soonest('Soonest'),
  price('Lowest price'),
  discount('Best savings'),
  distance('Nearest'),
  relevance('Most relevant'),
  rating('Top rated'),
  popular('Most booked');

  const MarketSort(this.label);
  final String label;
}

enum MarketCollection {
  tonight('Available tonight'),
  recovered('Recently cancelled slots');

  const MarketCollection(this.label);
  final String label;
}

typedef MarketFilters = ({
  DateTime? date,
  int? minimum,
  int? maximum,
  int discount,
  MarketSort sort,
  double? radius,
});

const defaultMarketFilters = (
  date: null,
  minimum: null,
  maximum: null,
  discount: 0,
  sort: MarketSort.soonest,
  radius: null,
);

typedef MarketQuery = ({
  MarketPlace? location,
  String keyword,
  String omitted,
  String? category,
  MarketFilters filters,
  MarketCollection? collection,
});

double defaultRadius(MarketPlace? location) => location?.city == true ? 15 : 8;

final _zones = (() {
  zone_data.initializeTimeZones();
  return zone.timeZoneDatabase.locations;
})();

DateTime marketLocalTime(DateTime instant, String timezone) =>
    zone.TZDateTime.from(instant, _zones[timezone] ?? zone.UTC);

DateTime marketToday() {
  final now = marketLocalTime(DateTime.now(), 'Asia/Kolkata');
  return DateTime(now.year, now.month, now.day);
}

String marketMoney(int paise) => NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: paise % 100 == 0 ? 0 : 2,
).format(paise / 100);

String marketAppointment(DateTime instant, String timezone) {
  final local = marketLocalTime(instant, timezone);
  final formatted = DateFormat('EEE, d MMM · h:mm a').format(local);
  return _zones.containsKey(timezone) ? formatted : '$formatted UTC';
}

typedef MarketCategory = ({String id, String name});

class MarketOffer {
  const MarketOffer({
    required this.id,
    required this.businessId,
    required this.branchId,
    required this.business,
    required this.locality,
    required this.category,
    required this.service,
    required this.resource,
    required this.timezone,
    required this.startsAt,
    required this.distance,
    required this.price,
    required this.original,
    required this.discount,
    this.image,
    this.cutoffAt,
    this.rating,
    this.reviewCount = 0,
    this.availableCount,
    this.startingPrice,
  });

  final String id, businessId, branchId, business, locality, category;
  final String service, resource, timezone;
  final DateTime startsAt;
  final double distance;
  final int price, original, discount;
  final Uri? image;
  final DateTime? cutoffAt;
  final double? rating;
  final int reviewCount;
  final int? availableCount, startingPrice;

  int get savings => original > price ? original - price : 0;

  Uri detailUri(Uri origin) => origin.replace(
    pathSegments: ['', 'marketplace', businessId],
    queryParameters: {'branch': branchId, 'slot': id},
  );

  static MarketOffer decode(Object? json) {
    if (json
        case {
          'id': final String id,
          'businessId': final String businessId,
          'branchId': final String branchId,
          'business': final String business,
          'locality': final String locality,
          'category': final String category,
          'service': final String service,
          'resource': final String resource,
          'timezone': final String timezone,
          'startsAt': final String startsAt,
          'distance': final num distance,
          'price': final int price,
          'original': final int original,
          'discount': final int discount,
          'cutoffAt': final String? cutoffAt,
          'image': final String? image,
        }
        when id.isNotEmpty &&
            businessId.isNotEmpty &&
            branchId.isNotEmpty &&
            distance.isFinite &&
            distance >= 0 &&
            price >= 0 &&
            original >= 0 &&
            discount >= 0 &&
            discount <= 100) {
      final uri = image == null ? null : Uri.tryParse(image);
      final rating = (json as Map)['rating'];
      return MarketOffer(
        id: id,
        businessId: businessId,
        branchId: branchId,
        business: business,
        locality: locality,
        category: category,
        service: service,
        resource: resource,
        timezone: timezone,
        startsAt: DateTime.parse(startsAt).toUtc(),
        distance: distance.toDouble(),
        price: price,
        original: original,
        discount: discount,
        availableCount: json['availableCount'] as int?,
        startingPrice: json['startingPrice'] as int?,
        reviewCount: json['reviewCount'] as int? ?? 0,
        rating: rating is num && rating >= 1 && rating <= 5
            ? rating.toDouble()
            : null,
        image:
            uri?.scheme == 'https' &&
                uri!.host.isNotEmpty &&
                uri.userInfo.isEmpty
            ? uri
            : null,
        cutoffAt: cutoffAt == null ? null : DateTime.parse(cutoffAt).toUtc(),
      );
    }
    throw const FormatException('Unexpected marketplace offer');
  }
}

typedef GuideVenue = ({String name, String area, String services, Uri url});

List<GuideVenue> _guideVenues(Object? raw) {
  if (raw is! List) return [];
  return [
    for (final item in raw)
      if (item case {
        'name': final String name,
        'area': final String area,
        'services': final String services,
        'url': final String source,
      })
        if (Uri.tryParse(source) case final uri?
            when uri.scheme == 'https' && uri.host.isNotEmpty)
          (name: name, area: area, services: services, url: uri),
  ];
}

typedef MarketPage = ({
  List<GuideVenue> guide,
  List<MarketOffer> items,
  Map<String, String> intentChips,
  bool needsLocation,
  String? correctedQuery,
  int total,
  int page,
  int pages,
});

Map<String, String> describeIntent(Object? raw) {
  if (raw is! Map) return {};
  String clock(int minutes) =>
      '${(minutes ~/ 60).toString().padLeft(2, "0")}:${(minutes % 60).toString().padLeft(2, "0")}';
  return {
    if (raw['day'] case final String day)
      'day': day == 'weekend' ? 'This weekend' : toBeginningOfSentenceCase(day),
    if (raw['afterMinute'] case final int value)
      'afterMinute': 'From ${clock(value)}',
    if (raw['beforeMinute'] case final int value)
      'beforeMinute': 'Before ${clock(value)}',
    if (raw['withinMinutes'] case final int value)
      'withinMinutes': 'Next $value min',
    if (raw['maxPricePaise'] case final int value)
      'maxPricePaise': 'Up to ${marketMoney(value)}',
    if (raw['minDiscountBps'] case final int value)
      'minDiscountBps': 'At least ${value / 100}% off',
    if (raw['radiusKm'] case final num value) 'radiusKm': 'Within $value km',
    if (raw['minimumCapacity'] case final int value)
      'minimumCapacity': '$value people',
  };
}

final marketRepositoryProvider = Provider<MarketRepository>(
  (ref) => MarketRepository(ref.watch(apiClientProvider)),
);

class MarketRepository {
  const MarketRepository(this._api);
  final ApiClient _api;

  Future<List<MarketCategory>> categories(CancelToken cancel) =>
      _api.get('/api/marketplace/categories', (json) {
        if (json case {'items': final List<Object?> items}) {
          return List.unmodifiable(
            items.map((item) {
              if (item case {'id': final String id, 'name': final String name}
                  when id.isNotEmpty && name.isNotEmpty) {
                return (id: id, name: name);
              }
              throw const FormatException('Unexpected marketplace category');
            }),
          );
        }
        throw const FormatException('Unexpected category catalog');
      }, cancelToken: cancel);

  Future<MarketPage> search(MarketQuery query, int page, CancelToken cancel) =>
      _api.get(
        query.keyword.isEmpty ? '/api/marketplace' : '/api/search',
        (json) {
          if (json
              case {
                'items': final List<Object?> items,
                'total': final int total,
                'page': final int page,
                'pages': final int pages,
              }
              when total >= 0 && page > 0 && page <= pages) {
            return (
              items: List.unmodifiable(items.map(MarketOffer.decode)),
              intentChips: describeIntent((json as Map)['intent']),
              guide: _guideVenues(json['guide']),
              correctedQuery: json['correctedQuery'] as String?,
              needsLocation: json['needsLocation'] == true,
              total: json['openings'] as int? ?? total,
              page: page,
              pages: pages,
            );
          }
          throw const FormatException('Unexpected marketplace page');
        },
        query: {
          ...parameters(query, page),
          if (query.keyword.isNotEmpty) 'grouped': true,
        },
        cancelToken: cancel,
      );

  static Map<String, Object> parameters(MarketQuery query, int page) {
    final filters = query.filters;
    return {
      if (query.location case final area?) ...{
        'location': 'Custom',
        'lat': area.point.latitude,
        'lng': area.point.longitude,
        'radius': filters.radius ?? defaultRadius(area),
      },
      'sort': filters.sort.name,
      if (query.omitted.isNotEmpty) 'omit': query.omitted,
      'page': page,
      if (query.keyword.isNotEmpty) 'q': query.keyword,
      if (query.category case final category?) 'category': category,
      if (filters.date case final date?)
        'date': DateFormat('yyyy-MM-dd').format(date),
      if (filters.minimum case final minimum?) 'min': minimum,
      if (filters.maximum case final maximum?) 'max': maximum,
      if (filters.discount > 0) 'discount': filters.discount,
      if (query.collection case final collection?)
        'collection': collection.name,
    };
  }
}

final marketCategoriesProvider =
    FutureProvider.autoDispose<List<MarketCategory>>((ref) {
      final cancel = CancelToken();
      ref.onDispose(cancel.cancel);
      return ref.watch(marketRepositoryProvider).categories(cancel);
    }, retry: (_, _) => null);

final marketFirstPageProvider = FutureProvider.autoDispose
    .family<MarketPage, MarketQuery>((ref, query) {
      final cancel = CancelToken();
      ref.onDispose(cancel.cancel);
      return ref.watch(marketRepositoryProvider).search(query, 1, cancel);
    }, retry: (_, _) => null);

final inventoryRefreshProvider = NotifierProvider<InventoryRefresh, int>(
  InventoryRefresh.new,
);

class InventoryRefresh extends Notifier<int> {
  @override
  int build() => 0;
  void changed() => state++;
}
