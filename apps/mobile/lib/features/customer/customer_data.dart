import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/networking/api_client.dart';
import '../auth/auth_session.dart';

enum BookingHistory { upcoming, completed, cancelled }

typedef CustomerPage<T> = ({List<T> items, int? next});
typedef NamedChoice = ({String id, String name});
typedef VenueSummary = ({
  String id,
  String name,
  String? branch,
  String? locality,
  String? category,
  Uri? photo,
});
typedef BookingEvent = ({String status, DateTime at});
typedef BookingReview = ({int rating, String body, Map<String, int> aspects});

BookingReview decodeBookingReview(Object? json) {
  if (json case {'rating': final int rating, 'body': final String body}
      when rating >= 1 && rating <= 5) {
    return (
      rating: rating,
      body: body,
      aspects: Map<String, int>.from((json as Map)['aspects'] as Map? ?? {}),
    );
  }
  throw const FormatException('Invalid booking review');
}

typedef BookingSummary = ({
  BookingReview? review,
  List<BookingEvent> timeline,
  String id,
  String status,
  String service,
  VenueSummary venue,
  DateTime starts,
  DateTime ends,
  String zone,
  int amount,
});
typedef AlertCriteria = ({
  String categoryId,
  String? businessId,
  String? resourceId,
  String locality,
  DateTime starts,
  DateTime ends,
  int budget,
  Set<String> channels,
});
typedef SlotAlert = ({
  String id,
  AlertCriteria criteria,
  String category,
  String? business,
  String? resource,
});
typedef MatchingSlot = ({
  String id,
  VenueSummary venue,
  String service,
  DateTime starts,
  String zone,
  int amount,
});
typedef InboxItem = ({
  String id,
  String kind,
  String message,
  String? href,
  DateTime created,
  bool unread,
});
typedef InboxPage = ({
  CustomerPage<InboxItem> page,
  int unread,
  Set<String> channels,
});

const channelLabels = {
  'in_app': 'In-app',
  'email': 'Email (simulated)',
  'whatsapp': 'WhatsApp (simulated)',
};

final customerIdProvider = Provider<String?>((ref) {
  final user = ref.watch(authSessionProvider).value;
  return user?.role == 'ADMIN' ? null : user?.id;
});

final customerRepositoryProvider = Provider<CustomerRepository>(
  (ref) => CustomerRepository(ref.watch(apiClientProvider)),
);

final bookingHistoryProvider = FutureProvider.autoDispose
    .family<CustomerPage<BookingSummary>, (BookingHistory, int)>((ref, query) {
      _requireCustomer(ref);
      return ref.watch(customerRepositoryProvider).bookings(query.$1, query.$2);
    }, retry: (_, _) => null);

final savedListProvider = FutureProvider.autoDispose
    .family<CustomerPage<VenueSummary>, int>((ref, page) {
      _requireCustomer(ref);
      return ref.watch(customerRepositoryProvider).saved(page);
    }, retry: (_, _) => null);

final alertsProvider = FutureProvider.autoDispose
    .family<CustomerPage<SlotAlert>, int>((ref, page) {
      _requireCustomer(ref);
      return ref.watch(customerRepositoryProvider).alerts(page);
    }, retry: (_, _) => null);

final matchesProvider = FutureProvider.autoDispose
    .family<CustomerPage<MatchingSlot>, int>((ref, page) {
      _requireCustomer(ref);
      return ref.watch(customerRepositoryProvider).matches(page);
    }, retry: (_, _) => null);

final inboxProvider = FutureProvider.autoDispose.family<InboxPage, int>((
  ref,
  page,
) {
  _requireCustomer(ref);
  return ref.watch(customerRepositoryProvider).inbox(page);
}, retry: (_, _) => null);

void _requireCustomer(Ref ref) {
  if (ref.watch(customerIdProvider) == null) {
    throw StateError('Customer session required');
  }
}

class CustomerRepository {
  const CustomerRepository(this._api);
  final ApiClient _api;

  Future<CustomerPage<BookingSummary>> bookings(
    BookingHistory group,
    int page,
  ) => _api.get(
    '/api/bookings',
    (json) => _page(
      json,
      (m) => (
        id: m.text('id'),
        status: m.text('status'),
        review: m.values['review'] == null
            ? null
            : decodeBookingReview(m.values['review']),
        timeline: [
          for (final entry in m.values['timeline'] as List? ?? [])
            (
              status: _Object(entry).text('status'),
              at: _Object(entry).instant('at'),
            ),
        ],
        service: m.text('service'),
        venue: (
          id: m.text('businessId'),
          name: m.text('venue'),
          branch: m.text('branchId'),
          locality: m.text('branch'),
          category: m.text('category'),
          photo: m.photo,
        ),
        starts: m.instant('startsAt'),
        ends: m.instant('endsAt'),
        zone: m.text('timezone'),
        amount: m.amount('pricePaise'),
      ),
    ),
    query: {'history': group.name, 'page': page},
    authenticated: true,
  );

  Future<CustomerPage<VenueSummary>> saved(int page) => _api.get(
    '/api/favourites',
    (json) => _page(
      json,
      (m) => (
        id: m.text('id'),
        name: m.text('name'),
        branch: m.maybeText('branchId'),
        locality: m.maybeText('locality'),
        category: m.maybeText('category'),
        photo: m.photo,
      ),
    ),
    query: {'page': page},
    authenticated: true,
  );

  Future<Set<String>> savedIds(Iterable<String> ids) => _api.get(
    '/api/favourites',
    (json) => _Object(json).strings('ids'),
    query: {'ids': ids.join(',')},
    authenticated: true,
  );

