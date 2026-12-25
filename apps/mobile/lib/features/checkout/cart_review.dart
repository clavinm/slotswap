import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/networking/api_client.dart';
import '../../shared/motion.dart';
import '../../core/networking/api_failure.dart';
import '../../shared/palette.dart';
import '../discovery/marketplace.dart';
import 'checkout_components.dart';
import 'coupon_picker.dart';
import 'discount_celebration.dart';

typedef CartJson = Map<String, dynamic>;

class CartReview extends ConsumerStatefulWidget {
  const CartReview({
    super.key,
    required this.initial,
    required this.expectedPrice,
  });
  final CartJson initial;
  final int expectedPrice;
  @override
  ConsumerState<CartReview> createState() => _CartReviewState();
}

class _CartReviewState extends ConsumerState<CartReview> {
  late CartJson cart;
  bool picking = false;
  int celebration = 0;
  String? pendingAction;
  String? error;
  late bool changed;

  bool get busy => pendingAction != null;
  bool get applying => pendingAction == 'apply';

  @override
  void initState() {
    super.initState();
    cart = widget.initial;
    changed = cart['bill']['sale'] != widget.expectedPrice;
  }

  void setPicker(bool open) {
    if (busy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      picking = open;
      error = null;
    });
  }

  Future<void> update(String action, {String? code}) async {
    if (busy || (action == 'apply' && (code == null || code.trim().isEmpty))) {
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    final motion = !MediaQuery.disableAnimationsOf(context);
    final beat = action == 'apply' && motion
        ? Future<void>.delayed(const Duration(milliseconds: 360))
        : Future<void>.value();
    setState(() {
      pendingAction = action;
      error = null;
    });
    final api = ref.read(apiClientProvider);
    try {
      if (action == 'reserve') {
        final quote = cart['quoteId'] as String;
        final id = await api.post(
          '/api/cart',
          {'action': action, 'quoteId': quote},
          (j) => (j as CartJson)['id'] as String,
          authenticated: true,
          idempotencyKey: quote,
        );
        if (mounted) Navigator.pop(context, id);
        return;
      }
      final result = await api.post(
        '/api/cart',
        {
          'action': action,
          if (action != 'quote') ...{
            'version': cart['version'],
            'cartId': cart['id'],
          },
          if (code != null) 'code': code,
        },
        (j) => j as CartJson,
        authenticated: true,
      );
      await beat;
      if (!mounted) return;
      if (result['slotId'] != widget.initial['slotId']) {
        Navigator.pop(context);
        return;
      }
      setState(() {
        cart = result;
        changed = action == 'quote';
      });
      if (action == 'apply') {
        final line = (result['bill']['adjustments'] as List)
            .cast<CartJson>()
            .where((a) => a['code'] != null)
            .firstOrNull;
        if (line != null) {
          setState(() {
            picking = false;
            pendingAction = null;
            celebration++;
          });
          await showCouponConfirmation(
            context,
            line['code'] as String,
            line['amount'] as int,
          );
        }
      }
    } on ApiFailure catch (e) {
      await beat;
      if (!mounted) return;
      setState(() => error = couponMessage(e));
      if (action == 'reserve' && e.kind == ApiFailureKind.conflict ||
          e.code == 'CART_CHANGED') {
        try {
          final fresh = await api.post(
            '/api/cart',
            {'action': 'quote'},
            (j) => j as CartJson,
            authenticated: true,
          );
          if (!mounted) return;
          if (fresh['slotId'] != widget.initial['slotId']) {
            Navigator.pop(context);
            return;
          }
          setState(() {
            cart = fresh;
            changed = true;
          });
        } on ApiFailure catch (issue) {
          if (mounted) setState(() => error = couponMessage(issue));
        }
      }
    } finally {
      if (mounted) setState(() => pendingAction = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    final bill = cart['bill'] as CartJson;
    final adjustments = (bill['adjustments'] as List).cast<CartJson>();
    final manual = adjustments.where((a) => a['code'] != null).firstOrNull;
    final saved = adjustments.fold<int>(
      bill['dealSaving'] as int,
      (sum, line) => sum + (line['amount'] as int),
    );
    final offers = (cart['offers'] as List).cast<CartJson>();
    final best = offers
        .where((o) => o['code'] == cart['best'] && o['reason'] == null)
        .firstOrNull;
    final motion = !MediaQuery.disableAnimationsOf(context);
    final reserving = pendingAction == 'reserve';
    final review = Scaffold(
      appBar: AppBar(title: const Text('Booking offers')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            if (saved > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: CheckoutSavings(saved),
              ),
            Text(
              cart['venue'] as String,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(cart['resource'] as String),
            if (cart['startsAt'] is String)
              Text(
                marketAppointment(
                  DateTime.parse(cart['startsAt'] as String),
                  cart['timezone'] as String? ?? 'Asia/Kolkata',
                ),
              ),
            Text(
              'Quote until ${DateFormat.jm().format(marketLocalTime(DateTime.parse(cart['expiresAt'] as String), cart['timezone'] as String? ?? 'Asia/Kolkata'))}',
            ),
            const SizedBox(height: 20),
            Material(
              color: colors.surface,
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: Text(
                      'Savings corner',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                  ListTile(
                    onTap: busy ? null : () => setPicker(true),
                    leading: Icon(
                      Icons.discount_rounded,
                      color: couponAccent(context),
                    ),
                    title: Text(
                      manual != null
                          ? "${manual['code']} applied"
                          : best != null
                          ? "Save ${marketMoney(best['saving'] as int)} on this booking"
                          : 'Apply a coupon',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: const Text('View all coupons ›'),
                    trailing: manual != null
                        ? TextButton(
                            onPressed: busy ? null : () => update('remove'),
                            child: const Text('Remove'),
                          )
                        : best == null
                        ? const Icon(Icons.chevron_right)
                        : OutlinedButton(
                            onPressed: busy
                                ? null
                                : () => update(
                                    'apply',
                                    code: best['code'] as String,
                                  ),
                            child: const Text('Apply'),
                          ),
                  ),
                  for (final line in adjustments)
                    if (line['code'] == null || line == manual)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: Text(
                          "✓  ${marketMoney(line['amount'] as int)} saved with ${line['code'] ?? line['title']}",
                          style: TextStyle(color: SlotColors.success(context)),
                        ),
                      ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            ExpandableBillDetails(
              initiallyExpanded: false,
              original: bill['original'] as int,
              savings: bill['dealSaving'] as int,
              fees: bill['fee'] as int,
              tax: bill['tax'] as int,
              adjustments: [
                for (final a in adjustments)
                  (
                    label: (a['code'] ?? a['title']) as String,
                    amount: a['amount'] as int,
                  ),
              ],
              total: bill['total'] as int,
            ),
            const SizedBox(height: 16),
            if (!picking &&
                (error != null || cart['notice'] != null || changed))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  error ??
                      cart['notice'] as String? ??
                      'Review the updated price before reserving.',
                  style: TextStyle(color: colors.error),
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: FilledButton(
          onPressed: busy ? null : () => update('reserve'),
          style: reserving
              ? FilledButton.styleFrom(
                  disabledBackgroundColor: colors.primaryContainer,
                  disabledForegroundColor: colors.onPrimaryContainer,
                )
              : null,
          child: reserving
              ? const MotionProgress('Reserving…', compact: true)
              : Text('Reserve for ${marketMoney(bill['total'] as int)}'),
        ),
      ),
    );
    return PopScope(
      canPop: !picking && !applying,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && picking && !busy) setPicker(false);
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          ExcludeFocus(
            excluding: picking || applying,
            child: ExcludeSemantics(
              excluding: picking || applying,
              child: IgnorePointer(
                ignoring: picking || applying,
                child: DiscountCelebration(
                  amount: saved,
                  reviewing:
                      manual == null && celebration == 0 && !picking && !busy,
                  child: review,
                ),
              ),
            ),
          ),
          AnimatedSwitcher(
            duration: motion
                ? const Duration(milliseconds: 280)
                : Duration.zero,
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) => SlideTransition(
              position: Tween(
                begin: const Offset(1, 0),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
            child: picking
                ? CouponPicker(
                    total: bill['total'] as int,
                    offers: offers,
                    best: cart['best'] as String?,
                    selected: manual?['code'] as String?,
                    timezone: cart['timezone'] as String? ?? 'Asia/Kolkata',
                    error: error,
                    busy: busy,
                    onBack: () => setPicker(false),
                    onApply: (code) => update('apply', code: code),
                  )
                : const SizedBox.shrink(),
          ),
          if (applying) const CouponApplying(),
          if (celebration > 0 && motion)
            CouponConfetti(key: ValueKey(celebration)),
        ],
      ),
    );
  }
}

String couponMessage(ApiFailure e) => switch (e.code) {
  'COUPON_NOT_FOUND' ||
  'CUSTOMER_NOT_ELIGIBLE' => 'This coupon is not available for your account.',
  'USER_LIMIT_REACHED' => 'You have already used this coupon.',
  'COUPON_EXPIRED' => 'This coupon has expired.',
  'COUPON_NOT_STARTED' => 'This offer has not started.',
  'FIRST_BOOKING_REQUIRED' =>
    'This offer is available only for your first booking.',
  'MINIMUM_VALUE_NOT_MET' => 'Minimum booking value has not been reached.',
  'STACKING_NOT_ALLOWED' =>
    'This coupon cannot be combined with your existing offer.',
  'QUOTE_EXPIRED' ||
  'PRICE_CHANGED' => 'Review your updated quote before reserving.',
  'APPOINTMENT_NOT_ELIGIBLE' => 'Choose an eligible date and time.',
  'BUSINESS_NOT_ELIGIBLE' ||
  'CATEGORY_NOT_ELIGIBLE' => 'This offer is unavailable for this appointment.',
  'BUDGET_EXHAUSTED' ||
  'CAMPAIGN_LIMIT_REACHED' ||
  'CAMPAIGN_UNAVAILABLE' => 'This offer is no longer available.',
  _ => e.message,
};
