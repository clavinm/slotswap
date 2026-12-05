import 'package:material_ui/material_ui.dart';

import '../../shared/design.dart';
import '../../shared/motion.dart';
import '../discovery/marketplace.dart';

class CheckoutSurface extends StatelessWidget {
  const CheckoutSurface({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
    ),
    clipBehavior: Clip.antiAlias,
    child: child,
  );
}

class CheckoutBill extends StatelessWidget {
  const CheckoutBill({
    super.key,
    required this.original,
    required this.savings,
    required this.fees,
    required this.total,
  });
  final int original, savings, fees, total;

  @override
  Widget build(BuildContext context) => CheckoutSurface(
    child: ExpansionTile(
      initiallyExpanded: true,
      expansionAnimationStyle: sheetMotion(context),
      shape: const Border(),
      collapsedShape: const Border(),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      title: Text('Bill details', style: type(17, weight: 800)),
      children: [
        BillAmount('Slot price', marketMoney(original)),
        if (savings > 0)
          BillAmount(
            'Booking discount',
            '−${marketMoney(savings)}',
            color: SlotColors.success(context),
          ),
        BillAmount('Additional fees', marketMoney(fees)),
        const Divider(height: 20),
        BillAmount('Amount payable', marketMoney(total), strong: true),
      ],
    ),
  );
}

class BillAmount extends StatelessWidget {
  const BillAmount(
    this.label,
    this.amount, {
    super.key,
    this.strong = false,
    this.color,
  });
  final String label, amount;
  final bool strong;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(label, style: type(14, weight: strong ? 800 : 550)),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            amount,
            style: type(
              strong ? 20 : 14,
              weight: 800,
              color: color,
            ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
            textAlign: TextAlign.end,
          ),
        ),
      ],
    ),
  );
}

class CheckoutSavings extends StatelessWidget {
  const CheckoutSavings(this.amount, {super.key});
  final int amount;
  @override
  Widget build(BuildContext context) {
    final tint = SlotColors.success(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: SlotColors.successSurface(context),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        child: Row(
          children: [
            Icon(Icons.sell_outlined, size: 19, color: tint),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Saving ${marketMoney(amount)} on this booking',
                style: type(13, color: tint, weight: 800),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ReviewDock extends StatelessWidget {
  const ReviewDock({super.key, required this.total, required this.onProceed});
  final int total;
  final VoidCallback? onProceed;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 9, 16, 9),
        child: LayoutBuilder(
          builder: (context, size) {
            final price = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Amount payable',
                  style: type(12, color: colors.onSurfaceVariant),
                ),
                Text(
                  marketMoney(total),
                  style: type(22, weight: 850).copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            );
            final action = PrimaryAction(
              'Proceed to payment',
              onPressed: onProceed,
            );
            if (size.maxWidth < 332 ||
                MediaQuery.textScalerOf(context).scale(14) > 19) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [price, const SizedBox(height: 8), action],
              );
            }
            return Row(
              children: [
                Expanded(child: price),
                const SizedBox(width: 10),
                Flexible(flex: 2, child: action),
              ],
            );
          },
        ),
      ),
    );
  }
}

class PaymentChoice extends StatelessWidget {
  const PaymentChoice({super.key, required this.selected});
  final bool selected;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: motionDuration(context, responseMotion),
      width: 25,
      height: 25,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? colors.primary : Colors.transparent,
        border: Border.all(
          color: selected ? colors.primary : colors.outline,
          width: 1.4,
        ),
      ),
      child: selected
          ? Icon(Icons.check_rounded, size: 16, color: colors.onPrimary)
          : null,
    );
  }
}