  Future<void> save(String venue, bool saved) =>
      _write('/api/favourites', {'businessId': venue, 'saved': saved});

  Future<CustomerPage<SlotAlert>> alerts(int page) => _api.get(
    '/api/waitlists',
    (json) => _page(
      json,
      (m) => (
        id: m.text('id'),
        category: m.object('category').text('name'),
        business: m.childName('business'),
        resource: m.childName('resource'),
        criteria: (
          categoryId: m.text('categoryId'),
          businessId: m.maybeText('businessId'),
          resourceId: m.maybeText('resourceId'),
          locality: m.text('locality'),
          starts: m.instant('startsAt'),
          ends: m.instant('endsAt'),
          budget: m.amount('maxPricePaise'),
          channels: m.strings('channels'),
        ),
      ),
    ),
    query: {'page': page},
    authenticated: true,
  );

  Future<CustomerPage<MatchingSlot>> matches(int page) => _api.get(
    '/api/waitlists',
    (json) => _page(
      json,
      (m) => (
        id: m.text('id'),
        service: m.text('service'),
        venue: (
          id: m.text('businessId'),
          name: m.text('venue'),
          branch: m.text('branchId'),
          locality: m.text('locality'),
          category: m.text('category'),
          photo: m.photo,
        ),
        starts: m.instant('startsAt'),
        zone: m.text('timezone'),
        amount: m.amount('pricePaise'),
      ),
    ),
    query: {'view': 'matches', 'page': page},
    authenticated: true,
  );

  Future<CustomerPage<NamedChoice>> alertVenues(
    String category,
    String locality,
    String query,
    int page,
  ) => _api.get(
    '/api/waitlists',
    (json) => _page(json, (m) => (id: m.text('id'), name: m.text('name'))),
    query: {
      'view': 'venues',
      'categoryId': category,
      'locality': locality,
      'q': query,
      'page': page,
    },
    authenticated: true,
  );

  Future<void> saveAlert(
    AlertCriteria data, {
    String? id,
    required String key,
  }) => _write('/api/waitlists', {
    'action': id == null ? 'join' : 'edit',
    if (id != null) 'id': id,
    'categoryId': data.categoryId,
    if (data.businessId != null) 'businessId': data.businessId,
    if (data.resourceId != null) 'resourceId': data.resourceId,
    'locality': data.locality,
    'startsAt': data.starts.toUtc().toIso8601String(),
    'endsAt': data.ends.toUtc().toIso8601String(),
    'maxPricePaise': data.budget,
    'channels': data.channels.toList()..sort(),
  }, key: key);

  Future<void> deleteAlert(String id) =>
      _write('/api/waitlists', {'action': 'leave', 'id': id});

  Future<InboxPage> inbox(int page) => _api.get(
    '/api/notifications',
    (json) {
      final m = _Object(json);
      return (
        unread: m.amount('unreadCount'),
        channels: m.strings('channels'),
        page: _page(
          json,
          (item) => (
            id: item.text('id'),
            kind: item.text('kind'),
            message: item.text('message'),
            href: item.maybeText('href'),
            created: item.instant('createdAt'),
            unread: item.values['readAt'] == null,
          ),
        ),
      );
    },
    query: {'page': page},
    authenticated: true,
  );

  Future<void> markRead(String? id) => _write('/api/notifications', {
    'action': id == null ? 'readAll' : 'read',
    if (id != null) 'id': id,
  });

  Future<void> saveChannels(Set<String> channels) => _write(
    '/api/notifications',
    {'action': 'preferences', 'channels': channels.toList()},
  );

  Future<void> saveReview(String id, BookingReview review) => _write(
    '/api/bookings/$id/review',
    {'rating': review.rating, 'body': review.body, 'aspects': review.aspects},
  );

  Future<void> rename(String name) => _write('/api/account', {'name': name});

  Future<void> _write(String path, Map<String, Object?> data, {String? key}) =>
      _api.post(
        path,
        data,
        (json) {
          _Object(json).text('message');
        },
        authenticated: true,
        idempotencyKey: key ?? const Uuid().v4(),
      );
}

CustomerPage<T> _page<T>(Object? json, T Function(_Object) parse) {
  final m = _Object(json);
  final items = m.values['items'];
  if (items is! List) throw const FormatException('Missing items');
  return (
    items: items.map((item) => parse(_Object(item))).toList(growable: false),
    next: m.values['nextPage'] == null ? null : m.amount('nextPage'),
  );
}

class _Object {
  _Object(Object? value)
    : values = value is Map<String, dynamic>
          ? value
          : throw const FormatException('Invalid customer response');
  final Map<String, dynamic> values;
  String text(String key) => values[key] is String
      ? values[key] as String
      : throw const FormatException('Invalid customer text');
  String? maybeText(String key) => values[key] == null ? null : text(key);
  String? childName(String key) =>
      values[key] == null ? null : object(key).text('name');
  _Object object(String key) => _Object(values[key]);
  int amount(String key) {
    final value = values[key];
    if (value is int && value >= 0) return value;
    throw const FormatException('Invalid customer number');
  }

  DateTime instant(String key) => DateTime.parse(text(key)).toUtc();
  Set<String> strings(String key) {
    final list = values[key];
    if (list is List && list.every((item) => item is String)) {
      return list.cast<String>().toSet();
    }
    throw const FormatException('Invalid customer list');
  }

  Uri? get photo {
    final uri = Uri.tryParse(maybeText('photo') ?? '');
    return uri?.scheme == 'https' &&
            uri!.host.isNotEmpty &&
            uri.userInfo.isEmpty
        ? uri
        : null;
  }
}
