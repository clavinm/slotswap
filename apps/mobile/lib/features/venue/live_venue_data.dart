import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/networking/api_client.dart';

final venueIdPattern = RegExp(
  r'^[0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$',
);

typedef VenueKey = ({String id, String? branch, String? slot});
typedef VenueBranch = ({String id, String name, String locality});
typedef VenueService = ({
  String id,
  String name,
  String category,
  int duration,
  int price,
});
typedef VenueResource = ({String id, String name, int capacity});
typedef VenueHour = ({int weekday, int opens, int closes});
typedef VenueReview = ({int rating, String? body});

String venueDateKey(DateTime date) => DateFormat('yyyy-MM-dd').format(date);
DateTime? venueRouteDate(String? date) {
  if (date == null || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date)) {
    return null;
  }
  final parsed = DateTime.tryParse(date);
  return parsed != null && venueDateKey(parsed) == date ? parsed : null;
}

class LiveVenue {
  LiveVenue.decode(Object? json) : this._(_Object(json));

  LiveVenue._(_Object data)
    : id = data.string('id'),
      name = data.string('name'),
      branch = _branch(data.child('branch')),
      timezone = data.child('branch').string('timezone'),
      latitude = data.child('branch').number('latitude'),
      longitude = data.child('branch').number('longitude'),
      branches = data.list('branches', (item) => _branch(_Object(item))),
      resources = data.list('resources', (item) {
        final r = _Object(item);
        return (
          id: r.string('id'),
          name: r.string('name'),
          capacity: r.integer('capacity'),
        );
      }),
      services = data.list('services', (item) {
        final s = _Object(item);
        return (
          id: s.string('id'),
          name: s.string('name'),
          category: s.string('category'),
          duration: s.integer('durationMinutes'),
          price: s.integer('pricePaise'),
        );
      }),
      hours = data.list('hours', (item) {
        final h = _Object(item);
        final day = h.integer('weekday');
        if (day > 6) throw const FormatException('Invalid operating hours');
        return (
          weekday: day,
          opens: h.integer('openMinute'),
          closes: h.integer('closeMinute'),
        );
      }),
      holidays = data.list('holidays', _date),
      images = data.list('images', (item) {
        final uri = item is String ? Uri.tryParse(item) : null;
        if (uri == null ||
            uri.scheme != 'https' ||
            uri.host.isEmpty ||
            uri.userInfo.isNotEmpty) {
          throw const FormatException('Invalid gallery URL');
        }
        return uri;
      }),
      today = data.date('today'),
      lastDate = data.date('lastDate'),
      dates = data.list('dates', _date),
      preferredDate = data.optional('preferredDate', _date),
      rating = data.optional('rating', (item) => _number(item)),
      reviewCount = data.integer('reviewCount'),
      reviews = data.list('reviews', (item) {
        final review = _Object(item);
        return (
          rating: review.integer('rating'),
          body: review.optional('body', _string),
        );
      }),
      cancellationLead = data.child('cancellation').integer('leadMinutes'),
      refundBps = data.child('cancellation').integer('refundBps');

  final String id, name, timezone;
  final VenueBranch branch;
  final double latitude, longitude;
  final List<VenueBranch> branches;
  final List<VenueService> services;
  final List<VenueResource> resources;
  final List<VenueHour> hours;
  final List<DateTime> holidays, dates;
  final List<Uri> images;
  final DateTime today, lastDate;
  final DateTime? preferredDate;
  final double? rating;
  final List<VenueReview> reviews;
  final int reviewCount, cancellationLead, refundBps;

  String get category => services.firstOrNull?.category ?? 'Appointments';

  DateTime initialDate(DateTime? requested) {
    final date = preferredDate ?? requested ?? dates.firstOrNull ?? today;
    return date.isBefore(today) || date.isAfter(lastDate) ? today : date;
  }

  Uri webUri(Uri origin, {String? slot}) => origin.replace(
    pathSegments: ['', 'marketplace', id],
    queryParameters: {'branch': branch.id, if (slot != null) 'slot': slot},
    fragment: slot == null ? null : 'reservation',
  );
}

enum LiveSlotState {
  available('Available'),
  held('Held'),
  booked('Booked'),
  blocked('Unavailable');

  const LiveSlotState(this.label);
  final String label;
}

typedef SlotQuote = ({
  String? dealId,
  int price,
  int original,
  int discount,
  DateTime? cutoff,
  DateTime? nextPrice,
});

