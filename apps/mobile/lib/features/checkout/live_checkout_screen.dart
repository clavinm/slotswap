import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../core/config/api_config.dart';
import '../../core/networking/api_failure.dart';
import '../../shared/design.dart';
import '../auth/auth_session.dart';
import '../discovery/market_widgets.dart';
import '../discovery/marketplace.dart';
import '../customer/customer_data.dart';
import '../venue/live_venue_data.dart';
import '../live/mobile_live.dart';
import 'live_checkout_data.dart';
import 'payment_screen.dart';

class LiveCheckoutScreen extends ConsumerStatefulWidget {
  const LiveCheckoutScreen(this.id, {super.key, this.details = false});
  final String id;
  final bool details;
  @override
  ConsumerState<LiveCheckoutScreen> createState() => _LiveCheckoutState();
}

class _LiveCheckoutState extends ConsumerState<LiveCheckoutScreen> {
  late final AppLifecycleListener _lifecycle;
  final Stopwatch _age = Stopwatch();
  final String _cancelKey = const Uuid().v4();
  Timer? _tick;
  CancelToken? _read;
  LiveCheckout? _booking;
  Object? _error;
  bool _busy = false;
  bool _active = true;
  bool _showQr = false;
  bool _unverified = false;
  Duration _lastPoll = Duration.zero;

