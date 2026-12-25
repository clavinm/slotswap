import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../core/config/api_config.dart';
import '../../core/networking/api_client.dart';
import '../../core/networking/api_failure.dart';
import '../venue/live_venue_data.dart';
import '../customer/customer_data.dart' show BookingReview, decodeBookingReview;

enum TestOutcome {
  success('Success'),
  failure('Failure'),
  pending('Pending'),
  delayed('Delayed callback'),
  duplicate('Duplicate callback');

  const TestOutcome(this.label);
  final String label;
}

typedef ReservationQuote = ({String slotId, String? dealId, int price});
typedef CheckoutPayment = ({
  String status,
  String? method,
  String reference,
  String? scenario,
  DateTime? dueAt,
});

class LiveCheckout {
  LiveCheckout.decode(Object? json) : this._(_Fields(json));
  LiveCheckout._(_Fields data)
    : id = data.text('id'),
      status = data.text('status'),
      expiresAt = data.optional('expiresAt', _instant),
      review = data.optional('review', decodeBookingReview),
      observedAt = _instant(data.text('observedAt')),
      startsAt = _instant(data.text('startsAt')),
      endsAt = _instant(data.text('endsAt')),
      service = data.text('service'),
      category = data.text('category'),
      resource = data.text('resource'),
      customerName = data.child('customer').text('name'),
      customerContact =
          data.child('customer').optional('phoneNumber', _text) ??
          data.child('customer').text('email'),
      business = data.child('branch').child('business').text('name'),
      businessId = data.child('branch').child('business').text('id'),
      branchId = data.child('branch').text('id'),
      branch = data.child('branch').text('name'),
      locality = data.child('branch').text('locality'),
      timezone = data.child('branch').text('timezone'),
      latitude = data.child('branch').number('latitude'),
      longitude = data.child('branch').number('longitude'),
      image = _httpsImage(data.optional('image', _text)),
      original = data.amount('originalPaise'),
      total = data.amount('pricePaise'),
      fees = data.amount('feesPaise'),
      tax = data.optional('taxPaise', (x) => x as int) ?? 0,
      dealSaving = data.optional('dealSavingPaise', (x) => x as int),
      _adjustments =
          data.optional(
            'adjustments',
            (rows) => (rows as List)
                .map(
                  (r) => (
                    code: r['code'] as String?,
                    label: (r['code'] ?? r['title']) as String,
                    amount: r['amount'] as int,
                  ),
                )
                .toList(),
          ) ??
          [],
      leadMinutes = data.child('cancellation').amount('leadMinutes'),
      refundBps = data.child('cancellation').amount('refundBps'),
      canCancel = data.flag('canCancel'),
      venueAvailable = data.flag('venueAvailable'),
      refunded = data.amount('refundedPaise'),
      simulation = data.flag('simulation'),
      gateway = data.optional('gateway', _text),
      ticket = data.optional('ticket', _token),
      redeemedAt = data.optional('redeemedAt', _instant),
      payment = data.optional('payment', (json) {
        final value = _Fields(json);
        return (
          status: value.text('status'),
          method: value.optional('method', _text),
          reference: value.text('reference'),
          scenario: value.optional('scenario', _text),
          dueAt: value.optional('dueAt', _instant),
        );
      }) {
    if (!venueIdPattern.hasMatch(id) ||
        (ticket != null && status != 'CONFIRMED') ||
        (held && expiresAt == null) ||
        !const {
          'PENDING',
          'RESERVED',
          'PAYMENT_PENDING',
          'CONFIRMED',
          'CANCELLED',
          'EXPIRED',
          'COMPLETED',
          'REFUND_PENDING',
          'REFUNDED',
        }.contains(status)) {
      throw const FormatException('Invalid checkout state');
    }
  }

