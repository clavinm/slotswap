import '../customer/booking_review.dart';

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'booking_pass.dart';

import 'package:uuid/uuid.dart';

import '../../core/config/api_config.dart';
import '../../core/networking/api_failure.dart';
import '../../shared/design.dart';
import '../../shared/motion.dart';
import '../auth/auth_session.dart';
import '../discovery/market_widgets.dart';
import '../discovery/marketplace.dart';
import '../customer/customer_data.dart';
import '../venue/live_venue_data.dart';
import '../live/mobile_live.dart';
import 'live_checkout_data.dart';
import 'payment_screen.dart';
import 'payment_result.dart';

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
  final _holdSeconds = ValueNotifier<int>(0);
  final String _cancelKey = const Uuid().v4();
  Timer? _tick;
  CancelToken? _read;
  LiveCheckout? _booking;
  Object? _error;
  bool _busy = false;
  ({String method, int total, Object token})? _processingPayment;
  bool _active = true;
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
          if (!_busy) {
            if (_booking?.usesRazorpay == true &&
                _booking?.status == 'PAYMENT_PENDING') {
              unawaited(_checkRazorpay());
            } else {
              unawaited(_refresh());
            }
          }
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
      if (booking == null) return;
      if (booking.held) _syncHold();
      if (_busy || _read != null) return;
      final due = booking.payment?.dueAt;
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
        unawaited(
          _command(() => ref.read(paymentProvider).reconcile(widget.id)),
        );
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
      if (_booking != null &&
          !_booking!.confirmed &&
          result.confirmed &&
          !widget.details &&
          _processingPayment == null) {
        selectionFeedback(context);
      }
      setState(() {
        _booking = result;
        _error = null;
        _unverified = false;
        _lastPoll = Duration.zero;
        _age
          ..reset()
          ..start();
      });
      _syncHold();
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
        }
      });
    } finally {
      if (_read == cancel) _read = null;
    }
  }

  Future<void> _command(Future<void> Function() run) async {
    if (_busy || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    _read?.cancel();
    final prior = _booking;
    Object? problem;
    try {
      await run();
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
        if (_processingPayment != null &&
            problem is ApiFailure &&
            const {
              ApiFailureKind.offline,
              ApiFailureKind.timeout,
              ApiFailureKind.unavailable,
              ApiFailureKind.invalidResponse,
            }.contains(problem.kind)) {
          _unverified = true;
        }
      }
    });
  }

  Future<void> _submitPayment(
    LiveCheckout booking,
    String method,
    TestOutcome outcome,
  ) async {
    if (_busy ||
        _unverified ||
        _processingPayment != null ||
        _holdSeconds.value <= 0) {
      return;
    }
    final attempt = (method: method, total: booking.total, token: Object());
    setState(() => _processingPayment = attempt);
    if (booking.usesRazorpay) {
      await _openRazorpay();
    } else {
      await Future.wait<void>([
        Future<void>.delayed(testPaymentLoaderDuration),
        _command(
          () => ref.read(paymentProvider).start(widget.id, method, outcome),
        ),
      ]);
    }
    if (!mounted || _processingPayment != attempt) return;
    setState(() => _processingPayment = null);
    if (_booking?.confirmed == true && !widget.details) {
      selectionFeedback(context);
    }
  }

  Future<void> _openRazorpay() async {
    Uri? url;
    await _command(() async {
      url = await ref.read(checkoutRepositoryProvider).startRazorpay(widget.id);
    });
    if (!mounted || url == null) return;
    try {
      if (await ref.read(marketLinkLauncherProvider)(url!)) return;
    } catch (_) {
      // The pending reservation still has a link the customer can reopen.
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open Razorpay. Try again.')),
      );
    }
  }

  Future<void> _checkRazorpay() => _command(
    () => ref.read(checkoutRepositoryProvider).checkRazorpay(widget.id),
  );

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
              : 'The cancellation terms apply to your payment.',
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
      await _command(() async {
        await ref
            .read(checkoutRepositoryProvider)
            .cancel(widget.id, _cancelKey);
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

  void _syncHold() {
    final milliseconds = _remaining.inMilliseconds;
    _holdSeconds.value = milliseconds <= 0 ? 0 : (milliseconds + 999) ~/ 1000;
  }

  @override
  void dispose() {
    _tick?.cancel();
    _read?.cancel();
    _lifecycle.dispose();
    _holdSeconds.dispose();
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
          _processingPayment = null;
          _error = const ApiFailure(ApiFailureKind.signIn);
        });
        if (after.value != null) unawaited(_refresh());
      }
    });
    final booking = _booking;
    final issue = _error;
    final error = issue == null ? null : marketError(issue);
    final processing = _processingPayment;
    final canShowOptions =
        booking != null &&
        booking.status == 'RESERVED' &&
        booking.payment == null &&
        (booking.simulation || booking.usesRazorpay);
    if (canShowOptions || processing != null) {
      return Stack(
        fit: StackFit.expand,
        children: [
          if (canShowOptions)
            Offstage(
              offstage: processing != null,
              child: NativePaymentScreen(
                booking: booking,
                holdSeconds: _holdSeconds,
                busy: _busy || processing != null,
                canPay: !_unverified,
                onCheck: _unverified && !_busy ? _refresh : null,
                error: error,
                onPay: (method, outcome) =>
                    _submitPayment(booking, method, outcome),
                onCancel: booking.canCancel && !_busy ? _askCancel : null,
              ),
            ),
          if (processing != null)
            PaymentProcessingScreen(
              amount: marketMoney(processing.total),
              method: processing.method,
              hosted: booking?.usesRazorpay == true,
            ),
        ],
      );
    }
    if (booking == null) {
      final signIn = issue is ApiFailure && issue.kind == ApiFailureKind.signIn;
      return Scaffold(
        appBar: AppBar(title: const Text('Checkout')),
        body: error == null
            ? const Padding(
                padding: EdgeInsets.all(16),
                child: MarketLoading(label: 'Loading checkout'),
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
          if (pending)
            PaymentPendingScreen(
              detail: !booking.simulation
                  ? 'SlotSwap is waiting for the payment result.'
                  : delayed
                  ? 'The scheduled test confirmation will appear here automatically.'
                  : 'SlotSwap is waiting for the test payment result.',
            )
          else if (booking.status == 'EXPIRED')
            const PaymentFailureScreen(
              icon: Icons.timer_off_outlined,
              title: 'Your hold ended',
              detail: 'Choose a new time to try again.',
            )
          else if (booking.status == 'CANCELLED')
            PaymentFailureScreen(
              icon: booking.failed
                  ? Icons.error_outline
                  : Icons.event_busy_outlined,
              title: booking.failed
                  ? 'Payment declined'
                  : 'Reservation released',
              detail: 'You can choose another appointment time.',
            ),
          const SizedBox(height: 12),
          CheckoutOrder(booking),
          const SizedBox(height: 16),
          if (booking.held)
            CheckoutHoldLabel(_holdSeconds, style: type(16, weight: 800)),
          if (pending) ...[
            if (booking.usesRazorpay) ...[
              OutlinedButton(
                onPressed: _busy ? null : _checkRazorpay,
                child: const Text('Check payment status'),
              ),
              if (booking.held)
                FilledButton(
                  onPressed: _busy ? null : _openRazorpay,
                  child: const Text('Continue to Razorpay'),
                ),
            ],
            if (booking.simulation)
              OutlinedButton(
                onPressed: _busy
                    ? null
                    : () => _command(
                        () => ref.read(paymentProvider).reconcile(widget.id),
                      ),
                child: const Text('Check payment status'),
              ),
            if (booking.simulation && booking.payment?.scenario == 'pending')
              FilledButton(
                onPressed: _busy
                    ? null
                    : () => _command(
                        () => ref
                            .read(paymentProvider)
                            .reconcile(widget.id, complete: true),
                      ),
                child: const Text('Complete simulated payment'),
              ),
          ],
          if (_busy) const MotionProgress('Updating checkout'),
          if (error != null) ...[
            const SizedBox(height: 8),
            PaymentFailureScreen(
              icon: Icons.info_outline_rounded,
              title: 'Couldn’t refresh checkout',
              detail: error,
            ),
            TextButton(
              onPressed: _busy ? null : _refresh,
              child: const Text('Refresh booking status'),
            ),
          ],
          if (booking.held &&
              !booking.simulation &&
              !booking.usesRazorpay &&
              origin != null)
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
    final ended = !booking.endsAt.isAfter(booking.observedAt);
    final title = booking.status == 'COMPLETED' || ended
        ? 'Appointment ended'
        : 'Booking confirmed';
    void close() {
      if (widget.details && context.canPop()) {
        context.pop();
      } else {
        context.go(widget.details ? '/bookings' : '/home');
      }
    }

    return BookingPass(
      onHelp: () => context.push('/account/help'),
      key: ValueKey(booking.id),
      onRefresh: _refresh,
      onClose: close,
      venue: booking.business,
      service: booking.service,
      locality: '${booking.branch} · ${booking.locality}',
      appointment: marketAppointment(booking.startsAt, booking.timezone),
      resource: booking.resource,
      photo: MarketImage(
        booking.category,
        uri: booking.image,
        identity: booking.businessId,
      ),
      status: title,
      reference: booking.id,
      total: marketMoney(booking.total),
      qr: !ended && booking.redeemedAt == null ? booking.ticket : null,
      coupons: booking.coupons,
      note: booking.redeemedAt != null
          ? 'Ticket checked in'
          : ended
          ? 'This appointment has ended.'
          : booking.canCancel
          ? booking.refundBps == 0
                ? 'This booking has no refundable amount after payment.'
                : 'Refund cutoff · ${marketAppointment(booking.startsAt.subtract(Duration(minutes: booking.leadMinutes)), booking.timezone)}'
          : 'Cancellation is unavailable for this booking.',
      actions: Wrap(
        alignment: WrapAlignment.center,
        children: [
          TextButton.icon(
            onPressed: () => openMarketLink(context, ref, booking.directions),
            icon: const Icon(Icons.near_me_outlined),
            label: const Text('Directions'),
          ),
          if (booking.venueAvailable)
            TextButton.icon(
              onPressed: () => context.push(
                liveVenueLocation(booking.businessId, branch: booking.branchId),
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
      bill: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TicketBillRow('Slot price', marketMoney(booking.original)),
          if (booking.slotSaving > 0)
            TicketBillRow(
              'Slot discount',
              '−${marketMoney(booking.slotSaving)}',
            ),
          for (final a in booking.adjustments)
            TicketBillRow(a.label, '−${marketMoney(a.amount)}'),
          if (booking.tax > 0) TicketBillRow('Taxes', marketMoney(booking.tax)),
          TicketBillRow('Fees', marketMoney(booking.fees)),
          Text(
            booking.simulation
                ? 'Simulated payment successful'
                : 'Payment confirmed',
            style: type(12, weight: 750),
          ),
          if (booking.ticket != null)
            const Text(
              'Show this QR at the branch from 30 minutes before your appointment until it ends.',
            ),
          _ReceiptFacts(booking),
        ],
      ),
      footer: Column(
        children: [
          BookingReviewAction(
            id: booking.id,
            venue: booking.business,
            service: booking.service,
            appointment: marketAppointment(booking.startsAt, booking.timezone),
            review: booking.review,
            onSaved: _refresh,
          ),
          if (error != null) Text(error),
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              if (!widget.details)
                TextButton(
                  onPressed: () => context.pushReplacement(
                    '/reservation/${booking.id}/details',
                  ),
                  child: const Text('View booking'),
                ),
              TextButton(
                onPressed: () =>
                    context.go(widget.details ? '/bookings' : '/home'),
                child: Text(
                  widget.details ? 'Back to bookings' : 'Back to home',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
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
      Text(booking.customerContact, style: type(11)),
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
