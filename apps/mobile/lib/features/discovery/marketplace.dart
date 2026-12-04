import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:timezone/data/latest.dart' as zone_data;
import 'package:timezone/timezone.dart' as zone;

import '../../core/config/api_config.dart';
import '../../core/networking/api_client.dart';

final liveMarketProvider = Provider<bool>(
  (ref) =>
      ref.watch(apiConfigProvider).configured &&
      !(kDebugMode && const bool.fromEnvironment('SLOTSWAP_MARKET_PREVIEW')),
);

enum MarketSort {
  soonest('Soonest'),
  price('Lowest price'),
  discount('Best savings'),
  distance('Nearest');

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
  String location,
  String keyword,
  String? category,
  MarketFilters filters,
  MarketCollection? collection,
});

double defaultRadius(String location) => location == 'Mangaluru' ? 8 : 2;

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
  });

  final String id, businessId, branchId, business, locality, category;
  final String service, resource, timezone;
  final DateTime startsAt;
  final double distance;
  final int price, original, discount;
  final Uri? image;
  final DateTime? cutoffAt;
  final double? rating;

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

typedef MarketPage = ({
  List<MarketOffer> items,
  int total,
  int page,
  int pages,
});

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
        '/api/marketplace',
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
              total: total,
              page: page,
              pages: pages,
            );
          }
          throw const FormatException('Unexpected marketplace page');
        },
        query: parameters(query, page),
        cancelToken: cancel,
      );

  static Map<String, Object> parameters(MarketQuery query, int page) {
    final filters = query.filters;
    return {
      'location': query.location,
      'radius': filters.radius ?? defaultRadius(query.location),
      'sort': filters.sort.name,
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

typedef SavedMarketVenue = ({
  String id,
  String name,
  String branch,
  String? slot,
});

final marketSavedProvider =
    NotifierProvider<MarketSaved, Map<String, SavedMarketVenue>>(
      MarketSaved.new,
    );

class MarketSaved extends Notifier<Map<String, SavedMarketVenue>> {
  @override
  Map<String, SavedMarketVenue> build() => const {};

  void toggle(SavedMarketVenue venue) {
    final updated = {...state};
    if (updated.remove(venue.id) == null) updated[venue.id] = venue;
    state = Map.unmodifiable(updated);
  }
}
