import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../preview/fixtures.dart';
import '../../shared/design.dart';

class VenueScreen extends StatefulWidget {
  const VenueScreen(
    this.venue, {
    super.key,
    required this.saved,
    required this.onSave,
    required this.onChooseTime,
    this.day = 0,
  });
  final Venue venue;
  final bool saved;
  final int day;
  final VoidCallback onSave, onChooseTime;

  @override
  State<VenueScreen> createState() => _VenueState();
}

class _VenueState extends State<VenueScreen> {
  int image = 0;
  late bool saved = widget.saved;

  @override
  Widget build(BuildContext context) {
    final venue = widget.venue;
    final c = Theme.of(context).colorScheme;
    return Scaffold(
      bottomNavigationBar: BookingDock(
        caption: 'Openings from',
        amount: money(venue.price),
        action: PrimaryAction('Choose a time', onPressed: widget.onChooseTime),
      ),
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 274,
            backgroundColor: court,
            foregroundColor: cream,
            leading: const BackButton(color: cream),
            actions: [
              IconButton(
                tooltip: saved ? 'Remove from saved' : 'Save venue',
                onPressed: () {
                  widget.onSave();
                  setState(() => saved = !saved);
                },
                icon: Icon(
                  saved
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: cream,
                ),
              ),
              const SizedBox(width: 8),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                children: [
                  PageView.builder(
                    onPageChanged: (index) => setState(() => image = index),
                    itemCount: venue.photos.length,
                    itemBuilder: (context, index) => Photo(venue.photos[index]),
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: const [0, .38, .7, 1],
                            colors: [
                              court.withValues(alpha: .88),
                              court.withValues(alpha: .05),
                              Colors.transparent,
                              court.withValues(alpha: .75),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 15,
                    left: 18,
                    child: const PreviewTag(light: true),
                  ),
                  if (venue.photos.length > 1)
                    Positioned(
                      bottom: 15,
                      right: 18,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: court,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${image + 1} / ${venue.photos.length}',
                          style: type(11, color: cream),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 17, 20, 24),
            sliver: SliverList.list(
              children: [
                Text(
                  venue.category.label,
                  style: type(12, color: c.primary, weight: 800),
                ),
                const SizedBox(height: 5),
                Text(venue.name, style: type(34, weight: 800, height: 1.06)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Icon(Icons.place_outlined, size: 16, color: c.primary),
                    Text(
                      '${venue.area}, Mangaluru · ${venue.distance} km',
                      style: type(13, color: c.onSurfaceVariant),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(13),
                    color: c.surface,
                    border: Border.all(color: c.outlineVariant),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: court,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.event_available_outlined,
                            color: cream,
                            size: 23,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(venue.service, style: type(14, weight: 800)),
                              const SizedBox(height: 4),
                              Text(
                                'Featured opening · ${dateLabel(widget.day)}, 6:00 PM',
                                style: type(12, color: c.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text('About the venue', style: type(22, weight: 800)),
                const SizedBox(height: 6),
                Text(
                  venue.description,
                  style: type(
                    14,
                    weight: 600,
                    height: 1.45,
                    color: c.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    for (final facility in venue.facilities)
                      Chip(
                        label: Text(facility),
                        labelStyle: type(11),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Text('Hours', style: type(18, weight: 800)),
                const SizedBox(height: 4),
                Text(
                  'Daily · 9:00 AM to 9:00 PM',
                  style: type(13, color: c.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                Text('Cancellation', style: type(18, weight: 800)),
                const SizedBox(height: 4),
                Text(
                  'Cancel before your appointment starts. The final policy appears at checkout.',
                  style: type(13, color: c.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class SlotScreen extends StatefulWidget {
  const SlotScreen(
    this.venue, {
    super.key,
    this.day = 0,
    required this.onContinue,
  });
  final Venue venue;
  final int day;
  final ValueChanged<PreviewBooking> onContinue;

  @override
  State<SlotScreen> createState() => _SlotState();
}

class _SlotState extends State<SlotScreen> {
  late int day = widget.day;
  int resource = 0;
  int? selected;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final venue = widget.venue;
    final slots = openings(venue, day, resource);
    final selection = selected == null ? null : slots[selected!];
    return Scaffold(
      appBar: AppBar(
        title: Text('Choose a time', style: type(19, weight: 800)),
        actions: const [
          Padding(padding: EdgeInsets.only(right: 16), child: PreviewTag()),
        ],
      ),
      bottomNavigationBar: BookingDock(
        caption: selection?.label ?? 'Select an opening',
        amount: selection == null ? '—' : money(selection.price),
        action: PrimaryAction(
          'Continue',
          onPressed: selection == null
              ? null
              : () {
                  final result = PreviewBooking(
                    venue,
                    previewStart.add(Duration(days: day)),
                    venue.resources[resource],
                    selection,
                  );
                  widget.onContinue(result);
                },
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 5, 20, 18),
        children: [
          Text(venue.name, style: type(28, weight: 800)),
          const SizedBox(height: 4),
          Text(venue.service, style: type(13, color: c.onSurfaceVariant)),
          const SizedBox(height: 15),
          SizedBox(
            height: MediaQuery.textScalerOf(context)
                .scale(65)
                .clamp(65.0, 125.0)
                .toDouble(),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: 7,
              separatorBuilder: (context, index) => const SizedBox(width: 7),
              itemBuilder: (context, index) {
                final date = previewStart.add(Duration(days: index));
                final active = index == day;
                return Semantics(
                  selected: active,
                  button: true,
                  label: DateFormat('EEEE, d MMMM').format(date),
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(53, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 9),
                      backgroundColor: active ? c.primaryContainer : c.surface,
                      foregroundColor: active
                          ? c.onPrimaryContainer
                          : c.onSurface,
                      side: BorderSide(
                        color: active ? c.primary : c.outlineVariant,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11),
                      ),
                    ),
                    onPressed: () => setState(() {
                      day = index;
                      selected = null;
                    }),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(DateFormat('EEE').format(date), style: type(11)),
                        Text(
                          DateFormat('d').format(date),
                          style: type(19, weight: 800),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 7,
            children: [
              for (final (index, name) in venue.resources.indexed)
                ChoiceChip(
                  label: Text(name),
                  selected: index == resource,
                  onSelected: (_) => setState(() {
                    resource = index;
                    selected = null;
                  }),
                ),
            ],
          ),
          const SizedBox(height: 8),
          _Availability(slots),
          const SizedBox(height: 14),
          for (final (index, label) in [
            'Morning',
            'Afternoon',
            'Evening',
          ].indexed) ...[
            Text(label, style: type(17, weight: 800)),
            const SizedBox(height: 6),
            Row(
              children: [
                for (int i = index * 2; i < index * 2 + 2; i++)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: i.isEven ? 8 : 0),
                      child: _SlotTile(
                        slots[i],
                        active: selected == i,
                        original: venue.original,
                        onTap: () => setState(() => selected = i),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class _Availability extends StatelessWidget {
  const _Availability(this.slots);
  final List<Opening> slots;
  static const available = Color(0xff9ed5b7);
  static const held = Color(0xfff4be81);
  static const booked = Color(0xff70847a);
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: court,
      borderRadius: BorderRadius.circular(13),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Day at a glance', style: type(13, color: cream, weight: 800)),
        const SizedBox(height: 8),
        ExcludeSemantics(
          child: Row(
            children: [
              for (final (index, slot) in slots.indexed)
                Expanded(
                  child: Container(
                    margin: EdgeInsets.only(
                      right: index == slots.length - 1 ? 0 : 4,
                    ),
                    height: 7,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(3),
                      color: switch (slot.state) {
                        SlotState.available => available,
                        SlotState.held => held,
                        SlotState.booked => booked,
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 7),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            for (final (name, color) in [
              ('Available', available),
              ('Held', held),
              ('Booked', booked),
            ])
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.circle, color: color, size: 6),
                  const SizedBox(width: 5),
                  Text(name, style: type(11, color: cream)),
                ],
              ),
          ],
        ),
      ],
    ),
  );
}

class _SlotTile extends StatelessWidget {
  const _SlotTile(
    this.slot, {
    required this.active,
    required this.original,
    required this.onTap,
  });
  final Opening slot;
  final bool active;
  final int original;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final available = slot.state == SlotState.available;
    return Semantics(
      selected: active,
      child: OutlinedButton(
        onPressed: available ? onTap : null,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 49),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          backgroundColor: active ? c.primaryContainer : c.surface,
          foregroundColor: active ? c.onPrimaryContainer : c.onSurface,
          side: BorderSide(color: active ? c.primary : c.outlineVariant),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              spacing: 5,
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (active)
                  Icon(Icons.check_circle_rounded, size: 13, color: c.primary),
                Text(slot.label, style: type(13, weight: 800)),
              ],
            ),
            Wrap(
              spacing: 4,
              alignment: WrapAlignment.center,
              children: [
                Text(
                  available
                      ? money(slot.price)
                      : slot.state == SlotState.held
                      ? 'Held'
                      : 'Booked',
                  style: type(
                    11,
                    color: active ? c.onPrimaryContainer : c.onSurfaceVariant,
                  ),
                ),
                if (available && slot.price < original)
                  Text(
                    money(original),
                    style: type(
                      10,
                      color: active ? c.onPrimaryContainer : c.onSurfaceVariant,
                    ).copyWith(decoration: TextDecoration.lineThrough),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
