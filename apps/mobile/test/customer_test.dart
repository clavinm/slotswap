import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slotswap_mobile/core/networking/api_failure.dart';
import 'package:slotswap_mobile/app/links.dart';
import 'package:slotswap_mobile/features/customer/customer_data.dart';
import 'package:slotswap_mobile/features/customer/favourite_button.dart';
import 'package:slotswap_mobile/shared/design.dart';

const _venue = '86f54d13-1c27-41eb-b6d3-d65ba25d6d9d';
const _branch = 'a6986829-041d-4163-8e0a-f3909f6fce12';

class _SavedRepository extends Fake implements CustomerRepository {
  Completer<void> response = Completer<void>();
  bool server = false;
  final writes = <bool>[];

  @override
  Future<Set<String>> savedIds(Iterable<String> ids) async => {
    if (server) _venue,
  };

  @override
  Future<void> save(String venue, bool saved) async {
    writes.add(saved);
    await response.future;
    server = saved;
  }
}

void main() {
  test(
    'inbox targets resolve only to known native booking or venue routes',
    () {
      expect(
        notificationDestination('/checkout/$_venue'),
        '/reservation/$_venue/details',
      );
      expect(
        notificationDestination(
          '/marketplace/$_venue?branch=$_branch&slot=$_venue',
        ),
        '/venues/$_venue?branch=$_branch&slot=$_venue',
      );
      for (final invalid in [
        'https://example.test/checkout/$_venue',
        '//example.test/checkout/$_venue',
        '/checkout/$_venue?external=true',
        '/marketplace/$_venue?slot=wrong',
        '/workspace/admin',
      ]) {
        expect(notificationDestination(invalid), isNull);
      }
    },
  );

  testWidgets(
    'saving updates immediately, rolls back on failure and reconciles on success',
    (tester) async {
      final repo = _SavedRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            customerIdProvider.overrideWithValue('fictional-customer'),
            customerRepositoryProvider.overrideWithValue(repo),
          ],
          child: MaterialApp(
            theme: slotTheme(Brightness.dark),
            home: const Scaffold(body: FavouriteButton(_venue)),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 60));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Save venue'));
      await tester.pump();
      expect(find.byTooltip('Remove saved venue'), findsOneWidget);
      expect(repo.server, isFalse);
      repo.response.completeError(const ApiFailure(ApiFailureKind.unavailable));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Save venue'), findsOneWidget);
      expect(find.text('SlotSwap is temporarily unavailable.'), findsOneWidget);

      repo.response = Completer<void>();
      await tester.tap(find.byTooltip('Save venue'));
      await tester.pump();
      repo.response.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      await tester.pumpAndSettle();
      expect(repo.writes, [true, true]);
      expect(repo.server, isTrue);
      expect(find.byTooltip('Remove saved venue'), findsOneWidget);
    },
  );
}
