import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/networking/api_failure.dart';
import '../../shared/design.dart';
import '../../shared/motion.dart';
import '../discovery/marketplace.dart';
import '../venue/live_venue_data.dart';
import 'customer_data.dart';

const _labels = ['Terrible', 'Bad', 'Okay', 'Good', 'Great'];
const _gold = Color(0xffffbc24);

class BookingReviewAction extends ConsumerWidget {
  const BookingReviewAction({
    super.key,
    required this.id,
    required this.venue,
    required this.service,
    required this.appointment,
    required this.review,
    this.onSaved,
  });
  final String id, venue, service, appointment;
  final BookingReview? review;
  final Future<void> Function()? onSaved;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> open(int rating) async {
      final repository = ref.read(customerRepositoryProvider);
      final saved = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => BookingReviewEditor(
            venue: venue,
            service: service,
            appointment: appointment,
            initial: rating,
            review: review,
            save: (value) => repository.saveReview(id, value),
          ),
        ),
      );
      if (!context.mounted || saved != true) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Thanks for reviewing your booking.')),
      );
      ref.invalidate(venueDetailsProvider);
      ref.invalidate(marketFirstPageProvider);
      ref.read(inventoryRefreshProvider.notifier).changed();
      ref.invalidate(bookingHistoryProvider);
      await onSaved?.call();
    }

    final rated = review?.rating ?? 0;
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 5 * 48),
          child: Row(
            children: [
              for (var i = 1; i <= 5; i++)
                Expanded(
                  child: IconButton(
                    tooltip: 'Rate $i out of 5',
                    onPressed: () => open(i),
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: EdgeInsets.zero,
                    icon: Icon(
                      i <= rated
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      size: 24,
                      color: i <= rated ? _gold : colors.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class BookingReviewEditor extends StatefulWidget {
  const BookingReviewEditor({
    super.key,
    required this.venue,
    required this.service,
    required this.appointment,
    required this.initial,
    required this.review,
    required this.save,
  });
  final String venue, service, appointment;
  final int initial;
  final BookingReview? review;
  final Future<void> Function(BookingReview value) save;

  @override
  State<BookingReviewEditor> createState() => _BookingReviewEditorState();
}

class _BookingReviewEditorState extends State<BookingReviewEditor> {
  late int _rating = widget.initial;
  late final _body = TextEditingController(text: widget.review?.body ?? '');
  late final _aspects = {...?widget.review?.aspects};
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving || _rating == 0) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.save((
        rating: _rating,
        body: _body.text.trim(),
        aspects: Map.of(_aspects),
      ));
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e is ApiFailure
              ? e.message
              : 'Couldn’t save your review. Try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final prompt = switch (_rating) {
      1 || 2 => 'What could have been better?',
      4 || 5 => 'What did you love?',
      _ => 'How was your experience?',
    };
    return Scaffold(
      appBar: AppBar(
        title: Text('Share your experience', style: type(19, weight: 800)),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: c.primaryContainer,
                      child: Icon(
                        Icons.confirmation_number_outlined,
                        color: c.onPrimaryContainer,
                      ),
                    ),
                    title: Text(widget.venue, style: type(16, weight: 800)),
                    subtitle: Text(
                      '${widget.service}\n${widget.appointment}',
                      style: type(12, color: c.onSurfaceVariant),
                    ),
                  ),
                  const Divider(),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (int i = 1; i <= 5; i++)
                        Expanded(
                          child: Semantics(
                            button: true,
                            selected: _rating == i,
                            label: '$i out of 5, ${_labels[i - 1]}',
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: _saving
                                  ? null
                                  : () {
                                      selectionFeedback(context);
                                      setState(() => _rating = i);
                                    },
                              child: ExcludeSemantics(
                                child: Column(
                                  children: [
                                    SizedBox(
                                      height: 60,
                                      child: Center(
                                        child: _ReactionStar(
                                          index: i,
                                          rating: _rating,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      _labels[i - 1],
                                      textAlign: TextAlign.center,
                                      style: type(
                                        11,
                                        weight: _rating == i ? 800 : 500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  AnimatedSwitcher(
                    duration: motionDuration(context, responseMotion),
                    child: Align(
                      key: ValueKey(prompt),
                      alignment: Alignment.centerLeft,
                      child: Text(prompt, style: type(20, weight: 800)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final entry in const {
                    'service': 'Service',
                    'facilities': 'Facilities',
                    'value': 'Value for money',
                  }.entries)
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(entry.value, style: type(14)),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var i = 1; i <= 5; i++)
                              IconButton(
                                tooltip: '${entry.value}, $i out of 5',
                                constraints: const BoxConstraints(
                                  minWidth: 32,
                                  minHeight: 48,
                                ),
                                padding: EdgeInsets.zero,
                                onPressed: _saving
                                    ? null
                                    : () => setState(
                                        () => _aspects[entry.key] = i,
                                      ),
                                icon: Icon(
                                  i <= (_aspects[entry.key] ?? 0)
                                      ? Icons.star_rounded
                                      : Icons.star_border_rounded,
                                  color: i <= (_aspects[entry.key] ?? 0)
                                      ? _gold
                                      : c.outline,
                                  size: 23,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _body,
                    enabled: !_saving,
                    minLines: 3,
                    maxLines: 6,
                    maxLength: 1200,
                    decoration: const InputDecoration(
                      labelText: 'Written review (optional)',
                      alignLabelWithHint: true,
                      hintText: 'Share something another customer would find helpful.',
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_error != null)
                    Semantics(
                      liveRegion: true,
                      child: Text(_error!, style: type(13, color: c.error)),
                    ),
                  FilledButton(
                    onPressed: _saving || _rating == 0 ? null : _submit,
                    child: Text(
                      _saving
                          ? 'Saving…'
                          : widget.review == null
                          ? 'Submit review'
                          : 'Update review',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// The last filled star reacts to the rating; the preceding stars stay still.
class _ReactionStar extends StatelessWidget {
  const _ReactionStar({required this.index, required this.rating});
  final int index, rating;
  @override
  Widget build(BuildContext context) {
    final selected = index == rating;
    final duration = motionDuration(context, const Duration(milliseconds: 360));
    return TweenAnimationBuilder<double>(
      key: ValueKey(selected),
      tween: Tween(
        begin: selected && duration != Duration.zero ? .72 : 1.0,
        end: 1.0,
      ),
      duration: duration,
      curve: Curves.easeOutBack,
      builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(
            index <= rating ? Icons.star_rounded : Icons.star_border_rounded,
            size: selected ? 52 : 40,
            color: index <= rating
                ? _gold
                : Theme.of(context).colorScheme.outline,
          ),
          if (selected)
            Positioned(
              top: 23,
              child: CustomPaint(
                size: const Size(18, 13),
                painter: _Face(index),
              ),
            ),
          if (selected && index == 5)
            const Positioned(
              right: 2,
              top: 3,
              child: Icon(Icons.favorite, size: 11, color: Color(0xffd73a69)),
            ),
        ],
      ),
    );
  }
}

class _Face extends CustomPainter {
  const _Face(this.score);
  final int score;
  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()
      ..color = const Color(0xff4a301c)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.6;
    canvas.drawCircle(const Offset(4, 3), 1.25, ink);
    canvas.drawCircle(const Offset(14, 3), 1.25, ink);
    final mouth = Path()
      ..moveTo(5, 9)
      ..quadraticBezierTo(
        9,
        score < 3
            ? 4
            : score == 3
            ? 9
            : 15,
        13,
        9,
      );
    canvas.drawPath(mouth, ink..style = PaintingStyle.stroke);
  }

  @override
  bool shouldRepaint(_Face old) => old.score != score;
}
