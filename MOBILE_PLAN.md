# SlotSwap mobile plan

| Phase | Deliverable and proof |
| --- | --- |
| M0 | Verify the repository, web and worker boundaries, PostgreSQL/Redis behavior, API compatibility and native toolchains. Record client work and backend gaps in the API audit and log the baseline checks in mobile status. |
| M1 | Implement the Flutter visual prototype and six priority screens. Capture and inspect simulator screenshots, then request visual approval. |
| M2 | Add Riverpod, GoRouter, Dio, secure storage, versioned response parsing, app errors and stateful tab navigation. |
| M3 | Implement splash, onboarding persistence, authentication/session handling, and manual or permission-based location. |
| M4 | Connect home and Explore to public discovery, pagination and category data. |
| M5 | Connect venue and slot screens to bounded public reads and document availability semantics. |
| M6 | Integrate reserve, simulated checkout, settlement and server-issued QR tickets. |
| M7 | Connect history, saved venues, Slot Alerts, inbox and profile. |
| M8 | Subscribe to SSE and test reconnects, deep links and optional local notifications. |
| M9 | Profile the booking path, confirm reduced motion, and tune lists, photos and transitions with measured evidence. |
| M10 | Verify customer journey, web/mobile contention, expiry, connectivity, role boundaries, layouts and regression suites. |
| M11 | Deliver verified APK when tooling allows, iOS setup, API notes, screenshots and the demo guide. |

Expand past M1 only after the user approves the captured design. The website continues to serve business owners, administrators and desktop customers.

## M0 handoff

- Use the existing Next.js API and Better Auth session model as the mobile integration boundary. Keep the PostgreSQL schema, Redis booking lease, payment simulator and BullMQ worker under their existing ownership. [Architecture](ARCHITECTURE.md) · [Web decisions](DECISIONS.md)
- Build the client foundation against the current route contracts. The live feature phases add bounded venue availability and customer reads as needed. The compatibility table identifies current access rules, payloads, errors and gaps. [Mobile API audit](MOBILE_API_CONTRACT.md)
- Use Flutter 3.50.1 stable and Dart 3.14.0 for the checked-in preview. The M1 design evidence complements the audit. [Native setup](apps/mobile/README.md) · [Design system](MOBILE_DESIGN_SYSTEM.md) · [Screen specification](MOBILE_SCREEN_SPEC.md) · [Verification record](MOBILE_STATUS.md)
