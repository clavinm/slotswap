import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:slotswap_mobile/app/app_router.dart';
import 'package:slotswap_mobile/core/networking/live_stream.dart';
import 'package:slotswap_mobile/features/auth/auth_session.dart';
import 'package:slotswap_mobile/features/discovery/marketplace.dart';
import 'package:slotswap_mobile/features/live/mobile_live.dart';
import 'package:slotswap_mobile/main.dart' as app;
import 'package:uuid/uuid.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'public inventory reconnects and personal activity opens the right native screen',
    (tester) async {
      const outage = bool.fromEnvironment('SLOTSWAP_TEST_STREAM_OUTAGE');
      final guest = _FixtureClient();
      final customer = _FixtureClient();
      addTearDown(guest.close);
      addTearDown(customer.close);
      if (outage) {
        addTearDown(() => _FixtureClient().restoreStream());
      }

      final prefs = SharedPreferencesAsync();
      await prefs.setBool('slotswap.onboarding.completed.v1', true);
      await prefs.setStringList('slotswap.neighbourhoods.v1', ['Mangaluru']);
      await prefs.setString('slotswap.appearance.v1', 'light');
      await prefs.setBool('slotswap.foreground-alerts.v1', true);
      app.main();
      await tester.pumpAndSettle();
      if (Platform.isAndroid) {
        await binding.convertFlutterSurfaceToImage();
        await tester.pumpAndSettle();
      }
      final container = ProviderScope.containerOf(
        tester.element(find.byType(MaterialApp)),
      );
      final session = await container.read(authSessionProvider.future);
      if (session != null) {
        await container.read(authSessionProvider.notifier).logout();
      }

      Future<void> until(bool Function() ready) async {
        for (var i = 0; i < 260 && !ready(); i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      Future<void> waitFor(Finder finder) async {
        await until(() => finder.evaluate().isNotEmpty);
        expect(finder, findsWidgets);
      }

      Future<void> tap(Finder finder) async {
        await waitFor(finder);
        if (finder.hitTestable().evaluate().isEmpty) {
          await Scrollable.ensureVisible(
            tester.element(finder.first),
            alignment: .45,
          );
          await tester.pumpAndSettle();
        }
        expect(finder.hitTestable(), findsWidgets);
        await tester.tap(finder.hitTestable().first);
        await tester.pumpAndSettle();
      }

      Future<void> link(Uri uri) async {
        await container
            .read(routerProvider)
            .routeInformationProvider
            .didPushRouteInformation(RouteInformation(uri: uri));
        await tester.pumpAndSettle();
      }

      Future<void> capture(String name) async {
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await binding.takeScreenshot(name);
      }

      Future<void> lifecycle(AppLifecycleState state) async {
        await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .handlePlatformMessage(
              SystemChannels.lifecycle.name,
              const StringCodec().encodeMessage(state.toString()),
              null,
            );
      }

      await until(
        () =>
            container.read(liveConnectionProvider) == LiveConnection.connected,
      );
      expect(container.read(liveConnectionProvider), LiveConnection.connected);

      final hour = Platform.isAndroid ? 9 : 13;
      final time = Platform.isAndroid ? '9:00 AM' : '1:00 PM';
      final offer = await guest.venueOffer(hour);
      await link(
        Uri(
          scheme: 'slotswap',
          host: 'open',
          path: '/marketplace/${offer['businessId']}',
          queryParameters: {
            'branch': offer['branchId'] as String,
            'slot': offer['id'] as String,
          },
        ),
      );
      await tap(find.text('Choose a time'));
      await waitFor(find.text('Day at a glance'));
      final timeLabel = find.text(time);
      if (timeLabel.hitTestable().evaluate().isEmpty) {
        await tester.scrollUntilVisible(
          timeLabel,
          130,
          scrollable: find.byType(Scrollable).first,
        );
      }
      await tap(timeLabel);
      final tile = find
          .ancestor(of: timeLabel, matching: find.byType(AnimatedContainer))
          .first;
      final targetHeld = find.descendant(of: tile, matching: find.text('Held'));
      await waitFor(find.descendant(of: tile, matching: find.text('Selected')));

      final guestEmail = 'live-guest-${const Uuid().v4()}@example.test';
      await guest.signUp(guestEmail, const Uuid().v4());
      final hold = await guest.reserve(offer);
      await waitFor(targetHeld);
      expect(
        find.text('That time is unavailable. Choose another opening.'),
        findsOneWidget,
      );
      await capture('01-live-hold');

      if (outage) {
        await guest.controlStream('disconnect');
        await until(
          () =>
              container.read(liveConnectionProvider) ==
              LiveConnection.reconnecting,
        );
        expect(
          container.read(liveConnectionProvider),
          LiveConnection.reconnecting,
        );
        await guest.cancel(hold);
        await tester.pump(const Duration(milliseconds: 500));
        expect(targetHeld, findsOneWidget);
        final router = GoRouter.of(tester.element(timeLabel));
        router.push('/account/connection');
        await waitFor(find.text('Reconnecting live updates'));
        await capture('02-reconnecting');
        await tester.pageBack();
        await tester.pumpAndSettle();
        await guest.controlStream('reconnect');
      } else {
        await guest.cancel(hold);
      }
      await until(
        () => timeLabel.evaluate().isNotEmpty && targetHeld.evaluate().isEmpty,
      );
      expect(timeLabel, findsOneWidget);
      expect(targetHeld, findsNothing);
      await tap(timeLabel);
      await capture('03-availability-restored');

      await link(Uri.parse('slotswap://open/bookings'));
      await tap(find.text('Sign in'));
      final email = 'live-customer-${const Uuid().v4()}@example.test';
      final password = const Uuid().v4();
      await customer.signUp(email, password);
      for (final (key, value) in [
        ('auth-email', email),
        ('auth-password', password),
      ]) {
        final field = find.descendant(
          of: find.byKey(ValueKey(key)),
          matching: find.byType(EditableText),
        );
        tester.widget<EditableText>(field).controller.text = value;
      }
      await tap(find.widgetWithText(FilledButton, 'Sign in'));
      await waitFor(find.text('No upcoming bookings'));
      // Wait for the baseline inbox so a pre-existing row never becomes a banner.
      await tester.pump(const Duration(seconds: 1));
      final selected = await customer.venueOffer(hour);
      final id = await customer.reserve(selected);
      await waitFor(find.text('Continue to payment'));

      await customer.pay(id);
      await waitFor(find.text('View ticket'));
      await waitFor(find.text('New SlotSwap notification'));
      await capture('04-live-booking');
      await tap(find.text('Open inbox'));
      await waitFor(find.text('Booking confirmed'));
      await capture('05-live-inbox');
      await tap(find.text('Booking confirmed'));
      await waitFor(find.text('Show check-in QR'));
      await capture('06-inbox-destination');

      // Another session can only change the booking through the existing authenticated API.
      await lifecycle(AppLifecycleState.paused);
      expect(container.read(liveConnectionProvider), LiveConnection.inactive);
      await customer.cancel(id);
      await lifecycle(AppLifecycleState.resumed);
      await waitFor(find.textContaining('Refunded'));
      expect(find.text('Show check-in QR'), findsNothing);
      await capture('07-resume-reconciled');
    },
  );
}

