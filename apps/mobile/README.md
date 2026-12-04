# SlotSwap mobile

This is the native M1 visual preview for Android and iOS. It runs against fictional, in-memory fixtures. A demo payment displays a sample ticket with a non-redeemable scan placeholder. Use the existing SlotSwap web app for live reservations during this phase.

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

## Source and assets

`lib/features` contains presentation for the priority screens. `lib/shared/design.dart` holds shared interface primitives. `lib/preview/fixtures.dart` contains only fictional venue, time and price data. The photos reuse the [licensed web assets](../../DESIGN_SYSTEM.md). Manrope is bundled under the [SIL Open Font License](assets/fonts/OFL.txt).

See the [mobile status](../../MOBILE_STATUS.md), [screen specification](../../MOBILE_SCREEN_SPEC.md), [design system](../../MOBILE_DESIGN_SYSTEM.md), [API contract](../../MOBILE_API_CONTRACT.md) and [phase plan](../../MOBILE_PLAN.md).