  final String id,
      status,
      service,
      category,
      resource,
      customerName,
      customerContact;
  final String business, businessId, branchId, branch, locality, timezone;
  final double latitude, longitude;
  final int original, total, fees, leadMinutes, refundBps, refunded;
  final bool canCancel, simulation, venueAvailable;
  final String? gateway;
  bool get usesRazorpay => gateway == 'razorpay';
  final DateTime startsAt, endsAt, observedAt;
  final DateTime? expiresAt, redeemedAt;
  final Uri? image;
  final String? ticket;
  final CheckoutPayment? payment;
  final BookingReview? review;

  bool get held => status == 'RESERVED' || status == 'PAYMENT_PENDING';
  bool get confirmed => status == 'CONFIRMED' || status == 'COMPLETED';
  bool get failed => payment?.status == 'FAILED';
  final int tax;
  final int? dealSaving;
  final List<({String? code, String label, int amount})> _adjustments;
  List<({String label, int amount})> get adjustments => [
    for (final line in _adjustments) (label: line.label, amount: line.amount),
  ];
  List<({String code, int amount})> get coupons => [
    for (final line in _adjustments)
      if (line.code case final String code when line.amount > 0)
        (code: code, amount: line.amount),
  ];
  int get slotSaving =>
      dealSaving ?? (original > total - fees ? original - (total - fees) : 0);
  int get savings =>
      slotSaving + _adjustments.fold<int>(0, (n, a) => n + a.amount);
  Uri get directions => Uri.https('www.google.com', '/maps/dir/', {
    'api': '1',
    'destination': '$latitude,$longitude',
  });
}

final checkoutRepositoryProvider = Provider<CheckoutRepository>(
  (ref) => CheckoutRepository(ref.watch(apiClientProvider)),
);

abstract interface class PaymentProvider {
  Future<void> start(String id, String method, TestOutcome scenario);
  Future<void> reconcile(String id, {bool complete = false});
}

final paymentProvider = Provider<PaymentProvider>(
  (ref) => ref.watch(checkoutRepositoryProvider),
);

class CheckoutRepository implements PaymentProvider {
  const CheckoutRepository(this._api);
  final ApiClient _api;

  Future<LiveCheckout> read(String id, {CancelToken? cancel}) => _api.get(
    '/api/bookings/$id/checkout',
    LiveCheckout.decode,
    authenticated: true,
    cancelToken: cancel,
  );

  Future<String> reserve(ReservationQuote quote, String key) => _api.post(
    '/api/bookings/reserve',
    {
      'slotId': quote.slotId,
      if (quote.dealId != null) 'dealId': quote.dealId,
      'expectedPricePaise': quote.price,
    },
    (json) {
      final id = _Fields(json).text('id');
      if (!venueIdPattern.hasMatch(id)) {
        throw const FormatException('Invalid reservation reference');
      }
      return id;
    },
    authenticated: true,
    idempotencyKey: key,
  );

  @override
  Future<void> start(String id, String method, TestOutcome scenario) =>
      _api.post(
        '/api/payments/checkout',
        {
          'action': 'start',
          'id': id,
          'terms': true,
          'method': method,
          'scenario': scenario.name,
          'simulation': true,
        },
        (_) {},
        authenticated: true,
      );

  @override
  Future<void> reconcile(String id, {bool complete = false}) => _api.post(
    '/api/payments/checkout',
    {'action': complete ? 'complete' : 'refresh', 'id': id, 'simulation': true},
    (_) {},
    authenticated: true,
  );

  Future<Uri?> startRazorpay(String id) => _api.post(
    '/api/payments/checkout',
    {'action': 'start', 'id': id, 'terms': true, 'method': 'Hosted checkout'},
    (json) {
      final url = _Fields(json).optional('checkoutUrl', _text);
      if (url == null) return null;
      final uri = Uri.tryParse(url);
      if (uri == null ||
          uri.scheme != 'https' ||
          uri.hasPort ||
          uri.userInfo.isNotEmpty ||
          !const {
            'rzp.io',
            'razorpay.com',
            'pages.razorpay.com',
          }.contains(uri.host)) {
        throw const FormatException('Invalid payment link');
      }
      return uri;
    },
    authenticated: true,
  );

