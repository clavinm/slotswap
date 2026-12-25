# SlotSwap mobile status

| Phase | Status |
| --- | --- |
| M0 — Repository and API audit | COMPLETED |
| M1 — Design system and native preview | COMPLETED |
| M2 — Flutter architecture and navigation | COMPLETED |
| M3 — Authentication and onboarding | COMPLETED |
| M4 — Home and marketplace | COMPLETED |
| M5 — Venue details and slot selection | COMPLETED |
| M6 — Reservations, checkout and payment simulation | COMPLETED |
| M7 — Bookings, favourites and account | COMPLETED |
| M8 — Real-time updates and notifications | COMPLETED |
| M9 — Animations and performance | COMPLETED |
| M10–M11 | NOT_STARTED |

## M0 audit revalidation · 4 December 2026

Audited clean baseline `bd9224b` against the Flutter master specification and the existing web roadmap, project status, architecture, decisions and README. Traced Better Auth sessions and role checks, PostgreSQL inventory constraints and transactions, Redis booking leases, simulated checkout and check-in, cancellation recovery, dynamic pricing, notification delivery and PostgreSQL-backed SSE to the existing routes and domain services.

Expanded the [API contract](MOBILE_API_CONTRACT.md) with actual payloads, response formats, error envelopes, auth and retry rules, and missing mobile read surfaces. Updated the M0 handoff in the [mobile plan](MOBILE_PLAN.md). This audit changes only those two documents and this status record. Native auth validation, live data reads and stream consumption remain upcoming milestones.

| Check | Actual result |
| --- | --- |
| Flutter toolchains | `flutter doctor -v` reported no issues with Flutter 3.50.1 and Dart 3.14.0. `flutter devices` detected the iPhone 17 Pro simulator on iOS 26.5 and the arm64 Android emulator on API 35. The machine's separate default Dart 3.6.1 installation is below the app constraint. |
| Mobile setup and analysis | `flutter pub get --offline` resolved the committed lockfile. Formatting checked 11 files with no changes required. `flutter analyze` reported no issues. |
| Flutter tests | All 4 passed. The tests cover rupee formatting and the preview booking flow at 320×568, 390×844 and 412×915 logical pixels. |
| Local database and API | Prisma reported 10 applied migrations and an up-to-date schema. Six read-only HTTP smoke checks passed for database/cache health, marketplace data and validation, signed-out session, and public/private SSE access. |
| Web production build | Passed in a clean snapshot using the existing lockfile and the isolated test environment with local payment simulation. |
| Backend regression suite | All 41 Vitest tests passed across 8 files on dedicated local PostgreSQL and Redis test services. |
| Browser regression suite | All 42 Playwright tests passed in Chrome in 1.6 minutes. Each of the two 100-request contention cases returned one success, 99 conflicts and one persisted hold. |
| Screenshot review | Reviewed the six priority screens and the two selection sheets from the existing iPhone simulator captures. Checkout and ticket visibly identify themselves as samples. These captures verify the fixture UI. [Design evidence](docs/mobile/m1/README.md) |

An initial browser run used an older local production build and was stopped. The audit uses a fresh production build from `bd9224b` for browser verification.

At the time of this audit, M1 was awaiting visual review.

## M1 design pass · 4 December 2026

Reviewed all six priority screens from the committed Flutter preview and refined the discovery-to-ticket journey. Home now shows the SlotSwap masthead and focuses the Explore search field when tapped. Explore uses the selected neighbourhood and adds date, discount and price filters with visible active choices. The date carries through the venue and slot picker. Checkout carries the selected test method into a sample receipt. Confirmation pins its actions within reach and the Bookings tab can reopen the latest sample ticket during the session.

M1 uses bundled photographs, fictional appointments and local simulations throughout. The ticket's scan area stays labelled as a sample. This pass consists of Flutter presentation, fixtures, checks, and mobile documentation and evidence.

| Check | Actual result |
| --- | --- |
| Dart formatting and Flutter analysis | Checked 11 Dart files with no formatting changes required. Flutter analysis reported no issues. |
| Flutter tests | All 6 passed. Coverage includes search focus and clearing, neighbourhood/date/discount propagation, rupee formatting, and checkout-to-ticket reopening at 320×568, 390×844 and 412×915 logical pixels. |
| iPhone 17 Pro simulator | The iOS 26.5 integration journey passed. Captured and reviewed 15 rendered screens and states, including all six priority screens, the updated filter sheet, the reopened ticket and dark Explore. [Simulator captures](docs/mobile/m1/README.md) |
| Booking walkthrough | Recorded the native journey from Home through sample confirmation and the Bookings tab. Reviewed and trimmed to about 16 seconds. [Recording](docs/mobile/m1/booking-journey.mp4) |
| Android emulator | The debug APK built, installed and launched on the arm64 Android 15 emulator. Reviewed the rendered Home screen. [Android capture](docs/mobile/m1/android-home.jpg) |
| Backend regression suite | All 41 Vitest tests passed across 8 files against dedicated local PostgreSQL and Redis test services, with local payment simulation. |

## Original M1 preview baseline

