import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slotswap_mobile/core/networking/api_failure.dart';
import 'package:slotswap_mobile/features/auth/auth_repository.dart';
import 'package:slotswap_mobile/features/auth/auth_session.dart';
import 'package:slotswap_mobile/features/customer/account_screen.dart';
import 'package:slotswap_mobile/shared/design.dart';

class _Session extends AuthSession {
  int attempts = 0;
  final retry = Completer<void>();

  @override
  Future<SessionUser?> build() async => const SessionUser(
    id: 'fixture',
    name: 'Alex',
    email: 'alex@example.test',
    role: 'ADMIN',
  );

  @override
  Future<void> logout() async {
    attempts++;
    if (attempts == 1) throw const ApiFailure(ApiFailureKind.offline);
    await retry.future;
    state = const AsyncData(null);
  }
}

void main() {
  testWidgets(
    'Account confirms logout, handles retries and blocks duplicate taps',
    (tester) async {
      final session = _Session();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [authSessionProvider.overrideWith(() => session)],
          child: MaterialApp(
            theme: slotTheme(Brightness.light),
            home: const Scaffold(body: CustomerAccountScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final dialog = find.byType(Dialog);
      final action = find.descendant(
        of: dialog,
        matching: find.byType(FilledButton),
      );
      await tester.tap(find.text('Log out'));
      await tester.pumpAndSettle();
      expect(find.text('Log out of SlotSwap?'), findsOneWidget);
      expect(session.attempts, 0);
      await tester.tap(find.text('Stay signed in'));
      await tester.pumpAndSettle();
      expect(dialog, findsNothing);
      expect(session.attempts, 0);
      expect(find.text('Alex'), findsOneWidget);

      await tester.tap(find.text('Log out'));
      await tester.pumpAndSettle();
      await tester.tap(action);
      await tester.pumpAndSettle();
      expect(dialog, findsOneWidget);
      expect(
        find.text(const ApiFailure(ApiFailureKind.offline).message),
        findsOneWidget,
      );
      expect(find.text('Alex'), findsOneWidget);

      await tester.tap(action);
      await tester.pump();
      expect(find.text('Signing out…'), findsOneWidget);
      expect(tester.widget<FilledButton>(action).onPressed, isNull);
      expect(session.attempts, 2);
      session.retry.complete();
      await tester.pumpAndSettle();
      expect(dialog, findsNothing);
      expect(find.text('Guest profile'), findsOneWidget);
    },
  );
}
