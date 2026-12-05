# SlotSwap mobile redesign QA

## Audit

The Pixel 6 opened the previous build at `d5989b5`. Home placed location, search and promotion in separate blocks. Search opened the Explore tab inside its existing stack. Payment methods, bill and consent shared one long page. Dark mode used olive and warm brown surfaces across core screens. [Pixel before](docs/mobile-redesign/before/pixel-home-light.jpg) · [Previous iPhone comparison](docs/mobile-redesign/before/previous-ios-search.jpg)

## Implementation

The orange campaign extends behind the status bar and collapses to a pinned search entry. The campaign headline and photograph sit side by side, with the image omitted at large text sizes to preserve reading space. The dedicated search route shares the existing catalogue engine and includes local search history with a clear action. The navigation bar uses original line icons on a full-width surface.

The checkout journey separates booking review from payment. The review shows the active hold, frozen bill and cancellation policy. Payment options use a visible selection check and retain the same hold while a customer goes back to review. Processing stays on screen while the server request is in flight. The confirmed receipt and check-in QR use the existing scoped backend reads.

The app uses Manrope and the repository's licensed venue photographs. The launcher ticket and Flutter category drawings are original. Category rendering uses catalogue names from the existing public endpoint. The program draws additional category illustrations only when the corresponding categories are present.

## Verification

The web production build, all 42 Vitest tests and all 50 Playwright tests passed against isolated PostgreSQL and Redis. The suites exercised reservation contention, expiry, scoped receipts, payment simulation and public discovery.

- The Android 15 Pixel preview integration journey passed through Home, dedicated search, category filtering, venue, time selection, checkout, payment options, sample confirmation, ticket, bookings and account. The capture harness holds startup long enough to show the Flutter artwork. [Light discovery](docs/mobile-redesign/after/light/pixel-discovery.jpg) · [Dark discovery](docs/mobile-redesign/after/dark/pixel-discovery.jpg) · [Light booking flow](docs/mobile-redesign/after/light/pixel-booking.jpg) · [Dark booking flow](docs/mobile-redesign/after/dark/pixel-booking.jpg) · [Discovery recording](docs/mobile-redesign/motion/pixel-discovery.mp4).
- Flutter analysis reported no issues. The 56 Flutter tests cover widths of 320, 360, 390, 412, 430 and 768 dp, search history, the long-category layout, checkout navigation, hold expiry and reduced motion.

## Performance

The Android 15 Pixel 6 emulator ran the preview booking journey three times in Flutter profile mode. Flutter recorded 820 frames. Median raster time was 16.17 ms and the 95th percentile was 18.20 ms. Raster time exceeded 16.67 ms on 256 frames, or 31.2%. The 95th-percentile build time was 3.19 ms and the 95th-percentile total frame span was 26.13 ms. The decoded image cache used 12.82 MiB. [DevTools Performance](docs/mobile-redesign/motion/pixel-profile.jpg).

The captured run still exceeded the 60 fps frame budget. Physical-device and high-refresh performance remain open.

## Live payments

The isolated server kept the reservation and final price authoritative. A Pixel dark-mode checkout charged ₹1,500 through the simulator and opened the server-issued QR. On iPhone, a ₹780 settlement stayed pending until the test confirmation arrived. The customer could reopen the verified ticket afterward. The separate Pixel decline run showed that the simulator released the reservation and offered rebooking. The galleries conceal redeemable QR tokens. [Pixel live checkout](docs/mobile-redesign/after/dark/pixel-live-success.jpg) · [iPhone processing, pending and success](docs/mobile-redesign/after/light/ios-payment-states.jpg) · [Pixel processing and decline](docs/mobile-redesign/after/dark/pixel-decline.jpg).

## Remaining checks

The carousel uses manual swiping and the brief's signature, sports and salon treatments. Gaming and festive gradients are available for future campaigns. The live catalogue determines the displayed categories. The demonstration uses fictional venue and receipt data. Native device testing used a Pixel emulator and an iPhone simulator. Physical-device performance and native screen-reader walkthroughs remain unverified.