M1 adds the Flutter application, bundled assets, platform projects, and automated preview checks under [apps/mobile](apps/mobile/README.md). The six priority screens are Home, Explore, Venue, Slot selection, Checkout and Confirmation. The supporting preview includes three onboarding pages, a Bookings placeholder, Account, a neighbourhood sheet and a filter sheet. The root README now links to the mobile setup.

The preview uses fictional local fixtures, simulated payment actions and a clearly labelled sample scan area. No API, database schema, Redis, authentication or payment integration was changed.

### Original M1 verification

| Check | Actual result |
| --- | --- |
| Dart formatting | 11 files checked with no changes required. |
| `flutter analyze` | Passed with no issues. |
| `flutter test` | 4 passed. Coverage includes rupee formatting and the six-screen journey at 320×568, 390×844 and 412×915 logical pixels. |
| iPhone 17 Pro simulator drive | Passed on iOS 26.5. The test captured 13 screens and states, including the complete preview booking flow, three onboarding pages, tabs and sheets. |
| Standalone iOS simulator build | Built and launched. Home rendered on the iPhone 17 Pro simulator. |
| Android debug APK | Built successfully and launched on the arm64 Android emulator. |
| Backend regression suite | 41 tests passed in 8 files against dedicated local PostgreSQL and Redis test services. |

The original simulator run reviewed the six priority screens after correcting header overflows surfaced by the responsive tests.

## M2 architecture and navigation · 4 December 2026

The user requested M2 after the M1 design review, authorizing progression from the delivered preview. M2 keeps the six priority screens and separates presentation, navigation, fixture state and transport. GoRouter provides four independent tab stacks and full-screen venue, slot, checkout, confirmation, ticket and onboarding routes. Riverpod owns shared preview state. Route recovery handles unknown venues and missing transient checkout or ticket inputs.

