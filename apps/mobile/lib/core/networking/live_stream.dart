import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';

import 'api_failure.dart';

enum LiveConnection { inactive, connecting, connected, reconnecting }

enum LiveSignal {
  sync,
  accessChanged,
  marketplace,
  bookings,
  inbox,
  notification,
}

typedef LiveFrame = ({LiveSignal? signal, Duration? retry});

const _signals = {
  'sync': LiveSignal.sync,
  'access.changed': LiveSignal.accessChanged,
  'marketplace.updated': LiveSignal.marketplace,
  'availability.changed': LiveSignal.marketplace,
  'deal.updated': LiveSignal.marketplace,
  'booking.updated': LiveSignal.bookings,
  'notification.read': LiveSignal.inbox,
  'notification.created': LiveSignal.notification,
};

Stream<LiveFrame> liveFrames(Stream<List<int>> bytes) {
  LiveSignal? signal;
  var data = false;
  return bytes
      .map<List<int>>((chunk) => chunk)
      .timeout(const Duration(seconds: 35))
      .transform(utf8.decoder)
      .transform(const LineSplitter())
      .expand<LiveFrame>((line) {
        if (line.isEmpty) {
          final event = data ? signal : null;
          signal = null;
          data = false;
          return [if (event != null) (signal: event, retry: null)];
        }
        if (line.startsWith('event:')) {
          signal = _signals[line.substring(6).trim()];
        } else if (line.startsWith('data:') || line == 'data') {
          // Treat content as a signal. The REST read supplies the actual data.
          data = true;
        } else if (line.startsWith('retry:')) {
          final value = int.tryParse(line.substring(6).trim());
          if (value != null && value >= 0) {
            return [
              (
                signal: null,
                retry: Duration(milliseconds: value.clamp(1000, 15000)),
              ),
            ];
          }
        }
        return const [];
      });
}

typedef OpenLiveStream = Future<Stream<List<int>>> Function(CancelToken cancel);

class LiveStream {
  LiveStream({
    required this.personal,
    required this.open,
    required this.signal,
    required this.status,
    required this.accessChanged,
  });
  final bool personal;
  final OpenLiveStream open;
  final void Function(LiveSignal) signal;
  final void Function(LiveConnection) status;
  final VoidCallback accessChanged;

  bool _running = false;
  CancelToken? _cancel;
  StreamSubscription<LiveFrame>? _subscription;
  Timer? _retryTimer;
  Timer? _syncTimer;
  Duration _retry = const Duration(milliseconds: 1500);
  int _failures = 0;

  void start() {
    if (_running) return;
    _running = true;
    _failures = 0;
    status(LiveConnection.connecting);
    unawaited(_connect());
  }

  void stop() {
    if (!_running) return;
    _running = false;
    _retryTimer?.cancel();
    _disconnect();
    status(LiveConnection.inactive);
  }

  void _disconnect() {
    final cancel = _cancel;
    _cancel = null;
    _syncTimer?.cancel();
    cancel?.cancel();
    unawaited(_subscription?.cancel());
    _subscription = null;
  }

  Future<void> _connect() async {
    final cancel = CancelToken();
    _cancel = cancel;
    var synchronized = false;
    try {
      final stream = await open(cancel);
      if (_cancel != cancel) return;
      _syncTimer = Timer(const Duration(seconds: 12), () => _reconnect(cancel));
      _subscription = liveFrames(stream).listen(
        (frame) {
          if (_cancel != cancel) return;
          if (frame.retry case final Duration retry) _retry = retry;
          switch (frame.signal) {
            case LiveSignal.accessChanged when personal:
              stop();
              accessChanged();
            case LiveSignal.sync:
              if (synchronized) return;
              synchronized = true;
              _syncTimer?.cancel();
              _failures = 0;
              status(LiveConnection.connected);
              signal(LiveSignal.sync);
            case LiveSignal.marketplace when synchronized && !personal:
              signal(LiveSignal.marketplace);
            case final LiveSignal event
                when synchronized &&
                    personal &&
                    (event == LiveSignal.bookings ||
                        event == LiveSignal.inbox ||
                        event == LiveSignal.notification):
              signal(event);
            default:
              break;
          }
        },
        onError: (Object _, StackTrace __) => _reconnect(cancel),
        onDone: () => _reconnect(cancel),
      );
    } on Object catch (error) {
      if (_cancel != cancel) return;
      if (personal &&
          error is ApiFailure &&
          (error.kind == ApiFailureKind.signIn ||
              error.kind == ApiFailureKind.forbidden)) {
        stop();
        accessChanged();
      } else {
        _reconnect(cancel);
      }
    }
  }

  void _reconnect(CancelToken cancel) {
    if (_cancel != cancel || !_running) return;
    _disconnect();
    status(LiveConnection.reconnecting);
    final multiplier = 1 << _failures.clamp(0, 4);
    final delay = Duration(
      milliseconds: (_retry.inMilliseconds * multiplier).clamp(1000, 30000),
    );
    _failures++;
    _retryTimer = Timer(delay, () => unawaited(_connect()));
  }
}

typedef VoidCallback = void Function();