  DateTime? get _now => _booking?.observedAt.add(_age.elapsed);
  Duration get _remaining =>
      _booking?.expiresAt?.difference(_now!) ?? Duration.zero;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        if (state == AppLifecycleState.resumed && !_active) {
          _active = true;
          _startClock();
          if (!_busy) unawaited(_refresh());
        } else if (state == AppLifecycleState.paused ||
            state == AppLifecycleState.hidden ||
            state == AppLifecycleState.detached) {
          _active = false;
          _tick?.cancel();
          _read?.cancel();
        }
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _startClock();
      unawaited(_refresh());
    });
  }

  void _startClock() {
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      final booking = _booking;
      if (booking == null || _busy || _read != null) return;
      final due = booking.payment?.dueAt;
      if (booking.held) setState(() {});
      if (booking.held &&
          _remaining <= Duration.zero &&
          (_age.elapsed - _lastPoll).inSeconds >= 3) {
        _lastPoll = _age.elapsed;
        unawaited(_refresh());
      } else if (booking.simulation &&
          booking.status == 'PAYMENT_PENDING' &&
          booking.payment?.scenario == 'delayed' &&
          due != null &&
          !_now!.isBefore(due) &&
          (_age.elapsed - _lastPoll).inSeconds >= 3) {
        _lastPoll = _age.elapsed;
        unawaited(_command((api) => api.reconcile(widget.id)));
      } else if ((booking.status == 'PAYMENT_PENDING' ||
              booking.status == 'REFUND_PENDING' ||
              booking.ticket != null) &&
          (_age.elapsed - _lastPoll).inSeconds >= 10) {
        _lastPoll = _age.elapsed;
        unawaited(_refresh());
      }
    });
  }

  Future<void> _refresh() async {
    if (!mounted || !_active) return;
    _read?.cancel();
    final cancel = CancelToken();
    _read = cancel;
    try {
      final result = await ref
          .read(checkoutRepositoryProvider)
          .read(widget.id, cancel: cancel);
      if (!mounted || _read != cancel) return;
      if (_booking != null && _booking!.status != result.status) {
        ref.invalidate(bookingHistoryProvider);
      }
      setState(() {
        _booking = result;
        _error = null;
        _unverified = false;
        if (result.ticket == null) _showQr = false;
        _lastPoll = Duration.zero;
        _age
          ..reset()
          ..start();
      });
    } catch (error) {
      if (!mounted || _read != cancel || cancel.isCancelled) return;
      setState(() {
        _error = error;
        _unverified = true;
        if (error is ApiFailure &&
            const [
              ApiFailureKind.signIn,
              ApiFailureKind.notFound,
              ApiFailureKind.forbidden,
            ].contains(error.kind)) {
          _booking = null;
          _showQr = false;
        }
      });
    } finally {
      if (_read == cancel) _read = null;
    }
  }

  Future<void> _command(Future<void> Function(CheckoutRepository) run) async {
    if (_busy || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    _read?.cancel();
    final prior = _booking;
    Object? problem;
    try {
      await run(ref.read(checkoutRepositoryProvider));
    } catch (error) {
      problem = error;
    }
    if (!mounted) return;
    await _refresh();
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (_error == null &&
          problem != null &&
          _booking?.status == prior?.status &&
          _booking?.payment == prior?.payment) {
        _error = problem;
      }
    });
  }

  Future<void> _askCancel() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          _booking?.held == true
              ? 'Cancel this reservation?'
              : 'Cancel this booking?',
        ),
        content: Text(
          _booking?.held == true
              ? 'This will release the time for another customer.'
              : 'The cancellation terms apply to your test payment.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep booking'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cancel booking'),
          ),
        ],
      ),
    );
    if (mounted && confirmed == true) {
      await _command((api) async {
        await api.cancel(widget.id, _cancelKey);
        if (!mounted) return;
        ref.invalidate(bookingHistoryProvider);
        ref.invalidate(marketFirstPageProvider);
        ref.invalidate(venueSlotsProvider);
        ref.invalidate(venueDetailsProvider);
        ref.invalidate(matchesProvider);
        ref.read(inventoryRefreshProvider.notifier).changed();
      });
    }
  }

  String get _holdLabel {
    final seconds = _remaining.isNegative
        ? 0
        : (_remaining.inMilliseconds / 1000).ceil();
    return 'Hold ${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _tick?.cancel();
    _read?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(bookingSignalProvider, (_, _) {
      if (!_busy) unawaited(_refresh());
    });
    ref.listen(authSessionProvider, (before, after) {
      if (after.isLoading) return;
      if (before?.value?.id != after.value?.id || after.value == null) {
        _read?.cancel();
        setState(() {
          _booking = null;
          _showQr = false;
          _error = const ApiFailure(ApiFailureKind.signIn);
        });
        if (after.value != null) unawaited(_refresh());
      }
    });
    final booking = _booking;
    final issue = _error;
    final error = issue == null ? null : marketError(issue);
    if (booking != null &&
        booking.status == 'RESERVED' &&
        booking.payment == null &&
        booking.simulation) {
      return NativePaymentScreen(
        booking: booking,
        holdLabel: _holdLabel,
        busy: _busy,
        canPay: _remaining > Duration.zero && !_unverified,
        onCheck: _unverified && !_busy ? _refresh : null,
        error: error,
        onPay: (method, outcome) =>
            _command((api) => api.start(widget.id, method, outcome)),
        onCancel: booking.canCancel && !_busy ? _askCancel : null,
      );
    }
    if (booking == null) {
      final signIn = issue is ApiFailure && issue.kind == ApiFailureKind.signIn;
      return Scaffold(
        appBar: AppBar(title: const Text('Checkout')),
        body: error == null
            ? const Center(
                child: CircularProgressIndicator(
                  semanticsLabel: 'Loading checkout',
                ),
              )
            : Center(
                child: MarketStatus(
                  title: signIn
                      ? 'Sign in to view this booking'
                      : 'Booking couldn’t load',
                  detail: error,
                  action: signIn ? 'Sign in' : 'Try again',
                  onAction: () async {
                    if (signIn) await context.push('/booking-sign-in');
                    if (mounted) await _refresh();
                  },
                ),
              ),
      );
    }
    if (booking.confirmed) return _confirmation(booking, error);
    return _status(booking, error);
  }

  Widget _status(LiveCheckout booking, String? error) {
    final pending = booking.status == 'PAYMENT_PENDING';
    final delayed = booking.payment?.scenario == 'delayed';
    final origin = ref.watch(apiConfigProvider).origin;
    final title = switch (booking.status) {
      'PAYMENT_PENDING' => 'Payment pending',
      'EXPIRED' => 'Reservation expired',
      'REFUND_PENDING' => 'Refund pending',
      'REFUNDED' => 'Payment refunded',
      'CANCELLED' when booking.failed => 'Payment unsuccessful',
      'CANCELLED' => 'Booking cancelled',
      _ => 'Reservation checkout',
    };
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          CheckoutOrder(booking),
          const SizedBox(height: 16),
          if (booking.held) Text(_holdLabel, style: type(16, weight: 800)),
          if (pending) ...[
            Text(
              delayed
                  ? 'The test confirmation is scheduled. This screen will update automatically.'
                  : 'Awaiting test payment confirmation.',
            ),
            const SizedBox(height: 12),
            if (booking.simulation)
              OutlinedButton(
                onPressed: _busy
                    ? null
                    : () => _command((api) => api.reconcile(widget.id)),
                child: const Text('Check payment status'),
              ),
            if (booking.simulation && booking.payment?.scenario == 'pending')
              FilledButton(
                onPressed: _busy
                    ? null
                    : () => _command(
                        (api) => api.reconcile(widget.id, complete: true),
                      ),
                child: const Text('Complete simulated payment'),
              ),
          ],
          if (_busy)
            const LinearProgressIndicator(semanticsLabel: 'Updating checkout'),
          if (error != null) Text(error),
          if (booking.failed) const Text('Your reservation was released.'),
          if (booking.held && !booking.simulation && origin != null)
            FilledButton(
              onPressed: () => openMarketLink(
                context,
                ref,
                origin.replace(path: '/checkout/${booking.id}'),
              ),
              child: const Text('Open SlotSwap web checkout'),
            ),
          if (booking.canCancel)
            TextButton(
              onPressed: _busy ? null : _askCancel,
              child: const Text('Cancel reservation'),
            ),
          if (!booking.held && booking.venueAvailable)
            PrimaryAction(
              'Book again',
              onPressed: () => context.push(
                liveVenueLocation(booking.businessId, branch: booking.branchId),
              ),
            )
          else if (!booking.held)
            PrimaryAction(
              'Find another appointment',
              onPressed: () => context.go('/explore'),
            ),
          const SizedBox(height: 8),
          _ReceiptFacts(booking),
        ],
      ),
    );
  }

  Widget _confirmation(LiveCheckout booking, String? error) {
    final colors = Theme.of(context).colorScheme;
    final ended = !booking.endsAt.isAfter(booking.observedAt);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.details ? 'Booking details' : 'Confirmation'),
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 20),
          children: [
            Center(
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: .75, end: 1),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 250),
                builder: (_, scale, child) =>
                    Transform.scale(scale: scale, child: child),
                child: const CircleAvatar(
                  radius: 26,
                  backgroundColor: Color(0xffdff3e6),
                  child: Icon(
                    Icons.check_rounded,
                    color: Color(0xff176b4a),
                    size: 28,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 9),
            Text(
              booking.status == 'COMPLETED' || ended
                  ? 'Appointment ended'
                  : 'Booking confirmed',
              textAlign: TextAlign.center,
              style: type(27, weight: 800),
            ),
            const SizedBox(height: 4),
            Text(
              booking.simulation
                  ? 'Simulated payment successful'
                  : 'Payment confirmed',
              textAlign: TextAlign.center,
              style: type(13, color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: 15),
            Card(
              margin: EdgeInsets.zero,
              color: colors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
                side: BorderSide(color: colors.outlineVariant),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CheckoutOrder(booking),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(13, 9, 13, 4),
                    child: _ReceiptFacts(booking),
                  ),
                  const _TicketPerforation(),
                  if (booking.ticket != null) ...[
                    if (_showQr) ...[
                      QrImageView(
                        data: booking.ticket!,
                        size: 176,
                        backgroundColor: Colors.white,
                        semanticsLabel: 'One-time check-in QR ticket',
                      ),
                      const Padding(
                        padding: EdgeInsets.all(8),
                        child: Text(
                          'Show this QR at the branch from 30 minutes before your appointment until it ends.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ] else
                      TextButton.icon(
                        onPressed: error != null
                            ? null
                            : () => setState(() => _showQr = true),
                        icon: const Icon(Icons.qr_code_2_rounded),
                        label: const Text('Show check-in QR'),
                      ),
                  ] else if (booking.redeemedAt != null)
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text('Ticket checked in'),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 9),
            if (error != null) Text(error),
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: () =>
                      openMarketLink(context, ref, booking.directions),
                  icon: const Icon(Icons.near_me_outlined),
                  label: const Text('Directions'),
                ),
                if (booking.venueAvailable)
                  TextButton.icon(
                    onPressed: () => context.push(
                      liveVenueLocation(
                        booking.businessId,
                        branch: booking.branchId,
                      ),
                    ),
                    icon: const Icon(Icons.storefront_outlined),
                    label: Text(
                      ended || booking.status == 'COMPLETED'
                          ? 'Book again'
                          : 'View venue',
                    ),
                  ),
                if (booking.canCancel)
                  TextButton(
                    onPressed: _busy ? null : _askCancel,
                    child: const Text('Cancel booking'),
                  ),
              ],
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 5, 16, 9),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!widget.details)
              SizedBox(
                width: double.infinity,
                child: PrimaryAction(
                  'View booking',
                  onPressed: () => context.pushReplacement(
                    '/reservation/${booking.id}/details',
                  ),
                ),
              ),
            TextButton(
              onPressed: () =>
                  context.go(widget.details ? '/bookings' : '/home'),
              child: Text(widget.details ? 'Back to bookings' : 'Back to home'),
            ),
          ],
        ),
      ),
    );
  }
}

