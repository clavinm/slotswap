import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:slotswap_mobile/main.dart' as app;

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('native venue and live appointment selection', (tester) async {
    expect(const String.fromEnvironment('SLOTSWAP_API_ORIGIN'), isNotEmpty);
    final prefs = SharedPreferencesAsync();
    await prefs.setBool('slotswap.onboarding.completed.v1', true);
    await prefs.setStringList('slotswap.neighbourhoods.v1', ['Mangaluru']);
    app.main();
    await tester.pumpAndSettle();
    if (Platform.isAndroid) {
      await binding.convertFlutterSurfaceToImage();
      await tester.pumpAndSettle();
    }

    Future<void> tap(Finder finder) async {
      if (finder.hitTestable().evaluate().isEmpty) {
        await tester.ensureVisible(finder);
      }
      expect(finder.hitTestable(), findsOneWidget);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> capture(String name) async {
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await binding.takeScreenshot(name);
    }

    Future<void> awaitText(String label) async {
      final text = find.text(label);
      for (
        var attempt = 0;
        attempt < 60 && text.evaluate().isEmpty;
        attempt++
      ) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      if (text.evaluate().isEmpty) {
        await capture('unexpected-venue-state');
      }
      expect(text, findsOneWidget);
    }

    await tap(find.text('Explore'));
    final field = tester.widget<TextField>(find.byType(TextField));
    field.controller!.text = 'Terrace Sports';
    field.onSubmitted!(field.controller!.text);
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tap(find.text('Terrace Sports Club').first);
    await awaitText('Terrace Courts · Kadri');
    expect(find.text('★ 5.0 · 1 review'), findsOneWidget);
    await capture('01-venue');
    await tester.drag(find.byType(PageView), const Offset(-290, 0));
    await tester.pumpAndSettle();
    expect(find.text('Category photos · 2 / 3'), findsOneWidget);
    await capture('02-gallery');
    await tap(find.byTooltip('Save venue'));
    expect(find.byTooltip('Remove saved venue'), findsOneWidget);

    await tap(find.text('Choose a time'));
    await awaitText('Day at a glance');
    expect(find.text('9:00 AM'), findsOneWidget);
    expect(find.text('Held'), findsOneWidget);
    expect(find.text('Selected'), findsOneWidget);
    await capture('03-slots');
    if (const bool.fromEnvironment('SLOTSWAP_TEST_LIVE_VENUE')) {
      final fixture = _LiveFixture();
      try {
        final booking = await fixture.hold();
        try {
          final notice = find.text(
            'That time is unavailable. Choose another opening.',
          );
          for (
            var attempt = 0;
            attempt < 60 && notice.evaluate().isEmpty;
            attempt++
          ) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(notice, findsOneWidget);
          expect(find.text('Selected'), findsNothing);
          await capture('08-live-invalidation');
        } finally {
          await fixture.cancel(booking);
        }
      } finally {
        fixture.close();
      }
    }
    await tap(find.text('All resources'));
    await capture('04-filter');
    await tap(find.widgetWithText(ListTile, 'Terrace Court'));
    expect(find.text('Held'), findsNothing);
    await tap(find.text('1:00 PM'));
    expect(find.text('Selected'), findsOneWidget);
    expect(
      find.widgetWithText(FilledButton, 'Reserve and pay'),
      findsOneWidget,
    );
    await capture('05-selection');
    await tap(find.byTooltip('Open calendar'));
    await capture('06-calendar');
    Navigator.pop(tester.element(find.byType(DatePickerDialog)));
    await tester.pumpAndSettle();
    await tap(find.byTooltip('Back'));
    expect(find.text('Terrace Courts · Kadri'), findsOneWidget);
    await tap(find.widgetWithText(ChoiceChip, 'Bejai'));
    await awaitText('Terrace Riverside · Bejai');
    await tap(find.text('Choose a time'));
    expect(find.text('No times on this date'), findsOneWidget);
    await capture('07-empty');
  });
}

class _LiveFixture {
  final _origin = Uri.parse(
    const String.fromEnvironment('SLOTSWAP_API_ORIGIN'),
  );
  final _client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
  final _cookies = <String, Cookie>{};

  Future<Object?> _call(
    String path, {
    Map<String, Object?>? body,
    Map<String, String>? query,
  }) async {
    if (_origin.host != '127.0.0.1') {
      throw StateError('Use the isolated loopback server');
    }
    final uri = _origin.replace(path: path, queryParameters: query);
    final request = await (body == null
        ? _client.getUrl(uri)
        : _client.postUrl(uri));
    request.followRedirects = false;
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.headers.set('origin', _origin.origin);
      request.headers.set('idempotency-key', _uuid());
      request.cookies.addAll(_cookies.values);
      request.write(jsonEncode(body));
    }
    final response = await request.close().timeout(const Duration(seconds: 10));
    for (final cookie in response.cookies) {
      _cookies[cookie.name] = cookie;
    }
    final result = await response.transform(utf8.decoder).join();
    if (response.statusCode != 200) {
      throw StateError('Local fixture returned ${response.statusCode}');
    }
    return jsonDecode(result);
  }

  Future<String> hold() async {
    final market = await _call(
      '/api/marketplace',
      query: {'q': 'Terrace Sports Club'},
    ) as Map;
    final offer = (market['items'] as List).first as Map;
    await _call(
      '/api/auth/sign-up/email',
      body: {
        'name': 'Venue test customer',
        'email': '${_uuid()}@example.test',
        'password': _uuid(),
      },
    );
    final booking = await _call(
      '/api/bookings/reserve',
      body: {
        'slotId': offer['id'],
        'dealId': offer['dealId'],
        'expectedPricePaise': offer['price'],
      },
    ) as Map;
    return booking['id'] as String;
  }

  Future<void> cancel(String id) async =>
      _call('/api/bookings/$id/cancel', body: {});

  void close() => _client.close(force: true);

  static String _uuid() {
    final random = Random.secure();
    String segment(int size) =>
        List.generate(size, (_) => random.nextInt(16).toRadixString(16)).join();
    return '${segment(8)}-${segment(4)}-4${segment(3)}-a${segment(3)}-${segment(12)}';
  }
}