class LiveSlot {
  LiveSlot.decode(Object? item) : this._(_Object(item));
  LiveSlot._(_Object data)
    : id = data.string('id'),
      state = LiveSlotState.values.firstWhere(
        (state) => state.name.toUpperCase() == data.string('status'),
        orElse: () => throw const FormatException('Unknown slot status'),
      ),
      startsAt = data.instant('startsAt'),
      endsAt = data.instant('endsAt'),
      service = data.string('service'),
      resource = data.string('resource'),
      serviceId = data.string('serviceId'),
      resourceId = data.string('resourceId'),
      capacity = data.integer('capacity'),
      quote = data.optional('quote', (item) {
        final quote = _Object(item);
        return (
          dealId: quote.optional('dealId', _string),
          price: quote.integer('price'),
          original: quote.integer('original'),
          discount: quote.integer('discount'),
          cutoff: quote.optional('cutoffAt', _instant),
          nextPrice: quote.optional('nextPriceAt', _instant),
        );
      }) {
    if ((state == LiveSlotState.available) != (quote != null) ||
        !endsAt.isAfter(startsAt)) {
      throw const FormatException('Inconsistent slot');
    }
  }

  final String id, service, resource, serviceId, resourceId;
  final DateTime startsAt, endsAt;
  final int capacity;
  final LiveSlotState state;
  final SlotQuote? quote;
}

typedef SlotQuery = ({
  String id,
  String branch,
  DateTime date,
  String? service,
  String? resource,
  String? preferred,
});

class SlotPage {
  SlotPage.decode(Object? json) : this._(_Object(json));
  SlotPage._(_Object data)
    : date = data.date('date'),
      today = data.date('today'),
      lastDate = data.date('lastDate'),
      observedAt = data.instant('observedAt'),
      page = data.integer('page'),
      nextPage = data.optional('nextPage', _integer),
      items = data.list('items', LiveSlot.decode);

  final DateTime date, today, lastDate, observedAt;
  final int page;
  final int? nextPage;
  final List<LiveSlot> items;
}

final venueRepositoryProvider = Provider<VenueRepository>(
  (ref) => VenueRepository(ref.watch(apiClientProvider)),
);

class VenueRepository {
  const VenueRepository(this.api);
  final ApiClient api;

  Future<LiveVenue> venue(VenueKey key, CancelToken cancel) => api.get(
    '/api/marketplace/venues/${key.id}',
    LiveVenue.decode,
    query: {
      if (key.branch != null) 'branch': key.branch,
      if (key.slot != null) 'slot': key.slot,
    },
    cancelToken: cancel,
  );

  Future<SlotPage> slots(
    SlotQuery filter,
    CancelToken cancel, {
    int page = 1,
  }) => api.get(
    '/api/marketplace/venues/${filter.id}/availability',
    SlotPage.decode,
    query: {
      'branch': filter.branch,
      'date': venueDateKey(filter.date),
      'page': page,
      if (filter.service != null) 'service': filter.service,
      if (filter.resource != null) 'resource': filter.resource,
      if (filter.preferred != null) 'slot': filter.preferred,
    },
    cancelToken: cancel,
  );
}

final venueDetailsProvider = FutureProvider.autoDispose
    .family<LiveVenue, VenueKey>((ref, key) {
      final cancel = CancelToken();
      ref.onDispose(cancel.cancel);
      return ref.watch(venueRepositoryProvider).venue(key, cancel);
    }, retry: (_, _) => null);

final venueSlotsProvider = FutureProvider.autoDispose
    .family<SlotPage, SlotQuery>((ref, query) {
      final cancel = CancelToken();
      ref.onDispose(cancel.cancel);
      return ref.watch(venueRepositoryProvider).slots(query, cancel);
    }, retry: (_, _) => null);

class _Object {
  _Object(Object? value)
    : data = value is Map<String, dynamic>
          ? value
          : throw const FormatException('Expected an object');
  final Map<String, dynamic> data;
  String string(String key) => _string(data[key]);
  int integer(String key) => _integer(data[key]);
  double number(String key) => _number(data[key]);
  DateTime date(String key) => _date(data[key]);
  DateTime instant(String key) => _instant(data[key]);
  _Object child(String key) => _Object(data[key]);
  T? optional<T>(String key, T Function(Object?) decode) =>
      data[key] == null ? null : decode(data[key]);
  List<T> list<T>(String key, T Function(Object?) decode) {
    final items = data[key];
    if (items is! List) throw const FormatException('Expected a list');
    return List.unmodifiable(items.map(decode));
  }
}

String _string(Object? value) =>
    value is String ? value : throw const FormatException('Expected a string');
int _integer(Object? value) => value is int && value >= 0
    ? value
    : throw const FormatException('Expected a non-negative integer');
double _number(Object? value) => value is num && value.isFinite
    ? value.toDouble()
    : throw const FormatException('Expected a finite number');
DateTime _date(Object? value) =>
    venueRouteDate(_string(value)) ??
    (throw const FormatException('Expected a calendar date'));
DateTime _instant(Object? value) => DateTime.parse(_string(value)).toUtc();
VenueBranch _branch(_Object data) => (
  id: data.string('id'),
  name: data.string('name'),
  locality: data.string('locality'),
);