class _TicketPerforation extends StatelessWidget {
  const _TicketPerforation();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        _notch(
          theme.scaffoldBackgroundColor,
          const BorderRadius.horizontal(right: Radius.circular(8)),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (_, constraints) => Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < constraints.maxWidth ~/ 9; i++)
                  SizedBox(
                    width: 4,
                    child: Divider(
                      thickness: 1,
                      color: theme.colorScheme.outlineVariant,
                    ),
                  ),
              ],
            ),
          ),
        ),
        _notch(
          theme.scaffoldBackgroundColor,
          const BorderRadius.horizontal(left: Radius.circular(8)),
        ),
      ],
    );
  }

  Widget _notch(Color color, BorderRadius radius) => SizedBox(
    width: 8,
    height: 16,
    child: DecoratedBox(
      decoration: BoxDecoration(color: color, borderRadius: radius),
    ),
  );
}

class _ReceiptFacts extends StatelessWidget {
  const _ReceiptFacts(this.booking);
  final LiveCheckout booking;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Booking reference', style: type(12, weight: 800)),
      SelectableText(booking.id, style: type(11)),
      const SizedBox(height: 7),
      Text('Customer · ${booking.customerName}', style: type(12)),
      Text(booking.customerEmail, style: type(11)),
      if (booking.status == 'REFUND_PENDING') const Text('Refund pending'),
      if (booking.refunded > 0)
        Text(
          'Refunded ${marketMoney(booking.refunded)}',
          style: type(12, weight: 800),
        ),
      if (booking.payment case final payment?) ...[
        const SizedBox(height: 6),
        Text(
          '${payment.method ?? 'Payment'} · ${payment.status.toLowerCase().replaceAll('_', ' ')}',
          style: type(12),
        ),
      ],
    ],
  );
}
