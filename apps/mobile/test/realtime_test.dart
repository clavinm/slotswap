import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slotswap_mobile/app/links.dart';
import 'package:slotswap_mobile/app/slotswap_app.dart';
import 'package:slotswap_mobile/core/config/api_config.dart';
import 'package:slotswap_mobile/core/networking/api_client.dart';
import 'package:slotswap_mobile/core/networking/live_stream.dart';
import 'package:slotswap_mobile/core/storage/setup_preferences.dart';
import 'package:slotswap_mobile/features/customer/customer_data.dart';
import 'package:slotswap_mobile/features/live/foreground_alerts.dart';

import 'support/app.dart';

import 'package:slotswap_mobile/features/location/location_data.dart';

const _venue = '86f54d13-1c27-41eb-b6d3-d65ba25d6d9d';
const _slot = 'a8384fb6-1cf0-47b0-ae67-0a34937542c8';

class _EventAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? body,
    Future<void>? cancel,
  ) async {
    requests.add(options);
    if (options.path == '/api/auth/get-session') {
      return ResponseBody.fromString(
        'null',
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    return ResponseBody.fromString(
      'event: sync\ndata: {}\n\n',
      200,
      headers: {
        Headers.contentTypeHeader: ['text/event-stream; charset=utf-8'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

InboxItem _notice(String id, int seconds, {bool unread = true}) => (
  id: id,
  kind: 'booking.confirmed',
  message: 'Booking confirmed',
  href: null,
  created: DateTime.utc(2026, 12, 4).add(Duration(seconds: seconds)),
  unread: unread,
);

void main() {
  testWidgets('a cold booking link survives first-run setup', (tester) async {
    tester.platformDispatcher.defaultRouteNameTestValue =
        'slotswap://open/bookings';
    addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
    final origin = Uri.parse('https://slotswap.example.test');
    final client = ApiClient(
      origin,
      cookies: CookieJar(),
      onSessionExpired: () {},
      adapter: _EventAdapter(),
    );
    addTearDown(client.close);
    final setup = MemorySetupStore(completed: false);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          apiConfigProvider.overrideWithValue(
            ApiConfig.fromValue(origin.toString()),
          ),
          apiClientProvider.overrideWithValue(client),
          setupStoreProvider.overrideWithValue(setup),
          areaLocatorProvider.overrideWithValue(() async => testCity),
        ],
        child: const SlotSwapApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use current location'));
    await tester.pumpAndSettle();
    expect(setup.completed, isTrue);
    expect(find.text('Sign in to continue'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  test(
    'only supported operating-system URLs resolve to internal destinations',
    () {
      expect(
        incomingDestination('slotswap://open/notifications'),
        '/account/notifications',
      );
      expect(incomingDestination('slotswap://open/bookings'), '/bookings');
      expect(
        incomingDestination('slotswap://open/checkout/$_venue'),
        '/reservation/$_venue/details',
      );
      expect(
        incomingDestination('slotswap://open/marketplace/$_venue?slot=$_slot'),
        '/venues/$_venue?slot=$_slot',
      );
      for (final input in [
        'https://open/checkout/$_venue',
        'slotswap://external/checkout/$_venue',
        'slotswap://host@open/checkout/$_venue',
        'slotswap://open:443/checkout/$_venue',
        'slotswap://open/checkout/$_venue?redirect=https://example.test',
        'slotswap://open/marketplace/$_venue?slot=$_slot&slot=$_venue',
        'slotswap://open/notifications#unexpected',
        'slotswap://open/account/profile',
      ]) {
        expect(incomingDestination(input), isNull);
      }
    },
  );

  test('personal streams send the same-origin session while public streams omit it', () async {
    final origin = Uri.parse('https://slotswap.example.test');
    final jar = CookieJar();
    await jar.saveFromResponse(origin, [Cookie('fixture', 'demo')..path = '/']);
    final adapter = _EventAdapter();
    final client = ApiClient(
      origin,
      cookies: jar,
      onSessionExpired: () {},
      adapter: adapter,
    );
    addTearDown(client.close);
    for (final personal in [true, false]) {
      final bytes = await client.eventStream(
        personal: personal,
        cancel: CancelToken(),
      );
      expect((await liveFrames(bytes).single).signal, LiveSignal.sync);
    }
    expect(
      adapter.requests.every((request) => request.uri.origin == origin.origin),
      isTrue,
    );
    expect(
      adapter.requests.every((request) => !request.followRedirects),
      isTrue,
    );
    expect(
      adapter.requests.map((request) => request.queryParameters['scope']),
      ['personal', 'marketplace'],
    );
    expect(
      adapter.requests.first.headers[HttpHeaders.cookieHeader] ==
          'fixture=demo',
      isTrue,
    );
    expect(
      adapter.requests.last.headers.containsKey(HttpHeaders.cookieHeader),
      isFalse,
    );
  });

  testWidgets(
    'reconnect obeys retry hints and waits for a fresh sync before invalidating',
    (tester) async {
      final connections = <StreamController<List<int>>>[];
      final signals = <LiveSignal>[];
      final status = <LiveConnection>[];
      final tokens = <CancelToken>[];
      final live = LiveStream(
        personal: false,
        open: (cancel) async {
          final input = StreamController<List<int>>();
          connections.add(input);
          tokens.add(cancel);
          return input.stream;
        },
        signal: signals.add,
        status: status.add,
        accessChanged: () => fail('Public stream revoked'),
      );
      void emit(String event) =>
          connections.last.add(utf8.encode('event: $event\ndata: {}\n\n'));

      live.start();
      await tester.pump();
      connections.single.add(utf8.encode('retry: 2500\n\n'));
      emit('availability.changed');
      emit('sync');
      emit('sync');
      emit('deal.updated');
      emit('booking.updated');
      await tester.pump();
      expect(signals, [LiveSignal.sync, LiveSignal.marketplace]);
      connections.single.addError(const SocketException('fixture disconnect'));
      await tester.pump();
      expect(status.last, LiveConnection.reconnecting);
      await tester.pump(const Duration(milliseconds: 2499));
      expect(connections, hasLength(1));
      await tester.pump(const Duration(milliseconds: 1));
      expect(connections, hasLength(2));
      emit('deal.updated');
      emit('sync');
      await tester.pump();
      expect(signals, [
        LiveSignal.sync,
        LiveSignal.marketplace,
        LiveSignal.sync,
      ]);
      live.stop();
      expect(tokens.last.isCancelled, isTrue);
      await tester.pump(const Duration(seconds: 45));
      expect(connections, hasLength(2));
      expect(status.last, LiveConnection.inactive);
      for (final connection in connections) {
        unawaited(connection.close());
      }
    },
  );

  test('a clean close schedules reconnection even after sync', () async {
    final retry = Completer<void>();
    final live = LiveStream(
      personal: false,
      open: (_) async => Stream<List<int>>.value(
        utf8.encode('retry: 1500\n\nevent: sync\ndata: {}\n\n'),
      ),
      signal: (_) {},
      status: (status) {
        if (status == LiveConnection.reconnecting && !retry.isCompleted) {
          retry.complete();
        }
      },
      accessChanged: () {},
    );
    addTearDown(live.stop);
    live.start();
    await retry.future.timeout(const Duration(seconds: 2));
  });

  testWidgets(
    'private access change closes the connection without replaying stale frames',
    (tester) async {
      final input = StreamController<List<int>>();
      final signals = <LiveSignal>[];
      late CancelToken token;
      var revocations = 0;
      final live = LiveStream(
        personal: true,
        open: (cancel) async {
          token = cancel;
          return input.stream;
        },
        signal: signals.add,
        status: (_) {},
        accessChanged: () => revocations++,
      );
      live.start();
      await tester.pump();
      input.add(
        utf8.encode(
          'event: sync\ndata: {}\n\nevent: notification.created\ndata: {}\n\n'
          'event: access.changed\ndata: {}\n\nevent: booking.updated\ndata: {}\n\n',
        ),
      );
      await tester.pump();
      expect(signals, [LiveSignal.sync, LiveSignal.notification]);
      expect(revocations, 1);
      expect(token.isCancelled, isTrue);
      unawaited(input.close());
    },
  );

  test(
    'foreground banners suppress old, duplicate and previously read inbox rows',
    () {
      final state = NoticeSnapshot();
      expect(state.hasNewUnread('person-a', [_notice('initial', 0)]), isFalse);
      expect(
        state.hasNewUnread('person-a', [
          _notice('new', 2),
          _notice('initial', 0),
        ]),
        isTrue,
      );
      expect(state.hasNewUnread('person-a', [_notice('new', 2)]), isFalse);
      expect(
        state.hasNewUnread('person-a', [_notice('read', 3, unread: false)]),
        isFalse,
      );
      expect(
        state.hasNewUnread('person-b', [_notice('already-unread', 4)]),
        isFalse,
      );
      expect(
        state.hasNewUnread('person-b', [
          _notice('other', 4),
          _notice('already-unread', 4),
        ]),
        isTrue,
      );
    },
  );
}
