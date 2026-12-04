import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:slotswap_mobile/app/preview_app.dart';
import 'package:slotswap_mobile/shared/design.dart';

void main() {
  test('formats whole rupees in Indian digit groups', () {
    expect(money(123456), '₹1,23,456');
    expect(money(-1500), '-₹1,500');
  });

  for (final size in [
    const Size(320, 568),
    const Size(390, 844),
    const Size(412, 915),
  ]) {
    testWidgets('priority preview journey fits $size', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const SlotSwapPreview());
      await tester.pumpAndSettle();
      expect(find.text('Good things come\nlast minute.'), findsOneWidget);
      await tester.tap(find.text('Explore'));
      await tester.pumpAndSettle();
      expect(find.text('4 openings'), findsOneWidget);
      await tester.tap(find.text('Clayline Tennis Club').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose a time'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Continue'))
            .onPressed,
        isNull,
      );
      final time = find.text('6:00 PM');
      await tester.scrollUntilVisible(
        time,
        85,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(time);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Checkout'), findsOneWidget);
      await tester.tap(find.text('Pay in demo'));
      await tester.pumpAndSettle();
      expect(find.text('QR preview only'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
