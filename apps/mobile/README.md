# SlotSwap mobile

This is the native SlotSwap app for Android and iOS. With an API origin, the app uses public venue data, real reservations through SlotSwap’s booking engine, and the server’s test-payment simulator. A confirmed booking can show its server-issued check-in QR. Launching without an origin runs the fictional design preview, including sample checkout and tickets.

## Run the preview

Use Flutter 3.50.1 stable and its bundled Dart 3.14 SDK. Install Xcode with an iOS Simulator runtime for iOS, or Android Studio with the Android SDK and an emulator for Android. Configure a local development team in Xcode only for physical iOS devices. Simulator builds do not require a paid account. [Flutter iOS setup](https://docs.flutter.dev/platform-integration/ios/setup) · [Flutter Android setup](https://docs.flutter.dev/platform-integration/android/setup)

From this directory:

```sh
flutter doctor -v
flutter pub get
flutter devices
flutter run -d <device-id>
```

On a fresh install, swipe through onboarding or choose **Skip**, then select a Mangaluru neighbourhood. Guests can go straight to Home and Explore. To try the fixture booking, choose **Mangaluru** or **Kadri**, open Explore, and select **Clayline Tennis Club**. Choose **6:00 PM**, continue to checkout, choose **Proceed to payment**, and select **Pay in demo**. Choose **View sample booking** to reopen the ticket during the current app session. Replay the introduction from **Account → Preview onboarding**.

See the [iPhone screenshots and booking walkthrough](../../docs/mobile/m1/README.md).

## Architecture and API configuration

GoRouter owns four independent tab navigators. The venue, slot, checkout, ticket and onboarding routes retain the full-screen preview layout. Riverpod owns the shared neighbourhood, saved venues and latest sample receipt. Discovery filters and scroll state stay with the Explore branch. In-app venue URLs use fixture IDs and optional day offsets. Transient checkout and confirmation routes recover safely when opened without their in-memory inputs. [GoRouter stateful shell](https://pub.dev/documentation/go_router/latest/go_router/StatefulShellRoute-class.html)

With no defines, the app starts in fixture mode. Give the debug app an API origin to enable live discovery, account sign-in and **Account → Connection diagnostics**, which reads the existing `/api/health` endpoint.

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

Use an origin without a path, query, credentials or fragment. Enable `SLOTSWAP_ALLOW_LOCAL_HTTP` only for a debug build connected over loopback, Android's host bridge, a private IPv4 LAN or a `.local` name. Release and profile require HTTPS. For authenticated writes, the configured API origin must match the server's `BETTER_AUTH_URL` exactly. With the isolated test server at `http://127.0.0.1:3478`, use that origin on the Android emulator after running `adb -s <emulator-id> reverse tcp:3478 tcp:3478`. The host-bridge address works for health reads, while the reversed port lets auth writes use the server's canonical origin.

The Dio client allows API paths on one configured origin, sets timeouts, maps failures to typed errors and cancels requests when their owner closes. It retries one transient GET and forwards the caller's idempotency key on writes. The session interceptor stores same-origin cookies in the platform's secure storage under an origin-specific namespace. An authenticated HTTP 401 signals expiration and clears that store. Error messages and diagnostics use controlled text without HTTP bodies or cookie values. The health parser treats the existing JSON shape as contract v1. [API contract](../../MOBILE_API_CONTRACT.md)

## Accounts and location

Open **Account** to register or sign in with email and password against the configured Better Auth server. The app checks the session on startup and when it returns to the foreground. Signing out calls the server's revocation route before clearing the device cookie jar. Passwords are submitted for the current request and cleared from the form after success. The app stores onboarding completion and recent neighbourhood names in device preferences. It requests approximate location only when **Use my location** is tapped, uses one position to choose a supported area, and keeps manual search available when permission or services are unavailable.

Use `BYPASS_PERMISSION_LOCATION_ALWAYS=1` for iOS builds and simulator drives so the Swift Package Manager location plugin builds with foreground access only. Use a reachable HTTPS origin for a physical device when possible. [Geolocator platform setup](https://pub.dev/packages/geolocator)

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

To include local diagnostics and the native secure-storage smoke check in the fixture booking journey, supply the API origin and debug HTTP defines above, plus `--dart-define=SLOTSWAP_MARKET_PREVIEW=true` and `--dart-define=SLOTSWAP_VERIFY_CONNECTION=true`. Use the isolated test server described in the root README. [Local web verification](../../README.md#verification)

For the native M3 authentication journey, use `--target=integration_test/auth_journey_test.dart` with the isolated server and matching API origin. The journey creates a fictional account, recreates the Flutter app with a fresh provider scope to check secure-cookie restoration, tests an incorrect password, and confirms sign-out. Use device-specific debug configuration from the table above. [M3 simulator screenshots](../../docs/mobile/m3/README.md)

For the live discovery journey, seed the isolated server and use `--target=integration_test/marketplace_journey_test.dart` with the API origin and local HTTP flags for your device. The journey checks public Home and Explore, paging, filters, grid mode, the venue handoff and the empty-results state. [M4 simulator screenshots](../../docs/mobile/m4/README.md)

For the native venue journey, run `node --env-file=.env.test --import tsx tests/support/seed-native-venue.ts` from the repository root after the regular test seed. Then use `--target=integration_test/venue_journey_test.dart` with the isolated API origin and debug HTTP flags. Add `--dart-define=SLOTSWAP_TEST_LIVE_VENUE=true` on one device to place and release a fictional hold through the loopback test server while the native picker is open. The native share button uses the platform share sheet. [M5 simulator screenshots](../../docs/mobile/m5/README.md) · [Share Plus setup](https://pub.dev/packages/share_plus/versions/13.3.1)

For native checkout, use the same isolated seed, set `PAYMENT_GATEWAY=local-simulation` on the server, and run `--target=integration_test/checkout_journey_test.dart`. Re-run the fixture seed before repeating the journey to provide fresh appointments. In the app, expand **Test outcome** to exercise failure, pending, delayed or duplicate callbacks. **Bookings** opens any booking owned by the signed-in customer. [M6 simulator screenshots](../../docs/mobile/m6/README.md)

The native customer journey uses the local web server and worker with simulated delivery. Seed the fictional venue before running `--target=integration_test/customer_journey_test.dart`. The journey creates a personal account, manages a booking and refund, saves a venue, and checks Slot Alerts, the inbox, appearance and sign-out. [M7 simulator screenshots](../../docs/mobile/m7/README.md)

## Live updates and deep links

The debug app keeps a public marketplace stream and an authenticated personal stream while it is in the foreground. Each stream reloads its views after a successful reconnect. A booking or deal signal refreshes live REST data, and a new notification refreshes the inbox and Home badge. Enable **Account → Notification preferences → Live banners** for an in-app notice while SlotSwap is open. The simulator uses the existing in-app worker delivery. Email and WhatsApp use simulated delivery.

Use `slotswap://open/notifications` for the inbox or `slotswap://open/checkout/<booking-id>` for booking details. The same installed-app scheme accepts `/bookings` and `/marketplace/<business-id>?branch=<branch-id>&slot=<slot-id>`. Booking links use the signed-in customer's server access. The mobile app resumes a valid link after first-run setup.

For the native live journey, seed the fictional venue in the isolated local database. Start the existing worker and web server with `BETTER_AUTH_URL=http://127.0.0.1:3485`, then start `node tests/support/mobile-live-proxy.mjs 3485 3486` from the root with the web server bound to port 3486. Run `--target=integration_test/realtime_journey_test.dart` against port 3485. Add `--dart-define=SLOTSWAP_TEST_STREAM_OUTAGE=true` on one device to close its event streams while an external test customer releases its appointment. The app reconnects and reads the current quote. The test proxy binds to loopback. [Simulator screenshots](../../docs/mobile/m8/README.md)

## Motion and performance

The profile journey repeats the preview flow from Explore through the venue, slot picker, checkout and confirmation. Run it with the same emulator, resolution and system settings before and after a change.

```sh
SLOTSWAP_MOTION_OUTPUT=build/motion-profile flutter drive --profile \
  --driver=test_driver/motion_driver.dart \
  --target=integration_test/motion_journey_test.dart \
  -d <android-device-id>
```

The driver writes Flutter frame build, raster and total timings in microseconds and the decoded image-cache size. For a visual check use the same driver with a debug simulator build and add `--dart-define=SLOTSWAP_CAPTURE_MOTION=true`. This compares the normal and reduced-motion booking states. Screenshot capture runs separately from profiling. iOS simulator builds use debug mode. [Verification and measurement notes](../../docs/mobile/m9/README.md)

For per-frame inspection, start `flutter run --profile -d <android-device-id>` with the preview data and open the terminal's local DevTools link. In **Performance**, follow the same booking path and select a slow frame to inspect its UI and raster work.

## Source and assets

`lib/features` contains presentation for the priority screens. `lib/shared/design.dart` holds shared interface primitives. `lib/preview/fixtures.dart` contains only fictional venue, time and price data. The photos reuse the [licensed web assets](../../DESIGN_SYSTEM.md). Manrope is bundled under the [SIL Open Font License](assets/fonts/OFL.txt).

See the [mobile status](../../MOBILE_STATUS.md), [screen specification](../../MOBILE_SCREEN_SPEC.md), [design system](../../MOBILE_DESIGN_SYSTEM.md), [API contract](../../MOBILE_API_CONTRACT.md) and [phase plan](../../MOBILE_PLAN.md).
