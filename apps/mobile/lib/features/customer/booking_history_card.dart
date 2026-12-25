import 'package:material_ui/material_ui.dart';

import '../../shared/design.dart';

class BookingHistoryCard extends StatelessWidget {
  const BookingHistoryCard({
    super.key,
    required this.dateLine,
    required this.venue,
    required this.service,
    required this.appointment,
    required this.locality,
    required this.total,
    required this.status,
    required this.action,
    required this.photo,
    required this.onTap,
    this.details,
  });

  final String dateLine,
      venue,
      service,
      appointment,
      locality,
      total,
      status,
      action;
  final Widget photo;
  final Widget? details;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 7, bottom: 7),
          child: Text(
            dateLine,
            style: type(12, weight: 600, color: c.onSurfaceVariant),
          ),
        ),
        Material(
          color: c.surface,
          borderRadius: BorderRadius.circular(6),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              InkWell(
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 2),
                  child: Column(
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: SizedBox(
                              width: 64,
                              height: 96,
                              child: photo,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        venue,
                                        style: type(15, weight: 800),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Booking',
                                      style: type(
                                        10,
                                        color: c.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  service,
                                  style: type(12, color: c.onSurfaceVariant),
                                ),
                                const SizedBox(height: 10),
                                Text(appointment, style: type(13, weight: 750)),
                                Text(
                                  locality,
                                  style: type(12, color: c.onSurfaceVariant),
                                ),
                                const SizedBox(height: 4),
                                Text(total, style: type(12, weight: 700)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      const Divider(height: 1),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        child: Row(
                          children: [
                            Flexible(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: c.inverseSurface,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 5,
                                  ),
                                  child: Text(
                                    status,
                                    style: type(
                                      11,
                                      weight: 750,
                                      color: c.onInverseSurface,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Container(
                              height: 22,
                              width: 1,
                              color: c.outlineVariant,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(action, style: type(12, weight: 600)),
                            ),
                            Icon(
                              Icons.chevron_right,
                              size: 16,
                              color: c.onSurfaceVariant,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (details != null) details!,
            ],
          ),
        ),
      ],
    );
  }
}
