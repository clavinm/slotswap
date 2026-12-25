import '../../shared/activity_art.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/design.dart';
import '../discovery/market_widgets.dart';
import '../discovery/marketplace.dart';
import 'customer_data.dart';
import 'customer_widgets.dart';
import '../live/foreground_alerts.dart';
import '../../app/links.dart';

class InboxScreen extends StatelessWidget {
  const InboxScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Notifications'),
      actions: [
        IconButton(
          tooltip: 'Notification preferences',
          onPressed: () => context.push('/account/notifications/preferences'),
          icon: const Icon(Icons.tune_rounded),
        ),
      ],
    ),
    body: const CustomerGate(child: _Inbox()),
  );
}

class _Inbox extends ConsumerStatefulWidget {
  const _Inbox();
  @override
  ConsumerState<_Inbox> createState() => _InboxState();
}

class _InboxState extends ConsumerState<_Inbox> {
  int _page = 1;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.invalidate(inboxProvider(1));
    });
  }

  Future<bool> _read(String? id) async {
    if (_busy) return false;
    setState(() => _busy = true);
    try {
      await ref.read(customerRepositoryProvider).markRead(id);
      if (!mounted) return false;
      ref.invalidate(inboxProvider);
      return true;
    } catch (error) {
      if (mounted) customerMessage(context, error);
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = inboxProvider(_page);
    final result = ref.watch(provider);
    final unread = result.isReloading ? 0 : result.value?.unread ?? 0;
    return CustomerList<InboxItem>(
      result: result.whenData((value) => value.page),
      page: _page,
      onPage: (value) => setState(() => _page = value),
      refresh: () async {
        ref.invalidate(provider);
      },
      header: [
        Row(
          children: [
            Expanded(
              child: Text(
                unread == 0 ? 'Activity' : '$unread unread',
                style: type(18, weight: 800),
              ),
            ),
            if (unread != 0)
              TextButton(
                onPressed: _busy ? null : () => _read(null),
                child: const Text('Mark all as read'),
              ),
          ],
        ),
        const SizedBox(height: 8),
      ],
      empty: const MarketStatus(
        art: ActivityArt.alerts,
        title: 'You’re all caught up',
        detail: 'Booking updates and matching openings will appear here.',
      ),
      item: (notice) => _Notice(
        notice: notice,
        open: _busy
            ? null
            : () async {
                final destination = notificationDestination(notice.href);
                if (notice.unread && !await _read(notice.id)) return;
                if (context.mounted && destination != null) {
                  context.push(destination);
                }
              },
        mark: _busy ? null : () => _read(notice.id),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.notice, this.open, this.mark});
  final InboxItem notice;
  final VoidCallback? open, mark;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final icon = switch (notice.kind) {
      'waitlist.match' => Icons.notifications_active_outlined,
      'deal.price_reduced' => Icons.sell_outlined,
      'booking.confirmed' ||
      'booking.completed' => Icons.event_available_outlined,
      'booking.cancelled' => Icons.event_busy_outlined,
      'payment.refunded' => Icons.currency_rupee_rounded,
      'appointment.reminder' || 'reservation.warning' => Icons.schedule_rounded,
      _ => Icons.notifications_none_rounded,
    };
    final parts = notice.message.split(' · ');
    final hasLink = notificationDestination(notice.href) != null;
    return CustomerSurface(
      child: Semantics(
        label: notice.unread ? 'Unread notification' : null,
        child: InkWell(
          onTap: hasLink || notice.unread ? open : null,
          child: ColoredBox(
            color: notice.unread
                ? colors.secondaryContainer.withValues(alpha: .37)
                : colors.surface,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(11, 9, 6, 9),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 37,
                    height: 37,
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, size: 19, color: colors.primary),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          parts.first,
                          style: type(14, weight: notice.unread ? 800 : 700),
                        ),
                        if (parts.length > 1)
                          Text(parts.skip(1).join(' · '), style: type(12)),
                        const SizedBox(height: 3),
                        Text(
                          marketAppointment(notice.created, 'Asia/Kolkata'),
                          style: type(11, color: colors.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  if (notice.unread)
                    IconButton(
                      tooltip: 'Mark as read',
                      onPressed: mark,
                      icon: Icon(
                        Icons.mark_email_read_outlined,
                        size: 20,
                        color: colors.primary,
                      ),
                    )
                  else if (hasLink)
                    const Padding(
                      padding: EdgeInsets.all(8),
                      child: Icon(Icons.chevron_right_rounded, size: 19),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class NotificationPreferencesScreen extends StatelessWidget {
  const NotificationPreferencesScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Notification preferences')),
    body: const CustomerGate(child: _Preferences()),
  );
}

class _Preferences extends ConsumerStatefulWidget {
  const _Preferences();
  @override
  ConsumerState<_Preferences> createState() => _PreferencesState();
}

class _PreferencesState extends ConsumerState<_Preferences> {
  Set<String>? _selected;
  bool _busy = false;

  Future<void> _save(Set<String> values) async {
    setState(() => _busy = true);
    try {
      await ref.read(customerRepositoryProvider).saveChannels(values);
      if (!mounted) return;
      ref.invalidate(inboxProvider);
      setState(() => _selected = null);
      customerMessage(context, 'Notification preferences saved.');
    } catch (error) {
      if (mounted) customerMessage(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = inboxProvider(1);
    final banners = ref.watch(foregroundBannersProvider);
    return ref
        .watch(provider)
        .when(
          loading: () => const MarketLoading(),
          error: (error, _) => Padding(
            padding: const EdgeInsets.all(18),
            child: MarketStatus(
              title: 'Preferences couldn’t load',
              detail: marketError(error),
              action: 'Try again',
              onAction: () => ref.invalidate(provider),
            ),
          ),
          data: (data) {
            final values = _selected ?? data.channels;
            return ListView(
              padding: const EdgeInsets.all(18),
              children: [
                Text('Delivery channels', style: type(20, weight: 800)),
                const SizedBox(height: 5),
                const Text(
                  'In-app updates appear in Notifications. Email and WhatsApp use simulated delivery.',
                ),
                const SizedBox(height: 12),
                ChannelChoices(
                  values: values,
                  onChanged: _busy
                      ? null
                      : (values) => setState(() => _selected = values),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: _busy || _selected == null
                      ? null
                      : () => _save(values),
                  child: Text(_busy ? 'Saving…' : 'Save preferences'),
                ),
                const SizedBox(height: 16),
                CustomerSurface(
                  child: SwitchListTile(
                    title: const Text('Live banners'),
                    subtitle: const Text(
                      'Show new in-app alerts while SlotSwap is open.',
                    ),
                    value: banners.value ?? false,
                    onChanged:
                        banners.isLoading || !data.channels.contains('in_app')
                        ? null
                        : (enabled) async {
                            try {
                              await ref
                                  .read(foregroundBannersProvider.notifier)
                                  .setEnabled(enabled);
                            } catch (error) {
                              if (context.mounted) {
                                customerMessage(context, error);
                              }
                            }
                          },
                  ),
                ),
              ],
            );
          },
        );
  }
}

class ChannelChoices extends StatelessWidget {
  const ChannelChoices({super.key, required this.values, this.onChanged});
  final Set<String> values;
  final ValueChanged<Set<String>>? onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 7,
    runSpacing: 4,
    children: [
      for (final channel in channelLabels.entries)
        FilterChip(
          selected: values.contains(channel.key),
          label: Text(channel.value),
          onSelected: onChanged == null
              ? null
              : (selected) => onChanged!({
                  ...values.where((value) => value != channel.key),
                  if (selected) channel.key,
                }),
        ),
    ],
  );
}
