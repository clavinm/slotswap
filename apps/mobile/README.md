# SlotSwap mobile

SlotSwap for Android and iOS reads venue listings, reservations, payment status and check-in tickets from the web server. Set `SLOTSWAP_API_ORIGIN` to connect. **Bookings** shows the signed-in customer's records. See the [web setup and admin guide](../../README.md).

## Festival themes, banners and icons

One active campaign sets the launch scenery, logo, loaders, home carousel, navigation and light and dark colours. The launcher icon has its own switch. The launch animation starts with the saved calendar or bundled dates while the app checks the server. A successful sync takes precedence, including an empty schedule. Outside a campaign the app uses its standard brand colours.

Open **Platform overview → Festival banners** as a platform administrator. Choose a theme, set its inclusive India dates, and preview the text, button and icon. Enabled campaigns cannot overlap. Review the sample dates before publishing, especially dates that depend on local observance. To reuse a theme next year, update its dates.

Apply the `202612250001_festival_schedule` migration before deploying the web app. New mobile builds read `/api/festivals` on launch, resume, pull to refresh, every 15 minutes while active, and at India midnight. The public response can be cached for one minute. Offline devices use the last saved schedule, including an empty one. Before the first successful sync they use the bundled calendar.

Android switches to the selected launcher icon and restores the standard one when no icon is scheduled. iPhone users choose the seasonal or original icon in **Account → App icon**. Their choice stays in effect until they change it.

Edit the base calendar in `apps/web/src/features/festivals/catalogue.json`. From the repository root, run `node apps/mobile/tool/festival-art.mjs` to regenerate the icons, thumbnails and mobile calendar. Run `node apps/mobile/tool/paper-city.mjs` to export the layered banner scenes to both the app and admin preview. Keep the 800 × 450 artwork coordinates in sync with the window lights in `festival_scene.dart` and `festivals.css`. Adding a new theme ID also requires native launcher entries on each platform and a new app build. Admin edits to existing campaigns do not require an app update.

## Connect a local emulator

Use Flutter 3.50.1 stable and its bundled Dart 3.14 SDK. Start the web server as described in the root README. On Android, forward port 3000 and use the canonical web origin. For an iOS simulator, use the same origin and skip the forwarding command.

```sh
adb -s emulator-5554 reverse tcp:3000 tcp:3000
flutter run -d emulator-5554 \
  --dart-define=SLOTSWAP_API_ORIGIN=http://localhost:3000 \
  --dart-define=SLOTSWAP_ALLOW_LOCAL_HTTP=true
```

Run Flutter from `apps/mobile`. Use the origin in `BETTER_AUTH_URL` exactly. On a physical device, use a reachable HTTPS origin. Profile and release builds require HTTPS. **Account → Connection diagnostics** checks PostgreSQL and Redis via the server health route.

After onboarding, choose a neighbourhood in Mangaluru. Open a venue in Home or Explore, pick an available time, sign in and reserve. Complete checkout, then reopen the ticket from **Bookings**. Local checkout simulates payment against real booking records.

## Architecture and API configuration

GoRouter owns four tab navigators. Riverpod owns the shared neighbourhood and caches server results. Venue routes use API identifiers. Explore keeps its filters and scroll state while switching tabs.

The Dio client allows API paths on one configured origin, sets timeouts, maps failures to typed errors and cancels requests when their owner closes. It retries one transient GET and forwards the caller's idempotency key on writes. The session interceptor stores same-origin cookies in the platform's secure storage under an origin-specific namespace. An authenticated HTTP 401 signals expiration and clears that store. Error messages and diagnostics use controlled text without HTTP bodies or cookie values. The health parser treats the existing JSON shape as contract v1. [API contract](../../MOBILE_API_CONTRACT.md)

## Accounts and location

Open **Account → Sign in** to verify your mobile number. Signed-in users can choose **Account → More → Log out**. The app checks the session on startup and when it returns to the foreground. Signing out calls the server's revocation route before clearing the device cookie jar. The app stores onboarding completion and recent neighbourhood names in device preferences. It requests approximate location only when **Use my location** is tapped, uses one position to choose a supported area, and keeps manual search available when permission or services are unavailable.

