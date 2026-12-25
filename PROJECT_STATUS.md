# SlotSwap project status

**Current milestone:** The expanded Phase 11 redesign is complete. Phase 12 is next. Phase 6’s separate merchant-hosted Juspay verification remains pending.

## Phase 0 — Repository inspection and planning

Status: COMPLETED · Inspection date: 2026-12-03 (Asia/Kolkata)

Phase 0 is the first milestone. There are no prerequisite phases. Initial inspection found an empty directory, without Git metadata, source, reusable modules, tests, package manifests, lockfiles, installed project dependencies or any of the four requested planning files. The supplied master specification is the baseline.

| Environment inspected | Observed result |
| --- | --- |
| Host | macOS 27.2.1, arm64 |
| Git | 2.54.0 (Apple Git-157), author name and email configured |
| JavaScript tooling on PATH | Node v26.13.1, npm 11.20.0, pnpm 11.25.0 |
| Verification tooling | Python 3.9.6 |
| Local data tooling | docker, psql, pg_isready, postgres, redis-server and redis-cli unavailable on PATH. Compose could not be run. |

### Work delivered

Initialized a local Git repository on main. Preserved the master specification in [docs/SLOTSWAP_SPEC.md](docs/SLOTSWAP_SPEC.md). Created the [phase roadmap](PROJECT_PLAN.md), [architecture and core ER diagram](ARCHITECTURE.md), [decision log](DECISIONS.md), this report and .gitignore. The roadmap defines measurable acceptance checks for all 14 phases. The architecture covers multi-tenant access, exclusive resource scheduling, transaction ownership, idempotent settlement, durable expiry, scoped events and local operations.

Database changes: none. Phase 2 owns schema implementation, migrations and seed execution. No services provisioned or credentials generated.

### Verification

Inspection commands included pwd, ls -la, rg --files --hidden, git status --short --branch, uname -sm, sw_vers, tool version probes and checks for the four documents. The initial git status returned exit 128 because the directory had no Git metadata. Initialized it with git init -b main.

| Phase 0 check executed | Actual result |
| --- | --- |
| Python 3 file, heading and link assertions | 4/4 required documents nonempty, 14/14 phases numbered in source order with acceptance checks, 12/12 local links resolve. Exit 0. |
| cmp against the supplied attachment | Byte-for-byte match. Exit 0. |
| git check-ignore with four root/nested environment filenames and the example template | 5/5 expected outcomes. Local settings are ignored and the template is eligible for tracking. |
| git diff --cached --check and git fsck --full | Both exited 0. Initial integrity check reported an unborn branch before the checkpoint. |
| Application lint, typecheck, build, unit, integration, concurrency and browser tests | Not run. Application scaffolding begins in Phase 1. |

Reviewed the design against specification §§5–12, 17, 24–26, 29–33 and the milestone checklist. Local runtime dependencies and package versions still need validation when introduced. No Phase 0 blocker remains.

### Handoff at the end of Phase 0

Phases 1–13: NOT_STARTED. Next milestone is Phase 1. Bootstrap the npm web workspace, verify package/runtime compatibility and run lint, typecheck and build. No application test suite, manifest or build command existed during Phase 0. Before Phase 2 data integration tests, make local PostgreSQL and TCP Redis available, for example with Docker Compose. Phase 0 requires no manual setup.

## Phase 1 — Project foundation and design system

Status: COMPLETED · Verified 2026-12-03 (Asia/Kolkata)

**Prerequisite.** Read the four planning documents, inspected the clean main branch at b420a10 and compared the stored master specification with the supplied original. Rechecked the 14 numbered phase gates, document references and environment ignore rules. Git integrity check exited 0. Phase 0 met its gate.

**Implementation.** Added the npm workspace, exact package versions, lockfile, strict TypeScript configuration, Next.js App Router, Tailwind, ESLint and Prettier. The landing page provides a searchable category guide with keyboard-accessible dialogs and a labeled example slot. The customer, owner and admin previews share responsive navigation, theme switching, empty states and a route loading boundary. Shared button, input, card, dialog and skeleton components live in apps/web/src/components/ui. See apps/web/src/app for routes, tests/foundation.spec.ts for checks, and [README.md](README.md) for setup.

**Verification.** Exported the staged tree to an empty temporary directory with git checkout-index. Ran the following from that directory on macOS arm64 with Node 26.13.1 and npm 11.20.0.

| Command | Actual result |
| --- | --- |
| npm ci --no-fund | Exit 0. Installed 450 packages. npm reported 0 known vulnerabilities and an ESLint 9 deprecation notice. |
| npm run lint | Exit 0. ESLint accepted the web workspace with zero warnings. |
| npm run typecheck | Exit 0. Next route types generated. Both app and browser-test TypeScript projects passed. |
| npm run format:check | Exit 0. All matched files followed Prettier formatting. |
| npm run build | Exit 0. The landing page and all three workspace paths were prerendered. |
| PLAYWRIGHT_CHANNEL=chrome npm run test:e2e | 7 passed, 0 failed in 3.7 s against the local production build. |

**Test coverage.** Confirmed keyboard skip navigation, filter and reset, dialog focus containment, Escape dismissal and focus restoration. Verified system dark mode and persistence of an explicit override across navigation and reload. Tested mobile navigation and all workspace routes at 360, 768 and 1440 CSS pixels, local image loading and horizontal overflow. Rendered the route loading component with production styles in isolation and checked its accessible status and skeletons. An unknown workspace returned HTTP 404. Also inspected the rendered landing page and its accessibility tree in Chrome.

**Corrections.** Resolved the Barlow Condensed package through its static font family. Fixed the initial ESLint warning in the PostCSS export. The first browser run returned 3 passes and 4 failures: three viewport checks used an unsupported serialized matcher, and the isolated skeleton check lacked the app stylesheet. Corrected the test harness and reran all checks from clean sources.

**Limitations and setup.** The Next ESLint configuration includes React and accessibility plugins whose installed peer ranges support ESLint through major 9. Revisit the lint pin when those plugins support a maintained major. Browser coverage used Chrome. Database changes: none. The workspace previews contain no private records or privileged operations. No account, paid service, credentials or database setup is needed for Phase 1. Runtime choices and preview boundaries are recorded in [DECISIONS.md](DECISIONS.md).

**Next milestone.** Phases 2–13 are NOT_STARTED. Phase 2 adds local PostgreSQL and Redis connectivity, Prisma migrations, fictional seeds, authenticated sessions and tenant authorization.

## Phase 2 — Database and authentication

Status: COMPLETED · Verified 2026-12-03 (Asia/Kolkata)

**Prerequisites.** Started from clean checkpoint cdf6324. Read the four planning documents and relevant master specification sections. Verified Git integrity and the Phase 0 specification and roadmap against their checkpoint. Reinstalled dependencies and reran Phase 1 lint, formatting, strict typecheck, production build and Playwright before editing. All seven baseline tests passed.