class _FixtureClient {
  final origin = Uri.parse(const String.fromEnvironment('SLOTSWAP_API_ORIGIN'));
  final _client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
  final _cookies = <String, Cookie>{};

  Future<Map<String, dynamic>> _call(
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? query,
  }) async {
    if (origin.host != '127.0.0.1' || origin.port != 3485) {
      throw StateError('Use the isolated loopback fixture on port 3485.');
    }
    final uri = origin.replace(path: path, queryParameters: query);
    final request = await (body == null
        ? _client.getUrl(uri)
        : _client.postUrl(uri));
    request.followRedirects = false;
    request.cookies.addAll(_cookies.values);
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.headers.set('origin', origin.origin);
      request.headers.set('idempotency-key', const Uuid().v4());
      request.write(jsonEncode(body));
    }
    final response = await request.close().timeout(const Duration(seconds: 10));
    for (final cookie in response.cookies) {
      _cookies[cookie.name] = cookie;
    }
    final text = await response.transform(utf8.decoder).join();
    if (response.statusCode == 204) return {};
    if (response.statusCode != 200) {
      throw StateError(
        'Local fixture returned ${response.statusCode} for $path.',
      );
    }
    return jsonDecode(text) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> venueOffer(int hour) async {
    final market = await _call(
      '/api/marketplace',
      query: {'q': 'Terrace Sports Club'},
    );
    return (market['items'] as List).cast<Map<String, dynamic>>().firstWhere(
      (offer) =>
          marketLocalTime(
            DateTime.parse(offer['startsAt'] as String),
            'Asia/Kolkata',
          ).hour ==
          hour,
    );
  }

  Future<void> signUp(String email, String password) => _call(
    '/api/auth/sign-up/email',
    body: {
      'name': 'Live Fixture Customer',
      'email': email,
      'password': password,
    },
  );

  Future<String> reserve(Map<String, dynamic> offer) async {
    final result = await _call(
      '/api/bookings/reserve',
      body: {
        'slotId': offer['id'],
        'expectedPricePaise': offer['price'],
        if (offer['dealId'] != null) 'dealId': offer['dealId'],
      },
    );
    return result['id'] as String;
  }

  Future<void> pay(String id) => _call(
    '/api/payments/checkout',
    body: {
      'id': id,
      'action': 'start',
      'terms': true,
      'simulation': true,
      'method': 'Test UPI',
    },
  );

  Future<void> cancel(String id) => _call('/api/bookings/$id/cancel', body: {});

  Future<void> controlStream(String action) =>
      _call('/__m8_local_test/$action', body: {});

  Future<void> restoreStream() async {
    try {
      await controlStream('reconnect');
    } finally {
      close();
    }
  }

  void close() => _client.close(force: true);
}
