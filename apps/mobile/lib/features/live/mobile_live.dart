import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/api_config.dart';
import '../../core/networking/api_client.dart';
import '../../core/networking/live_stream.dart';
import '../auth/auth_session.dart';
import '../customer/customer_data.dart';
import '../discovery/marketplace.dart';
import '../venue/live_venue_data.dart';

final mobileLiveProvider = Provider.autoDispose<MobileLive>((ref) {
  final live = MobileLive(ref);
  ref.onDispose(live.dispose);
  return live;
});

final liveConnectionProvider =
    NotifierProvider<MarketConnection, LiveConnection>(MarketConnection.new);

class MarketConnection extends Notifier<LiveConnection> {
  @override
  LiveConnection build() => LiveConnection.inactive;

  void update(LiveConnection value) => state = value;
}

final bookingSignalProvider = NotifierProvider<BookingSignal, int>(
  BookingSignal.new,
);

class BookingSignal extends Notifier<int> {
  @override
  int build() => 0;

  void refresh() => state++;
}

class MobileLive {
  MobileLive(this._ref) {
    _ref.listen(customerIdProvider, (_, id) {
      _account = id;
      _resetPersonal();
    });
  }

  final Ref _ref;
  final _availability = StreamController<void>.broadcast();
  final Set<LiveSignal> _pending = {};
  Timer? _batch;
  LiveStream? _market, _personal;
  String? _account;
  bool _foreground = false;
  bool _disposed = false;

  Stream<void> get availability => _availability.stream;

  bool get _enabled =>
      _ref.read(liveMarketProvider) &&
      _ref.read(apiConfigProvider).origin != null;

  void resume() {
    if (_foreground || !_enabled) return;
    _foreground = true;
    _account = _ref.read(customerIdProvider);
    _market = _open(personal: false)..start();
    _resetPersonal();
  }

  void pause() {
    if (!_foreground) return;
    _foreground = false;
    _market?.stop();
    _market = null;
    _resetPersonal();
    _batch?.cancel();
    _batch = null;
    _pending.clear();
  }

  void reconnect() {
    if (!_foreground) return;
    pause();
    resume();
  }

  void _resetPersonal() {
    _personal?.stop();
    _personal = null;
    _pending.removeAll({LiveSignal.bookings, LiveSignal.inbox});
    if (_foreground && _account != null) {
      _personal = _open(personal: true)..start();
    }
  }

  LiveStream _open({required bool personal}) => LiveStream(
    personal: personal,
    open: (cancel) => _ref
        .read(apiClientProvider)
        .eventStream(personal: personal, cancel: cancel),
    signal: (event) => _queue(event, personal: personal),
    status: (status) {
      if (!_disposed && !personal) {
        _ref.read(liveConnectionProvider.notifier).update(status);
      }
    },
    accessChanged: () {
      if (!_disposed && _foreground) {
        unawaited(_ref.read(authSessionProvider.notifier).refresh());
      }
    },
  );

  void _queue(LiveSignal event, {required bool personal}) {
    if (event == LiveSignal.sync) {
      _pending.addAll(
        personal
            ? {LiveSignal.bookings, LiveSignal.inbox}
            : {LiveSignal.marketplace},
      );
    } else {
      _pending.add(event == LiveSignal.notification ? LiveSignal.inbox : event);
    }
    _batch ??= Timer(const Duration(milliseconds: 220), _refresh);
  }

  void _refresh() {
    _batch = null;
    final views = Set.of(_pending);
    _pending.clear();
    if (!_foreground) return;
    if (views.contains(LiveSignal.marketplace)) {
      _ref.invalidate(marketFirstPageProvider);
      _ref.invalidate(venueDetailsProvider);
      _ref.invalidate(venueSlotsProvider);
      _ref.invalidate(matchesProvider);
      _ref.read(inventoryRefreshProvider.notifier).changed();
      _availability.add(null);
    }
    if (_account == null) return;
    if (views.contains(LiveSignal.bookings)) {
      _ref.invalidate(bookingHistoryProvider);
      _ref.read(bookingSignalProvider.notifier).refresh();
    }
    if (views.contains(LiveSignal.inbox)) _ref.invalidate(inboxProvider);
  }

  void dispose() {
    _disposed = true;
    pause();
    unawaited(_availability.close());
  }
}