**Implemented.** Added a database workspace, Prisma 7.10.1 schema, generated client setup, versioned PostgreSQL migration and atomic, repeatable fictional seed. The 28 application tables cover the specification's 27 models and Better Auth's verification table. Composite foreign keys enforce same-branch resources/services and same-slot deals. Additional SQL enforces non-overlapping time intervals, one active hold/booking per slot and monetary constraints. Seed keys use the actual appointment interval and resource. Repeating the seed preserves existing bookings.

Better Auth 1.7.29 implements customer registration, password hashing, sign-in, sign-out and database-validated sessions with seven-day expiry. The three workspaces require the current session and role. Owner business reads filter by membership in SQL. Development accounts use generated local credentials and cannot sign in to a production build. Auth writes require the configured origin and use Redis-backed request limits. Local settings, passwords and database files are excluded from Git.

**Important files.** See the [schema](packages/database/prisma/schema.prisma), [migration](packages/database/prisma/migrations/202612030001_initial/migration.sql), [seed](packages/database/seed.ts), [auth configuration](apps/web/src/server/auth.ts), [local setup guide](README.md), [integration tests](packages/database/tests/database.test.ts) and [browser/API tests](tests/auth.spec.ts). Runtime and tenancy decisions are recorded in [DECISIONS.md](DECISIONS.md).

### Verification

Ran the final suite from a clean export of the staged sources using Node 26.13.1, npm 11.20.0, native PostgreSQL 17.12, Redis 8.12.0 and Chrome. Development and test used separate local databases, Redis processes, ports and credentials.

| Check | Actual result |
| --- | --- |
| npm ci --no-fund; npm audit --audit-level=high | Clean install generated Prisma Client. Final audit reported 0 known vulnerabilities. |
| npm run db:migrate twice | Applied the initial migration to a new slotswap_test database. Second run reported no pending migrations. |
| npm run db:seed twice | Both exited 0. Seeded 20 businesses, 40 branches, 3 categories, 200 available future slots, 80 active future deals and 80 historical bookings. History included 40 completed, 20 cancelled and 20 expired bookings, plus 60 simulated payments and 20 simulated refunds. |
| npm test | 7 passed, 0 failed. Verified seed counts after reseeding, all three demo roles, password storage, Redis PING, membership uniqueness, foreign keys, cross-branch constraints, overlapping and adjacent intervals and active-booking uniqueness. |
| npm run lint; npm run format:check; npm run typecheck; npm run build | All exited 0. The three private workspaces and private API reads are dynamic server routes. |
| PLAYWRIGHT_CHANNEL=chrome npm run test:e2e | 10 passed, 0 failed in 5.9 s. Includes registration, invalid password, login, logout/revocation, expired session, role redirection, owner-only access and denial for another business, production demo-account rejection, origin checking, dependency health and Phase 1 UI regressions. |
| Native development smoke check | Started, stopped and restarted the local services. Migrated and seeded slotswap_dev twice. All three primary demo users signed in, loaded their role workspace and signed out through the development server. Both dependencies returned healthy. |
| Git checks | Staged whitespace check passed. Only the placeholder .env.example is tracked. Scanned staged source paths for generated local secret values without printing them. |

**Corrections during verification.** The first production browser run exposed a signup hook that expected an uncommitted user to be visible outside its transaction. Corrected the lookup and retained the production demo-account guard. Replaced the dynamic role segment with explicit protected routes so unknown workspaces return HTTP 404. Fixed native initdb password input, Next dev environment loading and an ESLint navigation warning. Pinned a patched transitive CLI dependency and reran migration and application checks.

**Operating state and limits.** Installed PostgreSQL and Redis through Homebrew for native local testing. The seeded local development services and web app are available at localhost:3000. Generated credentials are in the ignored .env file. Dedicated test services were stopped after verification. Docker Compose configuration is supplied; Docker was unavailable, so container startup was not exercised. Hosted Neon and Redis were not contacted. No paid services were enabled.

**Next milestone.** Phase 3 is NOT_STARTED. It adds business onboarding, approval, resource management and operating-calendar workflows using the tenant-aware foundation.

## Phase 3 — Business onboarding and resources

Status: COMPLETED · Verified 2026-12-03 (Asia/Kolkata)

### Prerequisite verification

Compared the stored specification with the supplied original byte-for-byte, confirmed all 14 roadmap phases and checked Git integrity and environment-file ignore rules. Rebuilt the Phase 2 checkpoint at `0c18b6d` from a clean export. Migration, seed, lint, formatting, typecheck and production build succeeded. All 7 database tests and all 10 existing browser/API tests passed before implementation.

### Business onboarding and owner controls

Customers can register a business and retain access to their personal bookings. Administrators can approve or reject pending registrations. Approved owners can create and edit branches, services and resources, set weekly hours and holidays, generate a day’s slots and block or reopen an interval. The owner desk reads the selected branch and day from PostgreSQL. Resource settings include category, capacity, image URLs, active status and an optional price override in paise.

Two migrations add resource catalog fields, supply the initial categories and support retiring superseded inventory. Retired rows preserve references from deals and bookings. Manual blocks still occupy the resource interval. A calendar change that conflicts with a held or booked slot rolls back. The [API guide](README.md), [architecture](ARCHITECTURE.md), [decisions](DECISIONS.md) and [Phase 3 tests](tests/business.spec.ts) document the implementation.

### Acceptance and test results

The final run installed the staged sources into an empty directory and used dedicated native local PostgreSQL and Redis services.

| Check | Actual result |
| --- | --- |
| Clean installation and dependency audit | `npm ci --no-fund` generated Prisma Client successfully. `npm audit --audit-level=high` reported 0 known vulnerabilities. |
| Migrations and seed | Applied both new migrations to the existing development and test databases. Both final test migration checks found 3 migrations and none pending. Seed exited 0. |
| Database integration suite | `npm test` passed 7/7. |
| Static checks and production build | Lint, formatting, strict typecheck and production build each exited 0. |
| Browser and API suite | `PLAYWRIGHT_CHANNEL=chrome npm run test:e2e` passed 12/12 in 5.8 seconds. |
| Onboarding and calendar | Registered, approved, added two branches, configured a service and resource, added opening hours and a holiday, generated two slots, blocked one, and confirmed the block survived regeneration and reload. The owner desk fit a 360-pixel viewport. |
| Generation and scheduling | Closed weekdays and holidays yielded zero slots. Concurrent generation requests inserted two and zero slots. Partial trailing intervals and overlapping intervals were skipped. The suite verified UTC conversion, rollback on held inventory, retirement after a duration change, regeneration and resource archival. |
| Tenant isolation | Cross-tenant branch, resource and slot edits returned 404. Database checks confirmed the targeted records retained their values. Replay after membership removal returned 404. Rejected and pending businesses could not manage inventory. |
| Development smoke test | Restarted the local web process to load the migrated Prisma client. The seeded owner signed in via Chrome, opened the slot calendar and service editor, and signed out. The health endpoint reported both local services healthy. |

**Corrections during verification.** Gave the category selector an accessible name. Isolated test session setup from the public signup quota and scoped the Phase 2 test fixture to an approved business with branches. Added coverage for revoked memberships on command retries. Restarted the development server after its cached Prisma client rejected the new slot field.

