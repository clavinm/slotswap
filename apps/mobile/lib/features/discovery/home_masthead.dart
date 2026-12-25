import 'package:material_ui/material_ui.dart';

import '../../app/launch_handoff.dart';
import '../../shared/design.dart';
import '../../shared/bolt_mark.dart';

class HomeMasthead extends StatelessWidget {
  const HomeMasthead({
    super.key,
    required this.area,
    this.detail,
    required this.onArea,
    required this.onAccount,
    this.onAlerts,
    this.unreadAlerts = 0,
  });

  final String area;
  final String? detail;
  final VoidCallback onArea, onAccount;
  final VoidCallback? onAlerts;
  final int unreadAlerts;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final handoff = LaunchHandoff.of(context);
    const markSize = 34.0;
    return Row(
      children: [
        Semantics(
          label: 'SlotSwap',
          child: SizedBox.square(
            key: handoff?.headerKey,
            dimension: markSize,
            child: handoff == null
                ? const BoltMark(size: markSize)
                : ValueListenableBuilder<bool>(
                    valueListenable: handoff.inFlight,
                    child: const BoltMark(size: markSize),
                    builder: (_, flying, child) =>
                        Opacity(opacity: flying ? 0 : 1, child: child),
                  ),
          ),
        ),

        const SizedBox(width: 5),
        Expanded(
          child: InkWell(
            onTap: onArea,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    detail?.isNotEmpty == true ? detail! : 'Your location',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: type(11, color: colors.onSurfaceVariant),
                  ),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          area,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: type(20, weight: 800),
                        ),
                      ),
                      Icon(
                        Icons.expand_more_rounded,
                        size: 18,
                        color: colors.primary,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        if (onAlerts != null)
          IconButton(
            onPressed: onAlerts,
            tooltip: unreadAlerts > 0
                ? 'Notifications, $unreadAlerts unread'
                : 'Notifications',
            icon: Badge.count(
              count: unreadAlerts,
              isLabelVisible: unreadAlerts > 0,
              child: const Icon(Icons.notifications_none_rounded),
            ),
          ),
        IconButton.filledTonal(
          onPressed: onAccount,
          tooltip: 'Open account',
          color: Festival.of(context)?.sky,
          icon: const Icon(Icons.person_outline_rounded),
        ),
      ],
    );
  }
}
