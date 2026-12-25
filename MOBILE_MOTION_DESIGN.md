# SlotSwap mobile design and motion

The Campaign redesign section describes the latest release. Earlier sections record the preceding motion upgrade and its measurements.

## Discovery and search

The Home header leads with the selected neighbourhood. Its ticket mark, search field and three category illustrations share the same shapes in light and dark mode. Venue photography fills the promotion carousel and opening cards. Sports, salon and gaming categories use original vector drawings. Other categories retain the existing catalogue imagery.

The light theme pairs Manrope with paper (#F7F7F5), ink (#171717) and orange (#FC601D). The dark theme uses a warm black canvas (#12100F), raised charcoal surfaces (#24201E), pale text and a lighter orange for small controls. Success uses green (#16865C). Account appearance settings support Light, Dark and System.

Home search opens Explore. Catalogue suggestions prioritize prefixes, then matches containing every typed word, then one-letter corrections for words of four or more letters. Selecting a suggestion runs that search. Recent submissions and up to 120 encountered catalogue terms are held in screen memory. The live API searches every available listing within the active filters, with each query word allowed to match a different venue, branch, locality, category, service or resource field. Explicit price, time, savings and distance sorts continue to apply.

## Motion

| Interaction | Behaviour |
| --- | --- |
| Launch | Two ticket halves converge, the bolt appears, then the wordmark and tagline fade in across 590 ms. Initialization can take the customer straight to their destination at any point. |
| Home and navigation | The location bar floats back into view on upward scroll. The refresh indicator assembles the ticket during the pull. The active tab changes icon and tint inside the inset navigation bar. Each branch keeps its navigation stack. |
| Search and filters | The pinned field, suggestions and current filters share the same query. Live typing waits 250 ms before issuing a request. Submitting sends the query immediately. |
| Selection and pricing | Button presses scale to 98% over 110 ms. Slot and category selection use brief platform feedback. Numerical quote changes animate over 160 ms. The selected time and resource remain visible in the expandable booking bar. |
| Payment | Submission starts one simulated transaction and displays the ticket mark and amount while the request is in flight. The backend response governs pending, failed, expired and confirmed states. A pending payment can be checked again. A released reservation can be booked again if inventory permits. |
| Receipt | A confirmed pass enters with a fade and a short upward movement. Expanding the QR interpolates its size and position together over 320 ms. The frozen amount, applicable discount and on-demand check-in QR remain available when reopening the ticket. |
| Accessibility | Reduced motion shows final states immediately and suppresses selection haptics. The iOS back gesture remains available. Static text identifies payment outcomes. |

The logo, category illustrations and motion use Flutter drawing and animation primitives. Venue photos and Manrope reuse the bundled assets and credits in the project design system. The ticket QR stays concealed in shared recordings and screenshots from real test reservations.

Expanded booking cards show the customer's recorded status changes with local appointment time-zone labels. The timeline comes from the authenticated booking history response. If an older server omits the events, the card still displays the booking reference and appointment times.

## Verification

- Flutter static analysis passed and all 52 Flutter tests passed. The suite covers reduced motion, small screens, price confirmation, payment controls, reordered search words, and typo suggestions.
- All 42 Vitest tests, 10 marketplace Playwright tests and two native customer API Playwright tests passed against isolated PostgreSQL and Redis. The web production build and TypeScript checks passed.
- The Android 15 emulator completed a real local reservation, selected a simulated card, paid ₹1,500, reopened its ticket and displayed its check-in QR. The simulator captured the default-hidden QR state for the gallery. [Android dark-mode screens](docs/mobile/upgrade/android-dark.jpg) and [discovery recording](docs/mobile/upgrade/android-discovery.mp4).
- The iPhone 17 Pro simulator exercised a ₹780 reservation with a simulated decline and reached the server-confirmed failure state. [Payment method and bill recording](docs/mobile/upgrade/ios-test-payment.mp4).
- The decline review exposed a receipt label that described the expired discount as savings. Savings on a receipt now require confirmed payment. The corrected Android decline journey passed. [Processing and declined reservation](docs/mobile/upgrade/payment-outcome.jpg) and [iPhone checkout](docs/mobile/upgrade/ios-payment.jpg).
- The iPhone preview journey passed through search, venue details, time selection, checkout, the sample ticket, booking history and tab navigation. Its launch capture holds the preferences read in the test harness so the artwork can be inspected. The production startup path has no corresponding delay. [Light and dark search](docs/mobile/upgrade/ios-search.jpg), [booking screens](docs/mobile/upgrade/ios-journey.jpg) and [screen recording](docs/mobile/upgrade/ios-booking-journey.mp4).

## Performance

The final Android 15 emulator profile repeated the preview booking journey three times after the other native builds finished. Flutter reported 335 frames. Median build time was 0.75 ms and 95th-percentile build time was 8.75 ms. Median raster time was 37.53 ms and 95th-percentile raster time was 71.29 ms. Raster time exceeded 16.67 ms on 325 frames, and build time exceeded it on eight. The decoded image cache contained nine entries using 12.82 MiB. The DevTools Performance view also showed repeated slow frames during the run. [DevTools frame chart](docs/mobile/upgrade/android-frame-chart.jpg).

An earlier run during simultaneous builds sampled 104 frames with a 639.21 ms 95th-percentile raster time. Host load and emulator rendering affect both samples. The 60 fps target remains unmet on this emulator. Physical-device and high-refresh performance remain unverified.

## Campaign redesign

The system launch uses the orange brand surface. Flutter assembles two fragments of the ticket, reveals the bolt, then fades in the wordmark and tagline over up to 980 ms. Startup routing advances as soon as preferences and session restoration finish. The Home placeholder moves vertically every 2.8 seconds while Home is active. The app stops the cycle in the background and uses a fixed accessible label. The pinned field shares its geometry with the search route as it opens. Home campaign pages swipe manually and use an expanding position indicator.

Booking review and payment options share the server hold and bill. The payment overlay shows a ring around the ticket until the server replies. Design changes use the existing state transitions and idempotency checks. The confirmed pass places the venue, appointment and resource above the QR. A failed payment keeps the current reservation status visible and offers a fresh booking when available. The QR stays available on demand through the existing authorization checks.

[Visual checks and performance results](MOBILE_UI_QA_REPORT.md)