**Operating state.** The development app and seeded services are running at localhost:3000. Dedicated test services were stopped after verification. All application and data checks used local services. Hosted database credentials were not used and no paid services were activated.

**Next milestone.** Phase 4, booking engine and concurrency, is NOT_STARTED.

## Phase 4 — Booking engine and concurrency

Status: COMPLETED · Verified 2026-12-03 (Asia/Kolkata)

### Prerequisite checks

Started from the clean Phase 3 checkpoint `60ff26f`. Read the plan, status, architecture, decisions and master specification. Verified the stored specification against the supplied original, all 14 roadmap phases, Git integrity and the environment-file ignore rules. A clean export of Phase 3 passed installation, migration, seeding, lint, formatting, typechecking and production build. Its 7 database tests and 12 browser/API tests all passed.

### Implementation

Customers can reserve an appointment or active deal, see their frozen price and hold deadline, and cancel from their personal workspace. The authenticated API exposes reserve, read and cancel operations. A five-second Redis lease limits contention. PostgreSQL locks the slot, rechecks its availability, stores the booking and prevents a second active claim with a partial unique index. All changes to booking status pass through the transition rules. History, audit entries, outbox events and the idempotency receipt commit with the inventory change. Replay returns the original receipt. A private booking read returns current state.

Holds default to five minutes and end by appointment start. Cancellation or expiry releases eligible inventory exactly once. A confirmed booking with a settled payment moves to refund pending on eligible cancellation. The local expiry runner scans PostgreSQL on startup, sweeps every 15 seconds in watch mode and also supports a single pass. Abandoned holds can be reclaimed during reservation or reconciled on a due personal booking read.

See the [booking engine](packages/domain/bookings.ts), [transition rules](packages/domain/state.ts), [expiry runner](scripts/expire-bookings.ts), [API handler](apps/web/src/server/booking/http.ts), [database integration tests](packages/domain/tests/booking.test.ts), [contention tests](tests/contention.spec.ts) and [customer workflow test](tests/booking.spec.ts).

### Database changes and corrections

Added a database constraint requiring an expiry for both active temporary booking states. The first clean run of the near-start test revealed that the PostgreSQL adapter interpreted Asia/Kolkata wall time as UTC, shifting the database clock by 5 hours 30 minutes. Set pooled application connections to UTC. Added a transactional migration that recognizes previously shifted inventory using the UTC instant encoded in deterministic seed IDs, preserves those IDs and revalidates interval exclusion. Existing local development and test databases upgraded successfully. The upgraded test database passed all 19 integration/domain tests. Fresh UTC writes were also checked against numeric database epochs.

### Final verification

Exported staged source files to an empty directory and ran the full suite on a new native PostgreSQL cluster and Redis instance with generated local credentials.

| Check | Actual result |
| --- | --- |
| Clean install and audit | `npm ci --no-fund` succeeded. `npm audit --audit-level=high` reported 0 known vulnerabilities. |
| Migrations and seed | Applied all 5 migrations from scratch. A second migration run found none pending. Both seed invocations succeeded. |
| Database and domain suite | `npm test` passed 19/19. Covered valid and rejected transitions, five-minute and shorter holds, elapsed-time expiry, frozen prices and commission, cancellation policy, replay, safe lock release, rollback and recovery in a fresh Node process. |
| Static checks | Lint, formatting, strict typecheck and production build all exited 0. |
| Browser and API | `PLAYWRIGHT_CHANNEL=chrome npm run test:e2e` passed 16/16 in 7.6 seconds. Includes reservation and cancellation through the customer UI, receipt access restricted to the booking customer, and earlier phase regressions. |
| 100 customers, two production web processes | Each customer had a distinct authenticated session. One request returned HTTP 200, 99 returned HTTP 409, and the database contained one RESERVED booking, one HELD slot and one reserved event. |
| Expired Redis lease during the first transaction | Kept the first request waiting on its PostgreSQL row lock, expired its Redis lease, observed the second server acquire the successor lease, then released the row. The same 100-customer result held. |
| Interrupted Redis connection | Cut the second server’s TCP connection. The API returned HTTP 503, inventory remained available and the database contained zero bookings for the slot. The original request succeeded after reconnection. |
| Independent contention rerun | `npm run test:concurrency` passed all 3 scenarios again in 3.3 seconds. |
| Local development smoke | Seeded customer signed in, saw five reserve controls and signed out. Both dependencies reported healthy. Confirmed that the pooled session uses UTC and its timestamp matched the database epoch within two milliseconds. |

**Operating state.** The local development app and expiry runner are running. The isolated test services were stopped after verification. See the [setup and API guide](README.md) for the two local processes, optional booking settings and retry behavior. No paid services were activated. The UTC migration recognizes the seeded Phase 2/3 data used by this project. For an externally imported or unseeded legacy database, verify the original time-zone provenance before applying it.

**Next milestone.** Phase 5, marketplace and customer experience, is NOT_STARTED. Simulated checkout and refund settlement remain later milestones. BullMQ scheduling is planned for Phase 8.

## Phase 5 — Customer marketplace

Status: COMPLETED · Verification date 2026-12-03 (Asia/Kolkata)

### Prerequisite checks

Started from clean Phase 4 checkpoint `3b70418`. Read the plan, status, architecture, decisions and the master specification. Verified the original specification against the repository copy, all 14 plan gates, Git integrity and the ignore rules for both local environment files. Reinstalled, migrated, seeded and rebuilt the checkpoint against isolated native PostgreSQL and Redis. All 19 integration/domain tests and all 16 browser/API tests passed, including the two-process contention and Redis interruption cases.

### Customer experience

The landing page features an actual available sports deal when one exists. Its database-backed category guide links to filtered results. The marketplace searches businesses, branches, categories, services and resources. Customers can filter by price, discount, date and distance, sort four ways, and move between pages without losing their filters. Branch-local dates and current deal cutoffs apply before pagination. Unapproved businesses, archived catalog entries and unavailable slots are excluded.

An attributed Leaflet map uses the same result IDs as the list. Co-located offers share a marker with separate appointment links. A customer can choose a neighbourhood, enter coordinates or explicitly request approximate browser location. Business pages display the selected branch’s services, resource capacities, hours, closures, supplied photos, reviews, cancellation policy and available times. Guest sign-in resumes the selected appointment. Reservation uses the Phase 4 price and availability checks.

The personal workspace provides upcoming, past and cancelled booking views, paginated history, saved businesses, existing waitlist entries and notifications, and display-name settings. Saved businesses survive reloads and are scoped to the authenticated customer.

**Important files.** See the [search query](apps/web/src/server/marketplace/search.ts), [marketplace page](apps/web/src/app/marketplace/page.tsx), [listing page](apps/web/src/app/marketplace/[id]/page.tsx), [map](apps/web/src/features/marketplace/map.tsx), [customer account](apps/web/src/features/marketplace/account.tsx) and [acceptance tests](tests/marketplace.spec.ts). API and local setup details are in the [README](README.md).

