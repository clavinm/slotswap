import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/networking/api_client.dart';
import '../../shared/motion.dart';
import '../customer/customer_data.dart';
import '../discovery/marketplace.dart';

final _history = FutureProvider.autoDispose<List<Map<String, dynamic>>>((
  ref,
) async {
  final user = ref.watch(customerIdProvider);
  if (user == null) return [];
  return ref
      .watch(apiClientProvider)
      .get(
        '/api/cart',
        (j) => (j as List).cast<Map<String, dynamic>>(),
        query: {'view': 'redemptions'},
        authenticated: true,
      );
});

class CouponHistory extends ConsumerWidget {
  const CouponHistory({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Coupon history')),
    body: ref
        .watch(_history)
        .when(
          loading: () => const MotionProgress('Loading coupon history'),
          error: (_, _) => Center(
            child: TextButton(
              onPressed: () => ref.invalidate(_history),
              child: const Text('Retry coupon history'),
            ),
          ),
          data: (rows) => rows.isEmpty
              ? const Center(
                  child: Text('Your coupon reservations will appear here.'),
                )
              : ListView.builder(
                  itemCount: rows.length,
                  itemBuilder: (context, index) {
                    final row = rows[index];
                    return ListTile(
                      leading: const Icon(Icons.local_offer_outlined),
                      title: Text(row['promotion']['title'] as String),
                      subtitle: Text((row['status'] as String).toLowerCase()),
                      onTap: () =>
                          context.push('/reservation/${row['bookingId']}'),
                      trailing: Text(marketMoney(row['amount'] as int)),
                    );
                  },
                ),
        ),
  );
}