The client foundation includes an optional API origin, platform-scoped secure cookie storage, HTTP timeouts, cancellation, typed errors, a single retry for eligible GET failures, 401 session-expiry signaling and explicit idempotency keys on writes. Account diagnostics exercises the versioned health parser through the existing Next.js endpoint. Changes are limited to mobile code, platform settings, dependencies, tests, documentation and simulator evidence. Native sign-in and live marketplace integration are later phases. [Mobile setup](apps/mobile/README.md#architecture-and-api-configuration)

| Check | Actual result |
| --- | --- |
| Flutter setup and analysis | Resolved dependencies with Flutter 3.50.1 and Dart 3.14.0. Formatting checked 22 Dart files. `flutter analyze` passed without issues. |
| Flutter tests | All 16 passed. Coverage includes search focus, independent tab state, system Back, deep-route recovery, the sample booking flow at three sizes, cookie isolation and expiry, cancellation, retry limits and payload validation. The initial search-focus regression on a lazily opened Explore tab was corrected and retested. |
| iPhone 17 Pro simulator | The preview journey passed on iOS 26.5, including sample-ticket reopening, a real `/api/health` request and a native secure-storage fixture write/read/delete round trip. Reviewed 16 captures. |
| Android 15 emulator | Built and installed the arm64 debug APK. Connection diagnostics showed live PostgreSQL and Redis connectivity from the emulator. System Back returned from diagnostics to Account and then to Home. |
| Backend regression suite | All 41 tests passed on the dedicated local PostgreSQL and Redis test services in local payment simulation mode. |

Native device checks used simulators and the isolated local API. M3 starts with actual Better Auth session restoration and sign-in. [M2 screenshots](docs/mobile/m2/README.md)

## M3 authentication and onboarding · 4 December 2026

Implemented branded startup, first-run onboarding, guest entry, saved onboarding and neighbourhood choices, native email registration and sign-in, server-backed session restoration, sign-out and expiry handling. The existing Better Auth routes issue and revoke the cookies. Device preferences store onboarding completion and recent area names. The Home header displays the city and selected area with shortcuts to change location and open Account. The location action requests foreground permission on demand, maps one position to a supported Mangaluru neighbourhood and offers manual search when location cannot be used.

Changed the Flutter screens, route setup, local preferences, cookie lifecycle, native location permission setup, tests and mobile documentation. Booking and inventory remain fixture-based in the app. [Mobile setup](apps/mobile/README.md#accounts-and-location) · [API audit](MOBILE_API_CONTRACT.md)

| Check | Actual result |
| --- | --- |
| Flutter formatting and analysis | Checked 33 Dart files. `flutter analyze` reported no issues. |
| Flutter unit and widget tests | All 23 passed. Coverage includes first-run and returning guest state, field validation and password visibility, session expiry, failed sign-out, neighbourhood search and the manual fallback when location permission is denied. The preview journey fits 320, 390 and 412 logical pixels. |
| Android 15 emulator | Passed first-run onboarding, actual signup and account restoration, wrong-password rejection followed by successful sign-in, and sign-out against the isolated Better Auth server. Reviewed the captured screens. [Android captures](docs/mobile/m3/android-auth-flow.jpg) |
| iPhone 17 Pro simulator running iOS 26.5 | Passed the same first-run and live authentication journey. With foreground permission and a simulated position, **Use my location** changed the selected area from Bejai to Kadri. Reviewed the captured screens. [iPhone captures](docs/mobile/m3/ios-auth-flow.jpg) |
| Native preview regression | The iPhone booking preview passed through Home, Explore, time selection, demo checkout and ticket reopening. The local API health check and secure-storage round trip also passed. |
| Backend regression suite | All 41 Vitest tests passed using dedicated local PostgreSQL and Redis services and local payment simulation. |

[M3 simulator screenshot gallery](docs/mobile/m3/README.md)

## M4 home and marketplace · 4 December 2026

Verified the M0–M3 records and inspected the existing discovery, pricing and cancellation logic at baseline `928d3b7`. Home and Explore now use public inventory when an API origin is configured. Home includes the category catalogue, promotional banners, tonight’s and recently cancelled openings, nearby and savings collections, slot-alert access and deterministic recommendations. Explore has sticky search, category and location choices, date, price, discount and radius filters, sorting, a paged list and grid, and loading, empty and retry states.

The existing marketplace query supplies prices, cutoffs and eligibility. M4 adds a public category read and two opt-in collections. The availability, booking, authentication, payment and worker write paths are preserved. Offer cards open a native summary and hand off the exact business, branch and slot to the existing web listing. Saved venues are kept for the current app session. The standalone demo continues to use labelled fictional fixtures. [Mobile API contract](MOBILE_API_CONTRACT.md) · [Mobile setup](apps/mobile/README.md)

| Check | Actual result |
| --- | --- |
| Flutter formatting, analysis and tests | Checked 39 Dart files. Analysis reported no issues. All 28 unit and widget tests passed. New coverage verifies server query units, time zones and paise, malformed responses, catalogue and collection rendering, URL handoff, search focus, pagination, retry and filter clearing. |
| Web production build and static checks | Build, lint, TypeScript checks and Prettier checks on the changed web and browser-test files passed. |
| Backend regression suite | All 41 Vitest tests passed on local PostgreSQL and Redis. |
| Chrome regression suite | All 43 Playwright tests passed. Checks include public category data, genuine review averages, branch-local evening selection, actual recovery after cancellation, and both two-process reservation contention cases. |
| Cross-phase mobile regression | Android 15 passed first-run guest onboarding, real registration, cookie restoration, wrong-password rejection, successful sign-in and sign-out with the live catalogue enabled. The fixture booking flow also passed Flutter widget tests at 320, 390 and 412 logical pixels. |
| Android 15 emulator and iPhone 17 Pro simulator | Both passed a native journey against a fresh local database seeded with fictional listings. Each checked Home, server-side search and sorting, a second results page, list and grid modes, the opening summary, and the empty state followed by reset. Reviewed six captures from each platform. [Simulator screenshots](docs/mobile/m4/README.md) |

Native venue availability belongs to M5. The app links notifications and Slot Alerts to the customer workspace until those screens are implemented in M7. All verification used local infrastructure and simulated payments.

## M5 venue details and slot selection · 4 December 2026

Verified the M0–M4 records and inspected the web venue, inventory, cancellation and event paths at baseline `0da538a`. Live marketplace cards now open native venue pages with a swipeable gallery, branch choices, completed-booking reviews, service and facility information, hours, cancellation terms, directions, favourites and sharing. The native time picker includes a date strip and calendar, service and resource filters, three dayparts, public availability states and a sticky quote summary.

The two new public reads expose approved venues and a 45-day availability window, with up to 48 slots per page. The web marketplace and native availability reuse the same SQL for eligible quotes. The picker responds to public availability signals and rechecks the current price and slot before browser handoff. The web flow continues to own reservations and checkout until M6. The database schema, authenticated write paths, payment simulator and worker are preserved. [API contract](MOBILE_API_CONTRACT.md)

| Check | Actual result |
| --- | --- |
| Flutter formatting, analyzer and tests | Checked 45 Dart files. All 31 unit and widget tests passed. New coverage includes scoped venue routing, malformed quotes, public SSE parsing, invalidating a held selection, quote-change reconfirmation, date reset and the exact web handoff. |
| Web production build and static checks | Next.js production build, ESLint, TypeScript checks and changed-file Prettier checks passed. |
| Backend domain regression | All 41 Vitest tests passed on the isolated local PostgreSQL and Redis services. |
| Chrome and API regression | All 45 Playwright tests passed, including public venue scope, retired inventory exclusion, quote parity, local-midnight and pagination boundaries, existing live updates and both 100-request reservation races. |
| iPhone 17 Pro simulator, iOS 26.5 | Passed the live venue and time-selection journey. Reviewed seven captures covering the gallery, available and unavailable states, resource filtering, selection, the calendar, and the empty branch. [iPhone captures](docs/mobile/m5/ios-venue.jpg) |
| Android 15 emulator | Passed the same native journey. A second customer placed a real hold through the isolated server, and the open picker changed the selected slot to Held and disabled Continue on web without a manual refresh. The test released the hold. Reviewed eight captures. [Android captures](docs/mobile/m5/android-venue.jpg) |

The first native test used a query identical to the venue name, so its text finder tapped the search field. The corrected test opens the actual result. A retired-slot fixture also needed to satisfy the existing database rule that retired inventory is blocked. The reruns passed. [Screenshot gallery](docs/mobile/m5/README.md)

## M6 checkout and payment simulation · 4 December 2026

Verified the M0–M5 records and inspected the booking, pricing, payment and check-in flows at baseline `81e101d`. The live mobile flow reserves the selected quote through the existing booking engine. The Payments screen follows SlotSwap web with a venue photograph, hold timer, savings, method picker, bill and sticky Pay button. Test payments use canned choices and run through the existing simulator. The receipt uses the frozen amount, server-issued check-in QR and reopens from Bookings on the same device.

| Check | Actual result |
| --- | --- |
| Web production build and static checks | Next.js production build, ESLint, TypeScript and changed-file Prettier checks passed. |
| Backend regression | All 42 Vitest tests passed across 8 files, including the simulation-only provider guard. |
| Browser and API regression | All 47 Playwright tests passed. The new cases covered the frozen quote, stable reservation retry, conflicting quote, customer scope, duplicate settlement, one-time check-in, pending completion, delayed settlement, failed payment, cancellation and hold expiry. Existing browser and contention tests also passed. |
| Flutter formatting, analyzer and tests | All 50 Dart files passed the formatting check. The analyzer reported no issues. All 35 tests passed, including payment selection and consent at 320×568 and 390×844, invalid checkout payloads and coalesced reservation completion. |
| Android 15 emulator | The live journey passed with a ₹1,500 slot. It created a reservation, submitted a simulated card payment, revealed the QR and reopened the booking. Reviewed four native captures. [Android captures](docs/mobile/m6/android-payments.jpg) |
| iPhone 17 Pro simulator, iOS 26.5 | The same live journey passed with a ₹780 slot. The savings strip and bill showed the ₹420 discount from the frozen ₹1,200 original price. Reviewed four native captures. [iPhone captures](docs/mobile/m6/ios-payments.jpg) |

The first simulator runs exposed a reservation cleanup callback that left the app waiting after PostgreSQL had created a hold. A compact layout check also found a clipped wordmark at larger system text sizes. The fixes passed the Flutter suite and both simulator reruns. Verification used isolated loopback PostgreSQL, Redis and the local test gateway. [Screenshot gallery](docs/mobile/m6/README.md)

## M7 bookings, favourites and account · 4 December 2026

Verified the M0–M6 records and inspected the customer workspace, booking, payment, waitlist and notification implementation at baseline `5f78941`. The app adds segmented booking history and detail actions, account-backed favourites, editable Slot Alerts with live matching deals, a native inbox, and profile, location, appearance and delivery settings. Customer reads share the existing Next.js application, database and worker. [API contract](MOBILE_API_CONTRACT.md)

| Check | Actual result |
| --- | --- |
| Web production build and static checks | Next.js production build, ESLint, TypeScript and Prettier checks on changed TypeScript files passed. |
| Backend regression | All 42 Vitest tests passed across eight files. |
| Browser and API regression | All 49 Playwright tests passed. New tests cover customer and admin scope, history pagination and expiry, favourites persistence, profile updates, atomic alert edits and matching, unread count, read-all and simulated channel preferences. |
| Flutter formatting, analysis and tests | All 59 Dart files passed formatting, the analyzer reported no issues, and all 37 Flutter tests passed. The additions cover optimistic favourite updates and rollback, as well as validation of native inbox destinations. |
| Android 15 emulator | Passed the native journey through booking, ticket display, cancellation and simulated refund, favourite removal, profile and theme changes, creating and editing a Slot Alert, opening a match from the inbox, marking the inbox read and signing out. Reviewed seven captures. [Android captures](docs/mobile/m7/android-customer.jpg) |
| iPhone 17 Pro simulator, iOS 26.5 | Passed the same end-to-end journey, including venue search in the alert form, preference changes, deleting the alert and sign-out. Reviewed seven captures. [iPhone captures](docs/mobile/m7/ios-customer.jpg) |

The first simulator run exposed a Flutter ink-rendering assertion in the new account surfaces. The shared surface now uses a clipped Material. The test runner scrolls to off-screen controls and waits for transient feedback before sign-out. The iPhone rerun used manual locality selection with the simulator’s pending location prompt cleared. Browser, API and device verification used isolated loopback PostgreSQL, Redis and the local simulation worker. [Screenshot gallery](docs/mobile/m7/README.md)

## M8 real-time updates and notifications · 4 December 2026

Verified the M0–M7 records at baseline `a9277b2` and inspected the existing Next.js route, PostgreSQL listener, outbox worker and mobile venue listener. The native application shares a public marketplace subscription and opens a separate personal subscription for the signed-in customer. Reconnects reload the affected REST views. Availability, booking status, the inbox and the unread badge use those authoritative reads. Optional in-app banners link to the inbox. Registered native links open venues, booking details, booking history and notifications. [API contract](MOBILE_API_CONTRACT.md)

| Check | Actual result |
| --- | --- |
| Web production build and static checks | Next.js production build, ESLint and TypeScript checks passed. |
| Backend regression | All 42 Vitest tests passed across eight files. |
| Browser and API regression | All 49 Playwright tests passed, including live availability, deal changes, reconnect recovery, recipient delivery, private stream access and reservation contention. |
| Flutter formatting, analysis and tests | All 65 Dart files passed formatting. The analyzer reported no issues and all 44 tests passed. The new cases cover cold-link onboarding, destination validation, stream cookie scope, retry hints, clean disconnect, private access loss and foreground banner deduplication. |
| Android 15 emulator | Passed the native journey. A second customer held the selected slot, the test proxy disconnected the stream, and the app reloaded the released slot and its quote after reconnecting. Verified live booking confirmation, the notification banner and inbox link, and refund reconciliation after the app returned to the foreground. Reviewed seven captures. [Android captures](docs/mobile/m8/android-live.jpg) |
| iPhone 17 Pro simulator, iOS 26.5 | Passed the native journey for live slot changes, booking confirmation, the banner and inbox link, and refund reconciliation after foregrounding. Reviewed six captures. [iPhone captures](docs/mobile/m8/ios-live.jpg) |
| Installed app link smoke check | A cold Android launch through `slotswap://open/notifications` opened the inbox. On iPhone the OS resolved the registered scheme to SlotSwap and showed its confirmation prompt. The iPhone integration journey exercised link routing through Flutter's route information provider. |

The first Android run exposed a byte-stream type mismatch. The client now converts Dio chunks to a stream type the UTF-8 decoder accepts. The initial iPhone runs reached the receipt or encountered a consumed fixture slot. The final rerun used freshly seeded inventory and exercised the Flutter platform lifecycle channel. Verification used the existing backend with isolated loopback PostgreSQL, Redis and simulated delivery. Foreground banners are opt-in and the verified notification scope is in-app. [Screenshot gallery](docs/mobile/m8/README.md)

## M9 animations and performance · 4 December 2026

Verified M0–M8 at baseline `26fb56f`. The Flutter app now uses shared motion settings for selection, sheets, price updates, loading, checkout and confirmation. Reduced motion keeps the same controls and displays their final states immediately. Home categories are built lazily, image decode sizes follow the viewport, and the hold timer updates only its label and pay control. The existing Next.js API and worker continue to own bookings and payment results.

| Check | Actual result |
| --- | --- |
| Android 15 profile comparison | Three preview booking passes per build. Baseline sampled 809 frames and M9 sampled 812. The 95th-percentile raster time fell from 18.27 ms to 17.33 ms. Frames over the 16.67 ms raster budget fell from 311 to 144. The decoded cache rose from 11.88 MiB to 13.40 MiB, and the longest total frame span increased from 137.91 ms to 164.25 ms. [Profile results](docs/mobile/m9/README.md) |
| Flutter DevTools Performance | Connected to the Pixel 6 profile build and exercised Explore through payment and confirmation. DevTools flagged raster jank in the selected slow frame with 21.7 ms of raster work and 0.1 ms of UI work. [Frame analysis](docs/mobile/m9/android-devtools.jpg) |
| iPhone 17 Pro visual review | The preview journey passed with default and reduced motion. Reviewed six rendered screens covering slot selection, checkout, and confirmation. [iPhone captures](docs/mobile/m9/ios-motion.jpg) |
| iPhone 17 Pro and Pixel 6 native checkout | Both reduced-motion journeys passed against the isolated local backend. Verified reservation, UPI and card selection, the simulated charge, receipt, server-issued check-in QR and reopening the ticket. Reviewed four screenshots on each platform. [Checkout captures](docs/mobile/m9/README.md#simulator-captures) |
| Flutter static checks and tests | Formatting passed across 69 Dart files. Analysis passed. All 50 Flutter tests passed, including image decode tiers, motion and haptics, the reduced-motion iOS back swipe, payment method changes and disabling Pay at hold expiry. |
| Backend and browser regression | All 42 Vitest tests and 49 Playwright checks passed against isolated PostgreSQL and Redis with local payment simulation. The Next.js production build, ESLint and TypeScript checks passed. |

The initial iPhone checkout run caught a layout exception when switching to Cards under reduced motion. The payment panel now skips its resize animation entirely in that mode. A widget regression test and both native checkout reruns passed.

## Search, dark mode and mobile motion upgrade · 4 December 2026

Multi-word search now matches across catalogue fields in any order. Explore suggests names from the current catalogue, including one-letter corrections. Home, marketplace and checkout use the updated dark palette, original ticket artwork and shared motion settings. The existing booking and simulated-payment APIs supply the prices and confirmation states.

Flutter analysis reported no issues and all 52 Flutter tests passed, including multi-word discovery and typo suggestions. All 42 backend tests and all 10 marketplace Playwright checks passed. The web production build and TypeScript checks passed. [Motion specifications and visual verification](MOBILE_MOTION_DESIGN.md)

The two native customer API tests also passed, including the authenticated booking timeline. Reviewed the rendered iPhone and Android screens and saved three recordings. Both native simulated checkout outcomes passed. The final Android profile measured 325 of 335 raster frames over 16.67 ms, so the 60 fps performance target remains open. [Screenshots, recordings and frame measurements](MOBILE_MOTION_DESIGN.md)

## Campaign redesign and two-step checkout · 4 December 2026

Added the campaign masthead and pinned search, a dedicated search route with clearable local history, a redesigned light and dark palette, new launcher art, original navigation icons, and distinct review and payment screens. Booking, expiry, settlement, history, and check-in still use the server's existing contracts.

Flutter passed all 56 tests. The backend passed 42 Vitest and 50 Playwright tests. Native journeys verified successful and declined simulated payments on Pixel and a pending payment that settled on iPhone. Reviewed the rendered Pixel screens in both themes and recorded the discovery flow. The Pixel emulator still exceeded the 60 fps frame budget. [Mobile redesign QA](MOBILE_UI_QA_REPORT.md)

## Swipe-to-pay UPI checkout · 5 December 2026

The Flutter payment screen now offers five simulated UPI choices, light and dark amount summaries, expandable bill details and a sticky swipe control. A short drag returns the thumb to its starting position. Crossing 85% of its travel submits once. The confirmation button offers the same action without dragging. The live flow uses the existing reservation deadline, frozen bill and payment status. Confirmed bookings retain the server reference and show the check-in QR on request.

| Check | Actual result |
| --- | --- |
| Flutter formatting and analysis | All 75 Dart files in `lib`, `test` and `integration_test` passed formatting. The analyzer reported no issues. |
| Flutter tests | All 58 passed. Checkout tests cover Google Pay and PhonePe selection, short and completed drags, repeated drag events, confirmation without swiping, expiry while the confirmation dialog is open, reduced motion, and reconciling after a lost connection. |
| Backend regression | All 42 Vitest tests and all seven targeted Playwright tests passed. The API runs covered frozen prices, pending and failed payment, cancellation, expiry, ticket redemption and concurrent reservations. |
| Pixel 6 · light mode | The swipe submitted a simulated PhonePe payment, displayed the verified receipt, and opened and reopened the server-issued QR. Reviewed the screenshots and recording. [Light screenshots](docs/mobile-payments/pixel-light.jpg) · [Swipe and confirmation recording](docs/mobile-payments/pixel-swipe.mp4) |
| Pixel 6 · dark mode | The confirmation alternative submitted a simulated payment, displayed the pending state, and opened the verified receipt and QR after server reconciliation. Reviewed the screenshots. [Dark screenshots](docs/mobile-payments/pixel-dark.jpg) |
| Pixel 6 · processing and decline | A loopback test proxy delayed the response so the real in-flight loader could be inspected. The simulator returned a decline and the app offered rebooking. [Processing and decline screenshots](docs/mobile-payments/pixel-processing-decline.jpg) |

The payment app choices use neutral icons. Tests used the isolated local simulator and fictional accounts. Redeemable QR content was excluded from the saved screenshots and recording. The standalone debug build was installed and left open at the fictional Clayline Tennis Club checkout. [Pixel preview](docs/mobile-payments/pixel-preview.jpg)

## Frosted navigation and test payment loader · 5 December 2026

The bottom bar now uses a frosted capsule and a sliding selection highlight. The swipe control uses a green track with animated forward chevrons. Sample checkout and server-backed test checkout display the processing screen for at least three seconds. The server request starts immediately and its result still determines the booking outcome. The temporary presentation minimum is set by `testPaymentLoaderDuration` in the Flutter payment result component.

Flutter analysis and all 58 widget and unit tests passed. The timer tests verify that the sample receipt stays hidden until three seconds and that the live checkout loader remains visible when a test request fails early. On the Pixel 6, reviewed the navigation in both themes and swiped through the sample checkout to the animated loader and receipt. [Navigation screenshots](docs/mobile-payments/pixel-glass-navigation.jpg) · [Payment screenshots](docs/mobile-payments/pixel-green-payment.jpg) · [Pixel recording](docs/mobile-payments/pixel-green-loader.mp4)

## Payment provider logos and directional tab transitions · 5 December 2026

The simulated checkout footer uses the reference green (`#189E6B`), a white swipe thumb with two animated chevrons, and the booking total. The selected provider appears beside **Pay using**. **Change** opens the available methods. Tapping the slider label opens an accessible confirmation dialog. The minimum test processing time is three seconds.

The app bundles the Google Pay, PhonePe, Paytm, BHIM and UPI marks locally. Generic simulated cards, wallets, banking and online payments use their method icons. Artwork sources are [FinAssets](https://www.finassets.fyi/) and [Wikimedia Commons](https://commons.wikimedia.org/wiki/File:UPI-Logo-vector.svg).

The glass highlight and tab pages travel together over 420 ms. The router preserves each tab’s navigation stack. Reduced motion switches immediately. A regression test checks intermediate positions, a second tap during travel and final alignment.

Flutter 3.50.1 analysis reported no issues, all 59 Flutter tests passed, and the debug APK built successfully. On the Pixel 6 API 35 emulator, the sample checkout showed each UPI logo and the ₹899 slider. Changing from Google Pay to PhonePe and back updated the footer. The glass transition recording covers Home, Account and Explore. [Payment screenshot](docs/mobile-payments/pixel-provider-checkout.jpg) · [Pixel tab recording](docs/mobile-payments/pixel-glass-tabs.mp4)

## Light theme and booking pass · 5 December 2026

The mobile theme uses cobalt actions, paper surfaces and ink text, with a periwinkle accent in dark mode. The launch screens, app icons, onboarding, Home masthead and checkout use the updated colours. The payment slider retains its green. Preview and live booking receipts share a venue pass with an appointment strip and a separate QR area. Its 320 ms Flutter transition moves and enlarges the same code. Reduced motion shows the destination immediately. [Motion layout reference](https://motion.dev/docs/react-layout-animations)

Flutter analysis passed and all 60 tests passed. The preview journey covered QR expansion and return at six sizes. A live-screen widget test verified that the issued code stays concealed until requested and disappears after a refreshed receipt reports redemption. The Android debug build was installed on the Pixel 6 API 35 emulator. Both captured sample QR sizes decoded to the expected demo text using Apple Vision. [Actual Pixel captures](docs/mobile-payments/pixel-booking-pass.jpg)

## Account, icons and interaction design · 5 December 2026

Designed the cobalt Account screen and its illustrated shortcut family before implementing it in Flutter. Home categories respond to presses, saved hearts animate on selection, and the glass tab indicator uses two-tone icons. The Account shortcuts open bookings, saved venues and context-specific nearby openings or alerts. Appearance previews all three theme choices. [Design board and component study](docs/mobile-account/README.md)

Flutter analysis reported no issues and the debug APK built successfully. All 61 Flutter tests passed, including a new test that saves a venue, finds it through the Account collection, removes it and returns to Explore. Visual checks on the Pixel 6 API 35 emulator covered the guest preview in light and dark, the Appearance sheet and the empty saved collection. [Pixel screens](docs/mobile-account/pixel-account.jpg) · [Appearance and Saved venues](docs/mobile-account/pixel-details.jpg)

## Recorded Home and Profile motion · 5 December 2026

Reviewed the supplied 62.53-second recording by presentation timestamp, compared consecutive decoded frames and examined the campaign, profile and appearance sequences. Home now uses a layered campaign carousel. Profile pins its identity and booking strip on standard handset sizes. Appearance keeps selection local until Save preference, then applies the setting behind a sun or moon and reveals the current screen through a widening circle.

All 63 Flutter tests passed. New tests cover dismissing a draft and saving with normal or reduced motion. Flutter analysis reported no issues and the Android debug APK built. On the Pixel 6 API 35 emulator, the guest preview showed the moving Home campaigns, the Account view, the selection sheet and both theme changes. [Frame notes, Pixel recording and stills](docs/mobile-account/reference-motion/README.md)

## Checkout discount celebration · 5 December 2026

The discounted booking review follows the voucher sequence at 14.7–17 seconds in the supplied reference. A centred offer card shows the quoted saving over a dimmed checkout. The confetti pieces are 50% larger and the ribbons are wider. The staggered burst finishes three seconds after the automatic card dismissal. Each piece accelerates downward and exits below the checkout at full opacity. Tapping Got it dismisses the card while the particles finish their flights. Both preview and live checkout use their existing price breakdown. Returning from payment methods keeps the celebration dismissed. Reduced motion uses the persistent savings banner.

On 6 December, all 65 Flutter tests passed and Flutter analysis reported no issues. Frame inspection on the Pixel 6 emulator showed the last pieces crossing the bottom edge after the card closed. [Pixel recording of the ₹601 preview discount](docs/mobile-payments/pixel-discount-celebration.mp4)

## Booking history and expandable ticket · 6 December 2026

Preview and customer bookings now use compact history cards and an expandable ticket. The folded ticket shows the venue, appointment, resource, booking reference and total. Opening it moves the QR to the centre, dims the backdrop and reveals help and bill details. Eligible live bookings retain explicit QR disclosure and server-driven cancellation and check-in states. Sharing sends an appointment summary through the platform share sheet.

All 65 Flutter tests passed, static analysis reported no issues and the Android debug APK built. The preview journey exercised ticket expansion and collapse at six viewport sizes. A widget test checked disclosure and redemption with a simulated API. The Pixel 6 emulator ran the sample booking journey. [Pixel screenshots](docs/mobile-payments/pixel-booking-ticket.jpg) · [Pixel recording](docs/mobile-payments/pixel-booking-ticket.mp4)

## Server-backed mobile app · 6 December 2026

Home, Explore, saved venues, checkout and booking history use the SlotSwap API. The sample roster, checkout and receipt routes were removed. Sign in to retrieve bookings and reveal an eligible server-issued check-in QR. Local payment simulation remains available for database-backed reservations.

All 53 Flutter tests passed, Dart analysis found no issues and the Android debug APK built. The Pixel 6 emulator showed the Bookings sign-in gate and a healthy connection to PostgreSQL, Redis and live updates. Web type checking passed. The existing development administrator signed in and opened the admin workspace. The administrator grant command was verified against an isolated database for promotion, repeated invocation and session revocation. [Web and admin setup](README.md) · [Mobile setup](apps/mobile/README.md)

## Mobile WhatsApp sign-in · 6 December 2026

Flutter offers WhatsApp code sign-in alongside email. The server normalizes the account identity around a verified phone number and uses the existing SlotSwap session cookie. The first completed phone verification creates a separate customer account. Redis enforces code expiry, resend limits, and atomic single use.

All 54 Flutter tests passed, Dart analysis found no issues, and web lint and type checking passed. Isolated PostgreSQL and Redis checks with a stubbed Meta response covered template payloads, valid sessions, returning accounts, code replay, expiry and attempt limits. The local migration applied and web email sign-in was verified after restart. The Android APK built and the Pixel 6 opened the new mobile number screen from Account. Live WhatsApp delivery requires a fresh access token, an approved template and a test recipient. [Setup](apps/mobile/README.md#whatsapp-sign-in)

## Twilio Verify SMS sign-in · 6 December 2026

Flutter now requests SMS codes through Twilio Verify. Twilio creates and verifies the code. Redis limits resends and consumes the approved challenge once. Returning users keep their phone-linked account and booking history.

All 54 Flutter tests passed, Dart analysis found no issues, and web lint and type checking passed. The isolated backend test used a stubbed Twilio API to confirm SMS requests, invalid and expired codes, resend limits, replay protection, and new and returning sessions. Web email sign-in returned HTTP 200. The Android debug APK built and the Pixel 6 displayed the Send SMS code action. Live delivery requires the Twilio credentials, a Verify service, and a trial-eligible recipient. [Setup](apps/mobile/README.md#sms-sign-in-with-twilio-verify)

## Message Central Verify Now SMS sign-in · 6 December 2026

The SMS sign-in path now uses the Message Central India API for Indian mobile numbers. The server requests a six-digit SMS, validates the provider's verification ID against the same number, and consumes the approved challenge to establish the existing SlotSwap session.

All 54 Flutter tests passed. Dart analysis, web type checking and web lint passed. Stubbed provider tests exercised token reuse, the India SMS request, wrong and expired codes, resend limits, replay protection, and new and returning accounts. A local HTTP check rejected a non-Indian number, returned a configuration error for missing credentials, and confirmed web email sign-in still works. The Android debug APK built and the Pixel 6 displayed the Indian mobile number form. Testing used no SMS credits. [Setup](apps/mobile/README.md#sms-sign-in-with-message-central)

The Message Central dashboard token can now be configured directly using `MESSAGE_CENTRAL_AUTH_TOKEN` and `MESSAGE_CENTRAL_CUSTOMER_ID`. The server reports an explicit configuration error when the customer ID is missing or neither credential is configured. Verified the missing-credentials response from the local server and exercised both dashboard token and password paths with stubbed provider responses. All 54 Flutter tests, Dart analysis, web lint, and type checking passed. No SMS credits were used.

## Selectable phone sign-in providers

`PHONE_AUTH_PROVIDER` selects Message Central or Firebase. The local default is Message Central. On Firebase, Flutter obtains a phone ID token and the server verifies its signature, project, phone number and sign-in time before issuing the existing SlotSwap session. The first successful exchange consumes the Firebase sign-in challenge.

All 54 Flutter tests passed. Dart analysis, web lint and type checking passed. A locally signed Firebase token test covered provider selection, valid sessions, mismatched project or phone, stale authentication, admin denial and replay. The Message Central stubbed sign-in test also passed. FlutterFire registered Android and iOS in rental-service-d17ae. The Android debug SHA-1 and SHA-256 fingerprints are registered. The iOS reCAPTCHA URL scheme is configured. The Android debug APK was rebuilt with project configuration, installed on the Pixel 6, and opened to phone sign-in. Firebase live SMS and physical iOS APNs verification are pending. [Provider setup](apps/mobile/README.md#choose-a-phone-sign-in-provider)

The Pixel logged Firebase error 17006 because the project’s SMS region allowlist was empty. The Firebase Identity Toolkit API now confirms India (`IN`) is allowed for `rental-service-d17ae`. Cloud Billing reported that billing is disabled, so real Firebase SMS remains unavailable. No test SMS was sent.

## Booking offers
Slot selection opens a provisional cart. The customer can enter, select or remove an offer and review the calculated bill before holding the appointment. The reservation ID feeds the existing payment and ticket screens. See PROMOTION_TEST_REPORT.md for the recorded verification scope.

On 7 December 2026, Flutter analysis reported no issues and all 62 widget and unit tests passed. On a Pixel 6 API 35 emulator, separate light and dark runs reviewed a ₹1,500 sports appointment, applied SLOT20, reserved for ₹1,350, and completed simulated swipe payment and ticket confirmation. Four captured offer screens were inspected. The mobile app uses the existing payment screen and backend session. This run did not install a build on a physical phone or verify iOS. [Screenshots and test evidence](PROMOTION_TEST_REPORT.md)
