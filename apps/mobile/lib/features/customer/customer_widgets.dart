import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/design.dart';
import '../../shared/ticket_refresh_indicator.dart';
import '../auth/auth_session.dart';
import '../discovery/market_widgets.dart';
import 'customer_data.dart';

class CustomerGate extends ConsumerWidget {
  const CustomerGate({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authSessionProvider);
    final user = session.value;
    if (user != null && user.role != 'ADMIN') {
      return KeyedSubtree(key: ValueKey(user.id), child: child);
    }
    if (session.isLoading) return const Center(child: MarketLoading());
    if (session.hasError) {
      return Center(
        child: MarketStatus(
          title: 'Account couldn’t load',
          detail: marketError(session.error),
          action: 'Try again',
          onAction: ref.read(authSessionProvider.notifier).refresh,
        ),
      );
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: MarketStatus(
          title: user == null
              ? 'Sign in to continue'
              : 'Personal account required',
          detail: user == null
              ? 'Use your SlotSwap account to open this section.'
              : 'Open Account to switch to a personal booking profile.',
          action: user == null ? 'Sign in' : 'Open Account',
          onAction: () => user == null
              ? context.push('/booking-sign-in')
              : context.go('/account'),
        ),
      ),
    );
  }
}

class CustomerSurface extends StatelessWidget {
  const CustomerSurface({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

class CustomerList<T> extends StatelessWidget {
  const CustomerList({
    super.key,
    required this.result,
    required this.page,
    required this.onPage,
    required this.refresh,
    required this.item,
    required this.empty,
    this.header = const [],
    this.endLabel,
  });
  final AsyncValue<CustomerPage<T>> result;
  final int page;
  final ValueChanged<int> onPage;
  final Future<void> Function() refresh;
  final Widget Function(T) item;
  final Widget empty;
  final List<Widget> header;
  final String? endLabel;

  @override
  Widget build(BuildContext context) => TicketRefreshIndicator(
    onRefresh: refresh,
    child: ListView(
      key: ValueKey(page),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
      children: [
        ...header,
        if (result.isReloading || (result.isLoading && !result.hasValue))
          const MarketLoading()
        else if (result.hasError)
          MarketStatus(
            title: 'Couldn’t load this view',
            detail: marketError(result.error),
            action: 'Try again',
            onAction: refresh,
          )
        else if (result.value!.items.isEmpty && page == 1)
          empty
        else ...[
          for (final row in result.value!.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: item(row),
            ),
          if (endLabel != null &&
              result.value!.next == null &&
              result.value!.items.isNotEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  endLabel!,
                  style: type(
                    12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          if (page > 1 || result.value!.next != null)
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton(
                  onPressed: page > 1 ? () => onPage(page - 1) : null,
                  child: const Text('Previous'),
                ),
                Text('Page $page', style: type(12, weight: 750)),
                TextButton(
                  onPressed: result.value!.next == null
                      ? null
                      : () => onPage(result.value!.next!),
                  child: const Text('Next'),
                ),
              ],
            ),
        ],
      ],
    ),
  );
}

class VenueThumbnail extends StatelessWidget {
  const VenueThumbnail(this.venue, {super.key});
  final VenueSummary venue;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(10),
    child: SizedBox(
      width: 64,
      height: 70,
      child: MarketImage(
        venue.category ?? '',
        uri: venue.photo,
        identity: venue.id,
      ),
    ),
  );
}

void customerMessage(BuildContext context, Object value) {
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(value is String ? value : marketError(value))),
    );
  }
}
