import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:slotswap_mobile/core/networking/api_client.dart';
import 'package:slotswap_mobile/features/discovery/live_voice.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slotswap_mobile/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Explore searches live inventory and recovers when voice is disabled',
    (tester) async {
      Future<void> waitFor(Finder finder) async {
        for (var i = 0; i < 60 && finder.evaluate().isEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 150));
        }
        expect(finder, findsWidgets);
      }

      final prefs = SharedPreferencesAsync();
      await prefs.setBool('slotswap.onboarding.completed.v1', true);
      await prefs.setStringList('slotswap.neighbourhoods.v1', ['Mangaluru']);
      app.main();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Explore').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Voice search'));
      await tester.pumpAndSettle();
      await waitFor(find.textContaining('unavailable'));
      await tester.tap(find.byTooltip('Close voice search'));
      await tester.pumpAndSettle();
      final field = find.byType(TextField).first;
      await tester.enterText(field, 'Cobalt under 300');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      await waitFor(find.byType(InputChip));
      expect(find.textContaining('Up to'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );
  const liveOrigin = String.fromEnvironment('SLOTSWAP_TEST_LIVE_ORIGIN');
  const fixture = String.fromEnvironment('SLOTSWAP_TEST_SPEECH_FIXTURE');
  if (liveOrigin.isNotEmpty && fixture.isNotEmpty) {
    testWidgets(
      'native PCM relay shows partial words and returns the final English budget',
      (tester) async {
        final origin = Uri.parse(liveOrigin), url = Uri.parse(fixture);
        expect(origin.host, anyOf('localhost', '127.0.0.1', '10.0.2.2'));
        expect(url.host, anyOf('localhost', '127.0.0.1', '10.0.2.2'));
        final http = HttpClient(),
            api = ApiClient(
              origin,
              cookies: CookieJar(),
              onSessionExpired: () {},
            );
        var partial = '';
        final voice = LiveVoice(api, 15, (s) => partial = s);
        try {
          final response = await (await http.getUrl(url)).close();
          expect(response.statusCode, 200);
          final data = BytesBuilder();
          await for (final chunk in response) {
            data.add(chunk);
          }
          final pcm = data.takeBytes();
          expect(pcm.length, lessThanOrEqualTo(720000));
          unawaited(voice.connect('en'));
          for (var offset = 0; offset < pcm.length; offset += 9600) {
            final end = offset + 9600 < pcm.length ? offset + 9600 : pcm.length;
            voice.append(Uint8List.sublistView(pcm, offset, end));
            await Future<void>.delayed(const Duration(milliseconds: 200));
          }
          final text = await voice.finish();
          expect(partial.toLowerCase(), contains('salon'));
          expect(text.toLowerCase(), contains('rupees'));
        } finally {
          voice.cancel();
          api.close();
          http.close(force: true);
        }
      },
    );
  }
}