**Database changes.** Phase 5 reuses the existing schema, including the unique user/business favourite constraint, booking history, inventory and active deal records. No new migration was required.

### Acceptance evidence

| Check | Observed result |
| --- | --- |
| Discovery and pagination | A 13-slot fixture returned 9 then 4 distinct results. The combined search, category, exact price, discount, local-date and radius filters selected the expected slot. Changing the centre excluded it. The expired offer fell back to the resource price. |
| Map parity and accessibility | Compared the full set of list IDs with marker IDs at a fixed 0.1 km radius. Checked attribution, popup links, manual coordinates, consented geolocation and the missing-tile fallback at a 360-pixel viewport. The development smoke test also rendered a live OpenStreetMap tile. |
| Listings, favourites and booking | Selected a concrete slot, saved the business, reloaded, reserved at the displayed price, cancelled and verified the recorded price in personal history. Confirmed that another customer could neither see nor remove the first customer’s favourite. Verified the account-name update and removal after reload. |
| Empty and failure states | Held inventory and suspended businesses were hidden. Invalid filter combinations returned HTTP 400. A separate web process with an unavailable database returned HTTP 503 with a sanitized message and showed a retry control. |
| Development smoke | Observed 200 available seeded openings. Checked all four sort orders, named-neighbourhood search, the desktop marketplace, mobile listing layout and the accessible filter controls in Chrome. |

**Corrections during verification.** Restored predictable keyboard focus when a category dialog gained a browse link. Scoped a test locator to the listing title where the fixture’s service and business had the same name. Normalized Better Auth’s throttling header to HTTP Retry-After so a guest returning to an appointment can retry once the shared test sign-in quota resets.

### Final verification

Ran the final staged sources from an empty temporary checkout against fresh local PostgreSQL and Redis instances.

| Command | Actual result |
| --- | --- |
| npm ci --no-fund and npm audit --audit-level=high | Clean install generated Prisma Client. The audit reported 0 known vulnerabilities. |
| npm run db:migrate twice and npm run db:seed twice | Applied all 5 migrations. The second migration run found none pending. Both seed runs succeeded. |
| npm test | 19/19 database and booking-domain tests passed. |
| npm run lint, npm run format:check, npm run typecheck and npm run build | All four commands exited 0. |
| PLAYWRIGHT_CHANNEL=chrome npm run test:e2e | 22/22 browser/API tests passed in 18.0 seconds, including guest sign-in returning to the selected listing. |
| npm run test:concurrency | Independently repeated all 3 contention and interruption cases in 3.4 seconds. Each 100-customer race produced one reservation and 99 conflicts. |

