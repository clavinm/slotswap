import 'package:material_ui/material_ui.dart';

import '../../shared/bolt_mark.dart';
import '../../shared/design.dart';
import '../../shared/motion.dart';

// Presentation minimum for test checkout. The booking API runs immediately.
const testPaymentLoaderDuration = Duration(seconds: 3);

class PaymentProcessingScreen extends StatelessWidget {
  const PaymentProcessingScreen({
    super.key,
    required this.amount,
    required this.method,
    this.hosted = false,
  });

  final String amount, method;
  final bool hosted;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    child: Scaffold(
      appBar: AppBar(
        title: Text(hosted ? 'Payment' : 'Test payment'),
        automaticallyImplyLeading: false,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: MotionEntrance(
            duration: const Duration(milliseconds: 300),
            travel: 12,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SlotSwapPaymentLoader(),
                const SizedBox(height: 20),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    hosted ? 'Opening checkout' : 'Processing test payment',
                    textAlign: TextAlign.center,
                    style: type(22, weight: 850),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$amount · $method',
                  textAlign: TextAlign.center,
                  style: type(14, weight: 750),
                ),
                const SizedBox(height: 8),
                Text(
                  hosted
                      ? 'Connecting to Razorpay.'
                      : 'Waiting for your test payment result.',
                  textAlign: TextAlign.center,
                  style: type(
                    13,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class SlotSwapPaymentLoader extends StatefulWidget {
  const SlotSwapPaymentLoader({super.key});

  @override
  State<SlotSwapPaymentLoader> createState() => _SlotSwapPaymentLoaderState();
}

class _SlotSwapPaymentLoaderState extends State<SlotSwapPaymentLoader>
    with SingleTickerProviderStateMixin {
  late final _rotation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _rotation.stop();
      _rotation.value = 0;
    } else if (!_rotation.isAnimating) {
      _rotation.repeat();
    }
  }

  @override
  void dispose() {
    _rotation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: Column(
        children: [
          SizedBox.square(
            dimension: 104,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: colors.outlineVariant,
                        width: 3,
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: RotationTransition(
                    turns: _rotation,
                    child: CustomPaint(painter: _ProgressArc(colors.primary)),
                  ),
                ),
                AnimatedBuilder(
                  animation: _rotation,
                  builder: (_, _) =>
                      BoltPulse(size: 67, phase: _rotation.value),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AnimatedBuilder(
            animation: _rotation,
            builder: (_, _) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var index = 0; index < 3; index++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: SizedBox.square(
                      dimension: 5,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colors.primary.withValues(
                            alpha: (_rotation.value * 3).floor() == index
                                ? 1
                                : .34,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressArc extends CustomPainter {
  const _ProgressArc(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawArc(
    (Offset.zero & size).deflate(1.5),
    -1.57,
    2.3,
    false,
    Paint()
      ..color = color
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke,
  );

  @override
  bool shouldRepaint(_ProgressArc old) => old.color != color;
}

class PaymentPendingScreen extends StatelessWidget {
  const PaymentPendingScreen({super.key, required this.detail});
  final String detail;

  @override
  Widget build(BuildContext context) => _PaymentNotice(
    icon: Icons.schedule_rounded,
    title: 'Awaiting confirmation',
    detail: detail,
    color: SlotColors.warning(context),
  );
}

class PaymentFailureScreen extends StatelessWidget {
  const PaymentFailureScreen({
    super.key,
    required this.icon,
    required this.title,
    required this.detail,
  });

  final IconData icon;
  final String title, detail;

  @override
  Widget build(BuildContext context) => _PaymentNotice(
    icon: icon,
    title: title,
    detail: detail,
    color: Theme.of(context).colorScheme.error,
  );
}

class _PaymentNotice extends StatelessWidget {
  const _PaymentNotice({
    required this.icon,
    required this.title,
    required this.detail,
    required this.color,
  });

  final IconData icon;
  final String title, detail;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: MotionEntrance(
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .09),
          border: Border.all(color: color.withValues(alpha: .25)),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Row(
          children: [
            Icon(icon, size: 26, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: type(16, weight: 850)),
                  const SizedBox(height: 3),
                  Text(detail, style: type(13)),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
