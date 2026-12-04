# SlotSwap mobile status

| Phase | Status |
| --- | --- |
| M0 — Repository and API audit | COMPLETED |
| M1 — Design system and native preview | AWAITING_DESIGN_APPROVAL |
| M2–M11 | NOT_STARTED |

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

M1 still awaits visual approval. M2 is the next implementation phase after approval.

## M1 preview baseline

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

Reviewed the simulator captures after correcting header overflows surfaced by the responsive tests. The [design review](docs/mobile/m1/README.md) contains the screenshots and a 16-second recording from Home through the sample confirmation.

The next phase is M2 after visual approval. Live data, account sessions and redeemable tickets are later milestones. Approved layouts can then be used as the basis for golden tests.
