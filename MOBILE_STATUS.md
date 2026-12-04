# SlotSwap mobile status

| Phase | Status |
| --- | --- |
| M0 — Repository and API audit | COMPLETED |
| M1 — Design system and native preview | AWAITING_DESIGN_APPROVAL |
| M2–M11 | NOT_STARTED |

M0 reviewed the web roadmap and existing Next.js routes, then documented the mobile [API contract](MOBILE_API_CONTRACT.md), [design system](MOBILE_DESIGN_SYSTEM.md), [screen specification](MOBILE_SCREEN_SPEC.md) and [implementation plan](MOBILE_PLAN.md). The configured Android and iOS toolchains passed `flutter doctor -v` with Flutter 3.50.1 and Dart 3.14.0.

M1 adds the Flutter application, bundled assets, platform projects, and automated preview checks under [apps/mobile](apps/mobile/README.md). The six priority screens are Home, Explore, Venue, Slot selection, Checkout and Confirmation. The supporting preview includes three onboarding pages, a Bookings placeholder, Account, a neighbourhood sheet and a filter sheet. The root README now links to the mobile setup.

The preview uses fictional local fixtures, simulated payment actions and a clearly labelled sample scan area. No API, database schema, Redis, authentication or payment integration was changed.

## Verification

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
