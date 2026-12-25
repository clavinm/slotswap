# Booking and promotion verification

Run date: 7 December 2026. Database and HTTP tests used local PostgreSQL `slotswap_test`, local Redis, fictional customers and the existing local payment simulator. The four promotion migrations also applied to local development PostgreSQL. The scoped development fixture populated nine campaigns without replacing existing bookings or openings.

| Check | Observed result |
| --- | --- |
| Backend and worker suite | 58 tests passed across 9 files, including 15 promotion tests |
| Chrome browser and HTTP suite | 52 tests passed in 1.8 minutes, including campaign management, frozen coupon history, tenant access, payment, responsive layouts and competing reservations |
| Project checks | Web ESLint, TypeScript checks, optimized Next.js build, Prisma schema validation and git diff whitespace check passed |
| Local application | Signed in through the local development server with a fixture admin. The protected promotions endpoint returned HTTP 200 and nine campaigns. The restarted development worker reported a fresh heartbeat |
| Cross-slot allowance contention | 100 concurrent eligible attempts on 100 distinct slots. Exactly 10 holds committed, 90 attempts were rejected, 10 ledger rows held 50,000 paise in total |
| Reconciliation | Repeated worker reconciliation repaired a stale unpaid allowance exactly once and reopened an exhausted campaign after capacity returned |
| Flutter static analysis and widgets | No analyzer issues. All 62 tests passed |
| Pixel 6 API 35 | Full native booking journey passed separately in light and dark mode against the local HTTP server and PostgreSQL |
| Database migration | All four migrations applied locally, including immutable snapshots, multiple campaign targets and zero-payable cancellation reversals |

## Scenarios exercised

- Lowercase entry, caps, integer rounding, original or remaining percentage bases, minimum spend, automatic stacking, exclusive groups and a stable recommendation.
- Unassigned private codes, customer assignments, campaign/group/global restrictions, temporary expiry, merchant scope, aliases, usage groups, first bookings, daily/weekly/monthly limits and sponsor-specific budget exhaustion.
- Changing slot, schedule or price, removing a code, expired consent, retrying reservation, verified duplicate callbacks, expiry versus payment, releases and configured cancellation restoration.
- Platform, merchant and split funding, fees and tax, full subsidy, refund reconciliation and one reversal after repeated cancellation. The database rejected a write to a finalized quote. Merchant cancellation honored the restoration policy captured before an operator edit, and appointment-cutoff cases produced the expected result on both sides of the cutoff.
- Promotion-associated conversion and funding reporting, scoped management and customer-facing checkout. The existing inventory contention suite covers two server processes and an expired Redis lease.
- Flutter manual entry, disabled duplicate submissions, actual updated payable, error feedback and fresh consent after expiry. Native runs applied SLOT20 to a ₹1,500 opening, showed the capped ₹150 discount and completed the existing payment and ticket journey at ₹1,350.

## Visual evidence

The archived [payment screen before this change](docs/mobile-payments/pixel-provider-checkout.jpg) records the earlier checkout design. Current Pixel screenshots show the bill and offer states before and after application. The discount, payable and reservation button agree in both themes.

| Theme | Before applying | After applying |
| --- | --- | --- |
| Light | [₹1,500 booking review](docs/promotions/light-00-booking-offers.png) | [₹1,350 applied state](docs/promotions/light-00-coupon-applied.png) |
| Dark | [₹1,500 booking review](docs/promotions/dark-00-booking-offers.png) | [₹1,350 applied state](docs/promotions/dark-00-coupon-applied.png) |

## Verification boundaries

The native runs used an Android emulator. Physical devices, iOS, external payment processors, production traffic levels and jurisdiction-specific tax treatment were outside this verification. The PostgreSQL driver emitted a deprecation warning about overlapping client queries during the passing integration suite. Plan a compatibility check before adopting pg 9.
