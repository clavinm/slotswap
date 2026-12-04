# SlotSwap mobile

This is the native SlotSwap preview for Android and iOS. Its discovery and booking screens use fictional, in-memory fixtures. A demo payment displays a sample ticket with a labelled scan placeholder. Live reservations are available in the existing SlotSwap web app.

## Run the preview

Use Flutter 3.50.1 stable and its bundled Dart 3.14 SDK. Install Xcode with an iOS Simulator runtime for iOS, or Android Studio with the Android SDK and an emulator for Android. Configure a local development team in Xcode only for physical iOS devices. Simulator builds do not require a paid account. [Flutter iOS setup](https://docs.flutter.dev/platform-integration/ios/setup) · [Flutter Android setup](https://docs.flutter.dev/platform-integration/android/setup)

From this directory:

```sh
flutter doctor -v
flutter pub get
flutter devices
flutter run -d <device-id>
```

Open Explore and choose **Clayline Tennis Club**. Choose a time, select **6:00 PM**, continue to checkout and select **Pay in demo**. Choose **View sample booking** to find and reopen the ticket during the current app session. For the three onboarding concepts, open Account and select **Preview onboarding**.

See the [iPhone screenshots and booking walkthrough](../../docs/mobile/m1/README.md).

## Architecture and API configuration

GoRouter owns four independent tab navigators. The venue, slot, checkout, ticket and onboarding routes retain the full-screen preview layout. Riverpod owns the shared neighbourhood, saved venues and latest sample receipt. Discovery filters and scroll state stay with the Explore branch. In-app venue URLs use fixture IDs and optional day offsets. Transient checkout and confirmation routes recover safely when opened without their in-memory inputs. [GoRouter stateful shell](https://pub.dev/documentation/go_router/latest/go_router/StatefulShellRoute-class.html)

With no defines, the preview starts in fixture mode. Give the debug app an API origin to enable **Account → Connection diagnostics**, which reads the existing `/api/health` endpoint.

| Environment | Example `SLOTSWAP_API_ORIGIN` |
| --- | --- |
| iOS simulator | `http://127.0.0.1:3478` when the isolated test web server runs on the same Mac |
| Android emulator | `http://10.0.2.2:3478` for the emulator's host bridge |
| Physical device | A reachable development HTTPS origin, or a trusted private LAN address for a debug build |

```sh
flutter run -d <device-id> \
  --dart-define=SLOTSWAP_API_ORIGIN=http://127.0.0.1:3478 \
  --dart-define=SLOTSWAP_ALLOW_LOCAL_HTTP=true
```

Use an origin without a path, query, credentials or fragment. Enable `SLOTSWAP_ALLOW_LOCAL_HTTP` only for a debug build connected over loopback, Android's host bridge, a private IPv4 LAN or a `.local` name. Release and profile require HTTPS. For authenticated writes, the configured API origin must match the server's `BETTER_AUTH_URL`. Native sign-in and signed-out routing are M3 deliverables.

The Dio client allows API paths on one configured origin, sets timeouts, maps failures to typed errors and cancels requests when their owner closes. It retries one transient GET and forwards the caller's idempotency key on writes. The session interceptor stores same-origin cookies in the platform's secure storage under an origin-specific namespace. An authenticated HTTP 401 signals expiration and clears that store. Error messages and diagnostics use controlled text without HTTP bodies or cookie values. The health parser treats the existing JSON shape as contract v1. [API contract](../../MOBILE_API_CONTRACT.md)

## Verify and recapture

```sh
dart format --output=none --set-exit-if-changed lib test integration_test test_driver
flutter analyze
flutter test
flutter drive \
  --driver=test_driver/preview_driver.dart \
  --target=integration_test/preview_journey_test.dart \
  -d <ios-simulator-id>
flutter build apk --debug
```

The screenshot driver writes PNGs to `build/preview-screenshots` in this app. Set `SLOTSWAP_SCREENSHOTS` to choose another directory. Add `--dart-define=SLOTSWAP_RECORD_JOURNEY=true` to pace the first six screens when recording the simulator.

To include the local diagnostics and native secure-storage smoke checks in the simulator drive, supply the API origin and debug HTTP defines above, plus `--dart-define=SLOTSWAP_VERIFY_CONNECTION=true`. Use the isolated test server described in the root README. [Local web verification](../../README.md#verification)

## Source and assets

`lib/features` contains presentation for the priority screens. `lib/shared/design.dart` holds shared interface primitives. `lib/preview/fixtures.dart` contains only fictional venue, time and price data. The photos reuse the [licensed web assets](../../DESIGN_SYSTEM.md). Manrope is bundled under the [SIL Open Font License](assets/fonts/OFL.txt).

See the [mobile status](../../MOBILE_STATUS.md), [screen specification](../../MOBILE_SCREEN_SPEC.md), [design system](../../MOBILE_DESIGN_SYSTEM.md), [API contract](../../MOBILE_API_CONTRACT.md) and [phase plan](../../MOBILE_PLAN.md).