Use `BYPASS_PERMISSION_LOCATION_ALWAYS=1` for iOS builds and simulator drives so the Swift Package Manager location plugin builds with foreground access only. Use a reachable HTTPS origin for a physical device when possible. [Geolocator platform setup](https://pub.dev/packages/geolocator)

## Verify and recapture

```sh
dart format --output=none --set-exit-if-changed lib test integration_test test_driver
flutter analyze
flutter test
```

For the native M3 authentication journey, use `--target=integration_test/auth_journey_test.dart` with the isolated server and matching API origin. Set the test-only Dart defines `SLOTSWAP_TEST_PHONE` and `SLOTSWAP_TEST_OTP` to a fictional Indian phone number and its configured Firebase test code. The journey verifies the code, restores the session after restart and checks logout. Use device-specific debug configuration from the table above. [M3 simulator screenshots](../../docs/mobile/m3/README.md)

For the live discovery journey, seed the isolated server and use `--target=integration_test/marketplace_journey_test.dart` with the API origin and local HTTP flags for your device. The journey checks public Home and Explore, paging, filters, grid mode, the venue handoff and the empty-results state. [M4 simulator screenshots](../../docs/mobile/m4/README.md)

For the native venue journey, run `node --env-file=.env.test --import tsx tests/support/seed-native-venue.ts` from the repository root after the regular test seed. Then use `--target=integration_test/venue_journey_test.dart` with the isolated API origin and debug HTTP flags. Add `--dart-define=SLOTSWAP_TEST_LIVE_VENUE=true` on one device to place and release a fictional hold through the loopback test server while the native picker is open. The native share button uses the platform share sheet. [M5 simulator screenshots](../../docs/mobile/m5/README.md) · [Share Plus setup](https://pub.dev/packages/share_plus/versions/13.3.1)

For native checkout, use the same isolated seed, set `PAYMENT_GATEWAY=local-simulation` on the server, and run `--target=integration_test/checkout_journey_test.dart`. Re-run the fixture seed before repeating the journey to provide fresh appointments. In the app, expand **Test outcome** to exercise failure, pending, delayed or duplicate callbacks. **Bookings** opens any booking owned by the signed-in customer. [M6 simulator screenshots](../../docs/mobile/m6/README.md)

The native customer journey uses the local web server and worker with simulated delivery. Seed the fictional venue before running `--target=integration_test/customer_journey_test.dart`. The journey creates a personal account, manages a booking and refund, saves a venue, and checks Slot Alerts, the inbox, appearance and sign-out. [M7 simulator screenshots](../../docs/mobile/m7/README.md)

## Live updates and deep links

The debug app keeps a public marketplace stream and an authenticated personal stream while it is in the foreground. Each stream reloads its views after a successful reconnect. A booking or deal signal refreshes live REST data, and a new notification refreshes the inbox and Home badge. Enable **Account → Notification preferences → Live banners** for an in-app notice while SlotSwap is open. The simulator uses the existing in-app worker delivery. Email and WhatsApp use simulated delivery.

Use `slotswap://open/notifications` for the inbox or `slotswap://open/checkout/<booking-id>` for booking details. The same installed-app scheme accepts `/bookings` and `/marketplace/<business-id>?branch=<branch-id>&slot=<slot-id>`. Booking links use the signed-in customer's server access. The mobile app resumes a valid link after first-run setup.

For the native live journey, seed the fictional venue in the isolated local database. Start the existing worker and web server with `BETTER_AUTH_URL=http://127.0.0.1:3485`, then start `node tests/support/mobile-live-proxy.mjs 3485 3486` from the root with the web server bound to port 3486. Run `--target=integration_test/realtime_journey_test.dart` against port 3485. Add `--dart-define=SLOTSWAP_TEST_STREAM_OUTAGE=true` on one device to close its event streams while an external test customer releases its appointment. The app reconnects and reads the current quote. The test proxy binds to loopback. [Simulator screenshots](../../docs/mobile/m8/README.md)

## SMS sign-in with Message Central

Use the copy buttons under **Your Credentials** in the Message Central console. Paste the full Customer ID into `MESSAGE_CENTRAL_CUSTOMER_ID` and the full Auth Token into `MESSAGE_CENTRAL_AUTH_TOKEN` in the private root `.env`. Restart the web server. If you use password-based token generation instead, set `MESSAGE_CENTRAL_PASSWORD` and leave the token field empty. [Message Central Verify Now India API](https://www.messagecentral.com/en-in/product/verify-now/api-india)

In Flutter, open **Account → Sign in**. Enter an Indian mobile number, request an SMS and enter the six-digit code. Returning phone users keep their accounts and bookings. The first successful verification of a new number creates a customer account.

## Choose a phone sign-in provider

Set `PHONE_AUTH_PROVIDER=message_central` to use the Message Central credentials above. Set `PHONE_AUTH_PROVIDER=firebase` and `FIREBASE_PROJECT_ID=rental-service-d17ae` to use Firebase. Restart the web server after changing the provider.

For Firebase, sign in to the Firebase CLI with access to this project. Run `flutterfire configure --project=rental-service-d17ae --platforms=android,ios` from `apps/mobile` and rebuild the app with the generated native configuration. Enable Phone sign-in in Firebase Authentication.

For Android, add the build's SHA-1 and SHA-256 fingerprints under the registered Firebase app. For iOS, set up the phone-auth URL scheme and configure APNs for silent app verification on physical devices. Use Firebase test phone numbers before trying live SMS. [Flutter setup](https://firebase.google.com/docs/flutter/setup) · [Flutter phone authentication](https://firebase.google.com/docs/auth/flutter/phone-auth) · [Android phone authentication](https://firebase.google.com/docs/auth/android/phone-auth)

SlotSwap verifies a fresh Firebase phone ID token for the configured project before creating a normal SlotSwap session. Existing phone accounts retain their bookings when switching providers.

### Brand color and logo

From the repository root, apply a brand with one command, then rebuild the app.

| Command | Appearance |
| --- | --- |
| `npm run mobile:brand -- purple` | Purple `#6353EC` with the rounded bolt |
| `npm run mobile:brand -- classic` | Blue `#3349A5` with the previous ticket logo |
| `npm run mobile:brand -- "#147A72"` | A custom color with the currently selected logo |

The command saves the selection in `apps/mobile/brand.json` and generates the Flutter palette and native launcher icons together. Both named presets remain available after choosing a custom color. To edit a preset directly, change its color in that file and run `npm run mobile:brand`. A full rebuild picks up launcher icon changes.

## Marketplace search

Configure SLOTSWAP_API_ORIGIN as usual. The microphone uses native platform permissions and calls the same server as text search. See [voice capture, live captions and recorded fallback](../../VOICE_SEARCH_DOCUMENTATION.md) and the [search API](../../SEARCH_API_DOCUMENTATION.md).

The optional native live integration check accepts SLOTSWAP_TEST_LIVE_ORIGIN and SLOTSWAP_TEST_SPEECH_FIXTURE in the search_journey_test.dart target. Use an isolated loopback server with live mode enabled and a generated mono PCM16 24 kHz English sample containing “salon” and “rupees”. It exercises the provider and incurs a small live audio charge. The default search journey uses the isolated voice-disabled backend.