  Future<void> checkRazorpay(String id) => _api.post(
    '/api/payments/checkout',
    {'action': 'refresh', 'id': id},
    (_) {},
    authenticated: true,
  );

  Future<void> cancel(String id, String key) => _api.post(
    '/api/bookings/$id/cancel',
    {},
    (_) {},
    authenticated: true,
    idempotencyKey: key,
  );
}

final checkoutStoreProvider = Provider<CheckoutStore>(
  (ref) => CheckoutStore(
    SharedPreferencesAsync(),
    ref.watch(apiConfigProvider).origin,
  ),
);

class CheckoutStore {
  CheckoutStore(this._prefs, this._origin);
  final SharedPreferencesAsync _prefs;
  final Uri? _origin;
  final _active = <String, Future<String>>{};

  String _key(String user, String field) =>
      'slotswap.checkout.v1.${_origin?.origin}.$user.$field';

  Future<String> reserve(
    String user,
    ReservationQuote quote,
    CheckoutRepository repository,
  ) {
    final signature = jsonEncode([quote.slotId, quote.dealId, quote.price]);
    final operation = _key(user, signature);
    return _active.putIfAbsent(
      operation,
      () => _reserve(user, quote, signature, repository).whenComplete(() {
        _active.remove(operation);
      }),
    );
  }

  Future<String> _reserve(
    String user,
    ReservationQuote quote,
    String signature,
    CheckoutRepository repository,
  ) async {
    final pending = _key(user, 'pending');
    final existing = await _prefs.getStringList(pending);
    final uuid = existing?.length == 2 && existing!.first == signature
        ? existing.last
        : const Uuid().v4();
    await _prefs.setStringList(pending, [signature, uuid]);
    late final String id;
    try {
      id = await repository.reserve(quote, uuid);
    } on ApiFailure catch (issue) {
      if (issue.kind == ApiFailureKind.conflict ||
          issue.kind == ApiFailureKind.invalidInput ||
          issue.kind == ApiFailureKind.notFound ||
          issue.kind == ApiFailureKind.forbidden) {
        await _clear(pending, uuid);
      }
      rethrow;
    }
    try {
      await _clear(pending, uuid);
    } catch (_) {
      // The confirmed server response still gives the customer access to checkout.
    }
    return id;
  }

  Future<void> _clear(String pending, String uuid) async {
    if ((await _prefs.getStringList(pending))?.lastOrNull == uuid) {
      await _prefs.remove(pending);
    }
  }
}

class _Fields {
  _Fields(Object? item)
    : _data = item is Map<String, dynamic>
          ? item
          : throw const FormatException('Missing checkout fields');
  final Map<String, dynamic> _data;
  String text(String key) => _text(_data[key]);
  _Fields child(String key) => _Fields(_data[key]);
  int amount(String key) {
    final value = _data[key];
    if (value is int && value >= 0) return value;
    throw const FormatException('Invalid checkout amount');
  }

  double number(String key) {
    final value = _data[key];
    if (value is num && value.isFinite) return value.toDouble();
    throw const FormatException('Invalid checkout coordinates');
  }

  bool flag(String key) => switch (_data[key]) {
    final bool value => value,
    _ => throw const FormatException('Invalid checkout flag'),
  };
  T? optional<T>(String key, T Function(Object?) decode) =>
      _data[key] == null ? null : decode(_data[key]);
}

String _text(Object? value) => value is String
    ? value
    : throw const FormatException('Invalid checkout text');
DateTime _instant(Object? value) => DateTime.parse(_text(value)).toUtc();
String _token(Object? value) {
  final token = _text(value);
  if (RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(token)) return token;
  throw const FormatException('Invalid receipt ticket');
}

Uri? _httpsImage(String? value) {
  final uri = value == null ? null : Uri.tryParse(value);
  return uri?.scheme == 'https' && uri!.host.isNotEmpty && uri.userInfo.isEmpty
      ? uri
      : null;
}