**Operating state and limits.** The development marketplace is available at [localhost:3000/marketplace](http://localhost:3000/marketplace). Street tiles and owner-hosted photos depend on their respective hosts. The map’s degraded state was exercised with tile requests blocked. The clean verification run stopped its isolated test services. Existing local infrastructure and public map tiles required no paid service activation. The seeded checkout requires no additional manual setup for this phase.

**Next milestone.** Phase 6, checkout and payment simulation, is NOT_STARTED.

## Phase 6 — Checkout and payment simulation

Status: IN_PROGRESS · Verified locally on 2026-12-03 (Asia/Kolkata)

### Prerequisite verification

Read the plan, prior status, architecture, decision log and master specification. Verified the original specification and the repository integrity checks. Rebuilt the Phase 5 checkpoint `2cb8b80` in an empty directory. The prior 19 Vitest and 22 Playwright tests passed, including authentication, tenant isolation, marketplace discovery and the two-process booking races. Lint, formatting, type checking and the production build passed.

### Implementation and decisions

Customers can open checkout from their booking history, inspect the saved price and hold countdown, accept the terms, pay, revisit a receipt, cancel an eligible booking and show a one-use QR ticket at the branch. The owner dashboard accepts a scanned or pasted ticket code from 30 minutes before the appointment until its end. Existing historical bookings retain their saved total.

The provider interface supports local simulation and Juspay HyperCheckout sandbox. The hosted flow creates a server-side session, verifies the merchant order after returns and authenticated webhooks, and checks the provider's full-refund status. The worker recovers pending work after interruption. Duplicate results share a merchant order, commission and ticket. An expired booking stays expired even if a late charge needs a refund.

The additive migration `202612030006_checkout` adds the original price snapshot, provider session and reconciliation fields, refund status, a unique checkout order per reservation and a due-work index. Core implementation is in [the payment domain](packages/domain/payments.ts), [gateway adapters](packages/domain/gateway.ts), [payment handlers](apps/web/src/server/payment/http.ts) and [checkout page](apps/web/src/app/checkout/[id]/page.tsx). Decisions and merchant setup are recorded in [DECISIONS.md](DECISIONS.md) and [README.md](README.md#juspay-hypercheckout-sandbox).

### Acceptance evidence

| Check | Observed result |
| --- | --- |
| Successful and duplicate payment | Concurrent callbacks confirmed one booking, booked its slot, sold its selected deal and created one commission and one QR digest. A retry returned the same order. Later catalogue changes did not alter the saved original or payable price. |
| Failure, pending and delayed payment | Failure released inventory. A pending charge required completion, and a scheduled delayed charge completed through a separate worker pass. Invalid amounts and mismatched providers were rejected. |
| Expiry and refunds | A callback racing an overdue hold produced a single refund and zero commissions. Replay preserved the next customer's hold. Concurrent refund reconciliation for a cancelled confirmed booking produced one refund for the frozen amount. |
| Juspay sandbox contract | A fixture transport exercised Session, Order Status and Refund requests, merchant authentication, trusted-link handling, lost-session recovery and duplicate delivery. A return claiming success with a pending provider order left the reservation pending. The webhook rejected a mismatched amount. A verified charge settled once across the return and webhook handlers. |
| Browser and tenant boundaries | Chrome reserved through the marketplace, paid, reopened the QR from history, redeemed it in the assigned owner's dashboard and displayed completion. Cross-account receipt access, an unrelated owner, a foreign origin, missing terms, an injected price and a repeated check-in were rejected. Checkout fit a 375 px viewport. |
| Existing development data | Applied the migration to the verified local development database. The health endpoint reported PostgreSQL and Redis healthy. A seeded customer signed in and opened a pre-existing completed booking with its payment reference. |

### Test results

The clean verification directory used a new local PostgreSQL database, Redis and generated test credentials. No merchant account was used in automation.

| Command | Actual result |
| --- | --- |
| `npm ci --no-fund` | Installed 684 packages, generated Prisma Client and reported 0 known vulnerabilities. |
| `npm run db:migrate` twice and `npm run db:seed` twice | Applied all six migrations. The second run found none pending. Both seed runs succeeded. |
| `npm run format:check`, `npm run lint`, `npm run typecheck`, `npm run build` | Passed. |
| `npm test` | 29/29 database, booking, payment and gateway tests passed. |
| `PLAYWRIGHT_CHANNEL=chrome npm run test:e2e` | 23/23 browser and HTTP tests passed, including checkout and both 100-customer contention runs. |
| `npm run bookings:expire` | The worker completed one pass and the test services shut down successfully. |

During verification, corrected a pre-existing database test that could choose a retired slot for its active-overlap assertion. Changed the private receipt browser test to check the rendered missing-page state and the scoped API's HTTP 404 separately because Next.js can stream that page with HTTP 200.

### Outstanding merchant verification

Local follow-up on 2026-12-03: the development web process started before the Phase 6 migration still held an older Prisma client. A demo reservation reproduced HTTP 503 with an unknown `originalPaise` argument despite both health checks passing. After restarting the server, the same reservation flow returned HTTP 200 and RESERVED. Releasing the test hold returned HTTP 200 and CANCELLED. Type checking and lint passed.

The merchant has confirmed they do not yet have a Juspay sandbox account. A hosted test payment, webhook delivery and merchant refund still require merchant credentials, a public HTTPS callback origin and a sandbox test instrument. Production processing is disabled. Phase 7, cancellation marketplace and dynamic pricing, is NOT_STARTED.

The local customer checkout now opens a payment sheet with demo UPI and card options. Outcome selection is available through the test API. After this update, all 29 Vitest tests, both checkout browser tests, type checking, formatting, lint and the production build passed. The browser tests exercised a local test payment through check-in and a redirect to an intercepted hosted-session fixture. Merchant-hosted verification remains outstanding.

The reference-based payment screen adds a booking thumbnail, applied savings, selectable demo UPI apps, card, wallet, net banking, online payment, bill details and a fixed payment button. It uses the stored reservation amount and discount. Verified a ₹519 test appointment with ₹120 savings through a ₹399 simulated PhonePe payment and matching receipt. The screen fit 360 px and 430 px phone viewports and a 1180 px desktop viewport. All 29 Vitest tests and 24 Playwright tests passed. After placing the terms beside the Pay button, rebuilt and reran both checkout browser tests and the three-width preview successfully.

## Phase 7 — Cancellation recovery and dynamic pricing

Status: COMPLETED · Verification recorded 2026-12-04 (Asia/Kolkata)

### Prerequisites

Read the plan, status, architecture, decisions and master specification. Compared the repository specification with the supplied original, verified all 14 roadmap phases, ran Git integrity checks and confirmed the local environment files are ignored. Preserved the existing checkout changes in checkpoint `537a94d`. A fresh copy of that starting tree passed 29/29 unit and integration tests and 24/24 browser tests, including booking contention and local checkout through check-in. The authenticated Juspay merchant test from Phase 6 still needs the merchant account. Phase 7 depends on the locally verified booking, payment and refund paths.

### Delivered and verified

| Acceptance criterion | Observed result |
| --- | --- |
| Confirmed cancellation and refund | Replayed and concurrent cancellations generated one refund and one replacement offer. A 75% policy refunded 14,996 paise on a 19,995-paise payment, and a late success replay preserved the financial result. A zero-refund policy produced no refund record. The sandbox adapter fixture verified a partial refund against the full order amount. |
| Recovery eligibility | Automatic publication required owner opt-in, an available appointment in the configured booking window and enough time before cutoff. Unpaid holds, disabled recovery and out-of-window cancellations produced no replacement. A booking past its snapshotted cancellation deadline stayed confirmed. |
| Owner and marketplace flow | An owner saved new thresholds, previewed a price, published and withdrew a fixed offer, and published a time-priced offer. Marketplace price filtering, reservation, checkout and the replacement offer all agreed on ₹149.96 for a ₹199.95 appointment. An attempted withdrawal during the hold returned HTTP 409. Guest, customer and cross-business access checks passed. |
| Pricing limits and snapshots | Verified the millisecond before, exactly at and after all five default thresholds. Checks also covered paise rounding, an upward-rounded discount cap, global and tier floors, fixed prices, disabling automatic pricing, zero prices, a changed catalogue price and an impossible floor. A policy change after reservation preserved the customer’s price at checkout. |
| Cutoff and expiry | The booking API rejected an overdue offer before the worker ran. Concurrent sweeps persisted one expiry and one event. The marketplace and individual listing use the next threshold and cutoff to refresh displayed prices. |
| Local development smoke | The owner dashboard rendered with the new controls. Its simulator returned ₹110 with ₹90 savings for ₹200 at two hours. PostgreSQL and Redis reported healthy, the development migration was current, and the development reconciliation worker was restarted. |

### Database and implementation

The [Phase 7 migration](packages/database/prisma/migrations/202612030007_recovery/migration.sql) adds business policy fields, reservation refund terms, managed and fixed-price deals, partial-refund status, default threshold initialization and the shared SQL pricing calculation. Existing deals retain their stored prices. Auto-publication defaults to off. Owners can enable it under **Cancellation recovery** and use the existing calendar date selector to manage offers.

See the [recovery domain](packages/domain/recovery.ts), [booking transactions](packages/domain/bookings.ts), [marketplace query](apps/web/src/server/marketplace/search.ts), [owner dashboard controls](apps/web/src/features/business/recovery.tsx) and [operating instructions](README.md#recover-cancelled-appointments). No new external service or credentials are required.

### Final test results

Ran from an empty temporary checkout with fresh local PostgreSQL and Redis.

| Command | Actual result |
| --- | --- |
| `npm ci --no-fund` | Installed 684 packages and generated Prisma Client. npm reported zero known vulnerabilities. |
| `npm run db:migrate` twice and `npm run db:seed` twice | Applied all seven migrations. No migration remained pending on the second run. Both seed commands succeeded. |
| `npm run format:check`, `npm run lint`, `npm run typecheck`, `npm run build` | All passed after correcting formatting in a gateway test. |
| `npm test` | 35/35 database, pricing, booking, payment and gateway tests passed. |
| `PLAYWRIGHT_CHANNEL=chrome npm run test:e2e` | 25/25 browser and HTTP tests passed in 16.5 seconds. |
| `PLAYWRIGHT_CHANNEL=chrome npm run test:concurrency` | Independent rerun passed 3/3 in 3.1 seconds. Each 100-customer race produced one persisted hold and 99 HTTP conflicts. |
| `npm run bookings:expire` | Reconciled one expired deal and zero overdue reservations. The isolated test services were then stopped. |

**Phase 7 handoff.** Publication and expiry events are available for the Phase 8 worker.

## Phase 8 — Waitlists and background workers

**COMPLETED** · 2026-12-04 (Asia/Kolkata)

### Prerequisite verification

Reviewed the plan, status, architecture and decision log. The repository specification matched the supplied original byte for byte. Rebuilt Phase 7 checkpoint `b052b86` in an isolated directory against local PostgreSQL and Redis. All 35 prerequisite integration tests and 25 browser tests passed, including booking contention, checkout and cancellation recovery. The independent live merchant sandbox check recorded in Phase 6 still requires a Juspay sandbox account.

### Acceptance results

| Check | Observed result |
| --- | --- |
| Matching and duplicate delivery | A fixed-price deal matched at the exact price and time boundaries. Each individual mismatch in category, business, resource, locality, start, finish or price excluded its waitlist. Concurrent publication, repeat publication and joining the waitlist produced one notification for the pair. A lower effective quote subsequently matched a previously over-budget slot. |
| Preferences and access | Account and waitlist choices restricted delivery to the selected channels. The tests verified in-app delivery, mock email and WhatsApp receipts, and opt-out. In the browser a customer joined, opened the inbox, marked the alert read, reloaded and left the waitlist. A second customer received HTTP 404 for both private record IDs. |
| Lifecycle | Reservation warnings and appointment reminders had durable scheduled times. Cancellation suppressed the stale reminder. Confirmations, a due appointment reminder, cancellation, refund, business approval and check-in produced their respective notices. |
| Interruption recovery | The test observed a PostgreSQL notification write waiting on a real lock and killed the worker. After restart, the interrupted event completed with one notification and one simulated receipt. An abandoned hold released its slot, and an overdue deal expired. |
| Retry and monitoring | Correcting a transiently invalid event allowed it to complete on retry. A persistently invalid event exhausted four attempts over the exponential backoff interval and remained in the failed queue and database. The admin workspace exposed worker monitoring. |
| Local development | Applied the migration to the local development database, replaced the previous expiry loop with the BullMQ worker and verified a fresh heartbeat with zero failed jobs. The web health endpoint reported both PostgreSQL and Redis available. |

### Clean verification run

Ran from a fresh copy using generated test credentials, an empty local PostgreSQL database and isolated Redis. Email and WhatsApp deliveries were simulated locally.

| Command | Result |
| --- | --- |
| `npm ci` | Installed successfully and generated the Prisma client. npm reported zero known vulnerabilities. |
| `npm run db:migrate` twice, then `npm run db:seed` twice | Eight migrations applied. Second deployment reported no pending migrations. Both seeds completed. |
| `npm run format:check`, `npm run lint`, `npm run typecheck` | All passed. |
| `npm test` | 39/39 tests passed across seven files in 12.66 seconds. |
| `npm run build` | Production build passed. |
| `PLAYWRIGHT_CHANNEL=chrome npm run test:e2e` | 26/26 passed in 18.4 seconds. Both 100-request contention runs produced one successful hold and 99 conflicts. |

Fixed a local Redis startup race observed during verification. The native launcher now waits for Redis to accept connections before declaring readiness. The isolated test services shut down after the clean run.

**Next milestone.** Phase 9 covers live delivery to open browser sessions and reconnection. Phase 8 persists the recipient-scoped events and inbox state it will use.

## Phase 9 — Real-time communication

**COMPLETED** · 2026-12-04 (Asia/Kolkata)

### Prerequisite verification

Reviewed the project plan, phase status, architecture and decisions. The repository specification matched the supplied master file byte for byte. Rebuilt clean Phase 8 checkpoint `bacd0e3` against isolated local PostgreSQL and Redis. All 39 integration tests and 26 browser tests passed. Phase 6's independent hosted Juspay check still requires a merchant sandbox account.

### Acceptance results

| Check | Observed result |
| --- | --- |
| Multiple customers and owner calendar | Two authenticated customer sessions competed for one slot. One received HTTP 200 and the other HTTP 409. The open marketplace and listing removed the held slot, the owner calendar moved through held and booked, and cancellation restored availability. Expiring a second hold also restored availability without a manual reload. |
| Offers and prices | Publication and withdrawal updated the open listing and search result. A separate worker-pricing test changed a ₹199.95 offer to ₹139.97, then ₹179.96. Deal expiry restored the ₹199.95 regular price. |
| Recipient delivery | Confirmation generated a notification for the successful customer. The other customer received no notification signal. Marking an alert read in one tab updated the unread count in a second tab. A rolled-back notification event produced no signal. |
| Stream access | Public booking and deal updates carried the marketplace view name. Private record IDs and notification content stayed out of those frames. Guests, customer-role callers and non-member owners were denied private business subscriptions. Revoking an active owner membership prevented calendar delivery, and revoking a customer session returned the open private workspace to sign-in. |
| Reconnection | Interrupted the dedicated database listener of a second web process while keeping its HTTP server available. An open browser showed the previous price while disconnected. After a deal was published during the outage, the same document received a second stream handshake and reread the ₹110 offer. |
| Development smoke | The local development database applied the live-event migration. The web health endpoint returned HTTP 200 with both dependencies available, the live endpoint completed an SSE handshake, and the restarted worker reported a recent heartbeat with zero failed jobs. |

The browser preserves the URL and refetches on every handshake. In a separate full web-process restart experiment, the browser recovered the updated price with an automatic document reload. The isolated listener interruption check above verified recovery within the existing document.

### Clean verification run

Ran in a fresh source copy with generated local test credentials and empty test services. The final run used separate ports for the listener-interruption and database-outage replicas after the first combined run exposed a test port collision.

| Command | Actual result |
| --- | --- |
| `npm ci`, two `npm run db:migrate` and two `npm run db:seed` runs | Installation and Prisma generation succeeded. Nine migrations applied, the second deployment reported no pending migrations, and both seeds completed. |
| `npm run format:check`, `npm run lint`, `npm run typecheck` | All passed. |
| `npm test` | 39/39 passed across seven files in 12.59 seconds. |
| `npm run build` | Production build passed with the Node SSE route. |
| `PLAYWRIGHT_CHANNEL=chrome npm run test:e2e` | 31/31 passed in 19.0 seconds. Both two-process 100-request booking races yielded one hold and 99 conflicts. |
| Repository and environment checks | `git fsck --full --no-dangling` and whitespace checks passed. Local environment files remain ignored. The isolated test services shut down after verification. |

**Next milestone.** Phase 10 covers business analytics and platform administration.

## Phase 10 — Analytics and admin dashboard

**COMPLETED** · 2026-12-04 (Asia/Kolkata)

### Prerequisite verification

Reviewed the plan, status, architecture and decision log. The repository specification matched the supplied master file byte for byte. A fresh build of Phase 9 checkpoint `ec2bdd8` passed 39 integration tests and 31 browser tests against isolated local PostgreSQL and Redis. The hosted Juspay sandbox check from Phase 6 still requires a merchant account. Phase 10 used local simulated payments.

### Acceptance results

| Check | Observed result |
| --- | --- |
| Revenue and refunds | A completed ₹900 replacement booking at 10% produced ₹90 commission, ₹810 owner earnings and ₹900 recovered revenue. Across two appointment dates in IST, the owner's report showed ₹2,100 gross, ₹250 settled refunds, ₹185 retained commission and ₹1,665 earnings. A failed refund did not reduce earnings. |
| Occupancy and scope | Two of four eligible slots were booked, giving 50% occupancy. Blocked and retired inventory were excluded. A separate tenant's ₹400 booking appeared only in the platform total. The owner received HTTP 404 for that tenant's report. |
| Owner calendar | Browser tests switched between day and week views, combined resource and state filters, opened the customer's booking details and cancelled the selected reservation. The other business's reservation remained active. The date-range chart and daily commission statement displayed the selected day. |
| Administration | Browser tests approved a business, suspended and reinstated a business and an account, created and renamed a category, searched the booking ledger and recorded a commission setting. An integration test changed the rate to zero and confirmed the preceding reservation retained its 10% snapshot. |
| Disputes, audits and monitoring | A customer opened a dispute from checkout and saw the administrator's resolution after reload. The admin workspace displayed the audit event, database and cache health, and worker monitoring. Customer and owner sessions received HTTP 403 on admin reports and management actions. |

During verification, the reinstatement test was changed to check the session-issuance hook directly so parallel HTTP sign-in traffic could not consume its test quota. The suspended customer’s existing browser session also lost access. A narrow-screen resize exposed overflow in the chart and service selector. Both owner and admin dashboards subsequently matched the viewport width at 360, 390 and 1280 pixels during repeated live resizes.

### Clean verification run

Ran the final source in a fresh directory against an empty local PostgreSQL database and isolated Redis instance with generated test credentials.

| Command | Actual result |
| --- | --- |
| `npm ci` | Installation and Prisma client generation succeeded. npm reported zero known vulnerabilities. |
| `npm run db:migrate` twice and `npm run db:seed` twice | Ten migrations applied. The second deployment reported no pending migrations. Both seeds completed. |
| `npm run format:check`, `npm run lint`, `npm run typecheck` | All passed. |
| `npm test` | 41 of 41 tests passed across eight files in 12.86 seconds. |
| `npm run build` | Production build passed. |
| `PLAYWRIGHT_CHANNEL=chrome npm run test:e2e` | 33 of 33 browser tests passed in 22.6 seconds. Two separate 100-request booking races each yielded one persisted hold and 99 conflicts. |
| Local services and repository | The isolated test services stopped after the run. The development health endpoint confirmed PostgreSQL and Redis were available. Git integrity and whitespace checks passed. Local environment files remained ignored. |

## Phase 11 — Premium UI and animations

**COMPLETED** · 2026-12-04 (Asia/Kolkata)

### Prerequisites

Reviewed the project plan, status, architecture and decisions for Phases 0–10 and compared the repository specification with the supplied master file. A fresh export of Phase 10 checkpoint `38f1f52` passed formatting, lint, type checking, a production build, 41 integration tests and 33 browser tests. Ten migrations applied to empty local PostgreSQL, the second deployment found none pending, and both seed runs succeeded. Both 100-request booking races yielded one persisted hold and 99 conflicts. Phase 6’s separate hosted Juspay check still requires a merchant sandbox account.

### Changes and decisions

- The landing page presents the featured appointment’s time, business and price as a ticket over the court photograph. The [hero component](apps/web/src/components/hero.tsx) scopes its GSAP entrance to visitors who allow motion. The [marketplace styles](apps/web/src/app/marketplace.css) distinguish updated prices, stage result cards and keep the mobile navigation and action targets visible.
- The [checkout](apps/web/src/app/checkout/[id]/page.tsx) shows reservation, payment and ticket progress from persisted booking state. The local payment sheet supports both themes, and confirmation presents its checkmark immediately in reduced-motion mode.
- [Dashboard charts](apps/web/src/features/reports/trends.tsx) show currency or percentage units, a theme-aware tooltip and exact values in the daily statement. The marketplace has a dedicated loading skeleton, a reset action for empty results and a retry that refetches the failed route. The skip link targets focusable main content.
- No database migration or additional service configuration is required. Run `npm ci` to install the pinned GSAP dependency. The UI checks used isolated local PostgreSQL, Redis and simulated payment. The [decision log](DECISIONS.md) records the motion and theming choices.

### Verification

| Acceptance check | Observed result |
| --- | --- |
| Phone, tablet and desktop | All six [Chrome walkthroughs](tests/presentation.spec.ts) passed at 360, 768 and 1440 CSS pixels in both light and dark modes. Each searched for a fixture appointment, reserved it, paid with a simulated wallet, opened the owner's occupancy chart and expanded statement, and found the confirmed booking on the week calendar. Width checks passed on discovery, listing, checkout, payment, receipt, report and calendar. |
| Keyboard and navigation | Mobile bottom navigation and desktop primary navigation reached the marketplace and workspace. The skip link focused the main content. Enter opened the payment dialog, Escape restored focus to its opener, and the payment button remained fully within the viewport. The category dialog and theme persistence also passed their existing browser checks. |
| Motion | A live offer changed to ₹139.97 and ₹179.96 and returned to ₹199.95 at expiry with reduced motion enabled. The price's computed animation was disabled. Confirmation displayed the checkmark in both modes, with the stroke animation active only when motion was permitted. |
| Charts and themes | The owner chart displayed a 100% axis label for occupancy, and the daily table exposed the exact earnings column. On the local development dashboard at 768 pixels the computed chart-label contrast was 5.97 to 1 in light mode and 9.59 to 1 in dark mode. |
| Loading, empty and error states | Chrome displayed the streamed marketplace loading state while a test replica waited on an unavailable database, then showed the retry action. After the replica restarted with its local database available, clicking **Try again** restored the marketplace. A separate browser walkthrough searched for an unmatched term, displayed the empty state and restored the cards via **Show all appointments**. |

The first combined run passed the 33 earlier browser tests. All six new walkthroughs reached the chart but looked for an internal Recharts class that the renderer did not emit. The final tests check the visible percentage label. Verification also replaced the old error-boundary reset with the framework's data-refetching retry action.

| Clean verification command | Actual result |
| --- | --- |
| `npm ci` | Installed locked dependencies and generated the Prisma client. npm reported zero known vulnerabilities. |
| `npm run db:migrate` twice and `npm run db:seed` twice | Ten migrations applied, the second deployment found none pending, and both seeds succeeded. |
| `npm run format:check`, `npm run lint`, `npm run typecheck` | All passed. |
| `npm test` | 41 of 41 integration tests passed in eight files in 12.88 seconds. |
| `npm run build` | Production build passed. |
| `PLAYWRIGHT_CHANNEL=chrome npm run test:e2e` | 39 of 39 browser tests passed in 43.4 seconds. Both 100-request races produced one persisted hold and 99 conflicts. The isolated data services shut down. |

**Next phase.** Phase 12 covers testing, security and reliability. Browser evidence above covers Chrome. Merchant-hosted Juspay verification remains tracked separately under Phase 6.


## Phase 11 redesign — customer experience and operator workspaces

The expanded redesign supersedes the earlier Phase 11 presentation checkpoint above. Reviewed the project plan, architecture, decisions, recorded Phase 0–10 results and the earlier Phase 11 implementation at `16f548f`. Revalidated booking, payments, tenancy, waitlists, live updates and reports through the regression suites. No database migration or external payment activation was required.

### Delivered changes

- Introduced the local Manrope typeface, SlotSwap mark, light and dark semantic colours and six licensed category photographs.
- Rebuilt the discovery home, marketplace cards, search, mobile filters, venue details, date and resource selection, sticky booking actions, checkout, simulated payment presentation and customer account navigation.
- Added role-specific operator navigation, a resource calendar, scoped customer and booking records, a saved pricing timeline, searchable administrative records and confirmation for destructive actions.
- Added [the interface audit](UI_AUDIT.md), [design system](DESIGN_SYSTEM.md), [component guidelines](COMPONENT_GUIDELINES.md) and [visual QA report with 56 screenshots](UI_QA_REPORT.md).

### Verification record

The 14-view Chrome production walkthrough passed all 112 width checks. All 28 mobile/desktop axe scans reported zero violations. Browser console and unhandled page error counts were zero. WebKit passed the guest-to-paid-ticket walkthrough. Firefox’s local profile startup failure and physical-device coverage are recorded in the QA report. Hosted Juspay remains pending the merchant sandbox account.

Early verification found mobile header overflow, a filter form layout shift and a streamed skip-link focus loss. Corrected these and rechecked the production UI. The marketplace tests now use the mobile filter sheet and close the live event stream before stopping the outage-test replica. A repeated worker restart test timed out on a reused database because the test locked the entire notifications table. Changed the test to block its own recipient and observe its blocked insert. The same worker test then passed on that database in 8.19 seconds.

| Final clean verification | Observed result |
| --- | --- |
| Locked dependency install and Prisma generation | Passed on a fresh source export with newly generated local test settings. |
| Migrate twice and seed twice | Ten migrations applied. The second migration run found none pending. Both seeds passed. |
| Formatting, ESLint, TypeScript and production build | All passed. |
| Vitest | 41/41 passed in eight files in 13.03 seconds. |
| Playwright against the production build | 40/40 passed in Chrome in 44.0 seconds, including light and dark modes, reduced motion, reservations, ticket check-in, live updates and owner/admin operations. |
| Two separate 100-request reservation races | Each returned one success and 99 HTTP 409 conflicts. Each left one persisted hold. |

The isolated verification services were stopped after the run. Phase 12 is next.

### Follow-up visual refresh

Replaced inherited underlines on standalone controls across discovery, listings, checkout and account pages. Rebuilt the home search around the court photograph, compacted marketplace filters, and gave active navigation and deal actions visible states. Tablet navigation keeps the partner entry on the landing page so the header fits.

Chrome passed all 16 layout and link checks across the home and marketplace at 320, 390, 768 and 1440 pixels in both themes. Eight axe scans reported zero violations. At 320 pixels, the home search submitted both the keyword and neighbourhood, and Escape returned focus to the marketplace filter trigger.

The production build, formatting, lint and TypeScript checks passed. Vitest passed all 41 tests in 15.85 seconds. Playwright passed all 40 tests in Chrome in 1.3 minutes. Each 100-request booking race persisted exactly one hold. The isolated test services stopped after the run.

### My bookings layout

Upcoming appointments open first, ordered by start time, including confirmed appointments in progress. Each card exposes its current payment or ticket action. History displays four rows per page. Saved businesses, waitlists, alerts, and profile now have separate views, and Find a slot links to marketplace discovery. Existing account bookmarks continue to open their matching view.

Checked a confirmed appointment and an unpaid reservation at 320, 390, 768 and 1440 pixels in light and dark Chrome. All eight layouts fit the viewport, and the first booking action ended within 420 pixels of the top. Four axe scans reported zero violations. Tests cover first-page ordering, pagination, in-viewport ticket access, and navigation from older account links.

The clean run passed formatting, lint, TypeScript and production build. All 41 Vitest cases passed in 13.88 seconds and all 41 Chrome Playwright cases passed in 50.0 seconds. Both contention runs persisted one hold per 100 requests. The isolated PostgreSQL and Redis services stopped after verification.

### Waitlists, Alerts and Profile refresh

The three account panels now have distinct layouts. Waitlists have a prominent creation action and compact entries. Alerts use dated inbox groups with notification preferences above the feed. Profile separates the account identity, name editing, partner registration and sign-out. The waitlist and preferences dialogs close after a successful save and return focus to their triggers.

Chrome checks covered 24 combinations across the three views at 320, 390, 768 and 1440 pixels in light and dark mode. All fit without page overflow. Both dialogs fit at 320 pixels and restored focus on Escape. Sixteen axe scans reported zero violations.

Formatting, lint, TypeScript, the production build, all 41 Vitest tests, and all 41 Chrome Playwright tests passed. The test infrastructure stopped after verification.

### Shared dropdown design

Replaced interactive native select menus throughout the storefront, customer workspace, owner portal and admin views with a shared picker. It has checked selections, visible focus, scrollable options and viewport-aware positioning. Header menus and record actions share the same surface. Form values, required-field validation and reset behavior use the existing native control underneath.

Chrome checks covered desktop and mobile placement at 320, 390, 768 and 1440 pixels in both themes, including the mobile filter sheet, Escape and focus restoration. A waitlist picker scrolled through 21 entries. Eight axe scans of open pickers and header menus reported zero violations.

The clean run passed formatting, ESLint, TypeScript, the production build, all 41 Vitest cases and all 42 Playwright cases. Each 100-request contention test persisted one hold. Isolated test services stopped after verification.

## Booking promotions · B0
Traced discovery, mobile reservation, payment confirmation, release, refunds, commission and workspace permissions in BOOKING_FLOW_AUDIT.md. No database changes were required for the audit.

B1 added the campaign, code, assignment, restriction, redemption, cart, quote and settlement schema and an additive migration. The isolated PostgreSQL database accepted the migration. Booking history and inventory tables retain their records.
B2 introduced shared slot pricing, half-up integer basis-point calculations, separately configured branch fees and tax rates, and funding-aware settlement calculations. B3 added campaign eligibility and ordered single-code scenarios. Integration results are recorded in PROMOTION_TEST_REPORT.md.
B4 added versioned single-selection carts and expiring database quotes. B5 connected final quote validation, ledger authorization, and booking transitions to the existing inventory transaction. Payment adapters continue to receive the stored booking amount.
B6 routes Flutter slot selection through a server cart before reservation. B7 adds scoped campaign management, draft previews, access control, history and export. B8 ties restoration to the reserved policy and records a funding-aware settlement on confirmation. Refunds use the captured payment amount.

B9 verification on 7 December 2026 passed 58 backend/database/worker tests, 52 Chrome browser and HTTP tests, 62 Flutter tests, web lint, TypeScript, Prisma validation and the optimized web build. In the cross-slot contention test, ten of 100 eligible requests reserved ₹50 each, holding its entire ₹500 budget until payment or release. Native checkout completed in light and dark mode on the Pixel emulator. The local admin endpoint served all nine seeded campaigns after the development server reloaded, and the development worker reported a fresh heartbeat. The release checks used local services and simulated payments. Production tax configuration and physical-device verification remain outside this run. [Detailed test report and screenshots](PROMOTION_TEST_REPORT.md)

## Marketplace search

[Search implementation status](SEARCH_IMPLEMENTATION_PROGRESS.md) and [measured performance](SEARCH_PERFORMANCE_REPORT.md) track the web and native rollout.
