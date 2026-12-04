import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slotswap_mobile/features/location/location_picker.dart';

import 'support/preview.dart';

void main() {
  testWidgets(
    'first-run guest setup saves the area and subsequent launch goes Home',
    (tester) async {
      final setup = MemorySetupStore(completed: false);
      await tester.pumpWidget(readyPreview(setup: setup));
      await tester.pumpAndSettle();
      expect(find.text('Skip'), findsOneWidget);
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'bej');
      await tester.pumpAndSettle();
      expect(find.text('Kadri'), findsNothing);
      await tester.tap(find.text('Bejai'));
      await tester.pumpAndSettle();
      expect(setup.completed, isTrue);
      expect(setup.recent, ['Bejai']);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(readyPreview(setup: setup));
      await tester.pumpAndSettle();
      expect(find.text('Skip'), findsNothing);
      expect(find.text('Bejai'), findsOneWidget);
      await tester.tap(find.text('Bejai'));
      await tester.pumpAndSettle();
      expect(find.text('Recent: Bejai'), findsOneWidget);
    },
  );

  testWidgets('a denied permission keeps manual selection usable', (
    tester,
  ) async {
    var calls = 0;
    final setup = MemorySetupStore();
    await tester.pumpWidget(
      readyPreview(
        setup: setup,
        locate: () async {
          calls++;
          throw const LocationIssue(
            'Location permission is off. Choose an area below.',
          );
        },
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mangaluru'));
    await tester.pumpAndSettle();
    expect(calls, 0);
    await tester.tap(find.text('Use my location'));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(
      find.text('Location permission is off. Choose an area below.'),
      findsOneWidget,
    );
    await tester.ensureVisible(find.text('Kadri'));
    await tester.tap(find.text('Kadri'));
    await tester.pumpAndSettle();
    expect(setup.recent, ['Kadri']);
    expect(find.text('Kadri'), findsOneWidget);
  });

  test('positions match supported areas only near Mangaluru', () {
    expect(nearestSupportedArea(12.879, 74.852), 'Kadri');
    expect(nearestSupportedArea(12.889, 74.838), 'Bejai');
    expect(
      () => nearestSupportedArea(12.97, 77.59),
      throwsA(isA<LocationIssue>()),
    );
  });

  testWidgets('registration validates inputs and hides passwords by default', (
    tester,
  ) async {
    await tester.pumpWidget(readyPreview());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create an account'));
    await tester.pumpAndSettle();
    final password = find.descendant(
      of: find.byKey(const ValueKey('auth-password')),
      matching: find.byType(EditableText),
    );
    expect(tester.widget<EditableText>(password).obscureText, isTrue);
    await tester.tap(find.byTooltip('Show password'));
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(password).obscureText, isFalse);
    await tester.tap(find.byTooltip('Hide password'));
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(password).obscureText, isTrue);
    final action = find.widgetWithText(FilledButton, 'Create an account');
    await tester.ensureVisible(action);
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);
  });
}
