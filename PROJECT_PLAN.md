# SlotSwap implementation plan

[Master specification](docs/SLOTSWAP_SPEC.md) · [System design](ARCHITECTURE.md) · [Decision log](DECISIONS.md) · [Verification record](PROJECT_STATUS.md)

Deliver a local marketplace for discounted appointments in fictional Mangaluru. Sports courts, salons and gaming centres share the same scheduling engine. Each numbered milestone requires evidence for the preceding milestone and its own checks. Record commands, outcomes and unresolved issues in the status report at each handoff.

## Phase 0 — Repository inspection and planning

- Inventory existing code, package manifests, lockfiles, installed dependencies, Git state and local development tools. Record unavailable tools.
- Initialize an empty repository. Supply the four planning documents, a roadmap with verifiable gates for phases 0–13 and decisions covering system boundaries, data integrity, access and operating costs.
- Verify local document references, phase coverage, Git integrity and protection of local environment files. Record actual results and distinguish documentation checks from application tests.

## Phase 1 — Project foundation and design system

- Bootstrap the npm workspace, Next.js App Router application and strict TypeScript. Verify compatible stable versions, commit the lockfile and validate a clean npm ci.
- Render the landing page and customer, owner and admin shells. Exercise keyboard navigation, dialogs, reusable form controls, loading states, theme switching and mobile navigation.
- Pass ESLint, typecheck and production build. Document commands and the chosen runtime.

## Phase 2 — PostgreSQL, Prisma and authentication

- Apply migrations to a new local test database and run the fictional seed twice. Verify at least 20 businesses, 150 available slots, 40 active deals and 50 historical bookings, multiple branches and all three MVP categories. Maintain future availability relative to seed time.
- Exercise registration, login, logout, password rejection and session expiry. Verify customer, owner and admin demo roles, protected routes and rejection of cross-business access. Disable demo credentials in production.
- Test foreign keys, unique constraints and migrations including custom SQL for intervals. Validate database and Redis connectivity using local infrastructure.

## Phase 3 — Business onboarding and resource management

- Register a business, approve it as an admin, add two branches, configure services, resources, hours and holidays, generate slots and block one. Repeat generation with no duplicate or overlapping intervals.
- Verify closed hours and holidays yield no slots. Attempt to edit another tenant’s branch, resource and slot. Assert denial and unchanged records.

## Phase 4 — Booking engine and concurrency

- Test allowed and invalid state transitions, cancellation, five-minute holds, idempotent retries, release after expiry and recovery of expired holds after restart. Exercise the expiry service here and schedule it through BullMQ in Phase 8.
- Send 100 concurrent reservations for one slot across multiple Node processes. Require one active hold, 99 conflicts and consistent persisted state. Repeat with an expired Redis lock. Test Redis interruption and database rollback. Gate all subsequent phases on database-enforced exclusivity.

## Phase 5 — Marketplace and customer experience

- Discover seeded businesses and deals through search, category, price, discount, date and distance filters. Verify list and attributed map agree for a fixed radius, including manual location entry.
- Open a listing, select an available slot, save a favourite, reload and verify it persists. Check pagination, empty results, error handling and account history using backend data.

## Phase 6 — Checkout and payment simulation

- Run reserve → simulated checkout → confirmation → history → QR check-in. Verify the correct business can redeem the ticket once and another business cannot redeem it.
- Exercise success, failure, pending, delayed, expired and duplicate callbacks, amount mismatch and refund simulation. Race confirmation against expiry. Assert one financial effect per operation, a consistent slot/deal state and a preserved price snapshot.

## Phase 7 — Cancellation marketplace and dynamic pricing

- Cancel an eligible booking twice. Verify one refund and at most one replacement deal, conditional on lead time, policy and owner opt-in. Verify manual publication, withdrawal and cutoff expiry.
- Test just before, at and after each pricing threshold, fixed pricing, maximum discount, minimum price, integer rounding and frozen reservation prices. Compare simulator output with server checkout for the same inputs.

## Phase 8 — Waitlists, workers and notifications

- Publish a deal matching one waitlist and missing another. Verify preference-aware in-app and simulated delivery, unread/read persistence and one notification per match under replay.
- Stop and restart the worker during a hold and during event delivery. Verify reconciliation releases abandoned holds, stale deals expire, transient failures retry with backoff and exhausted retries remain visible.

## Phase 9 — Real-time communication

- Open two browser sessions. Hold, confirm, cancel and expire slots. Verify availability, deal changes, owner calendar and recipient notifications update without manual reload.
- Disconnect a client, mutate state and reconnect. Verify a fresh read converges on database state and public events contain no private booking/customer data.

## Phase 10 — Business analytics and platform administration

- Reconcile database-derived GMV, commissions, owner earnings, recovered revenue, refunds and occupancy against a known fixture across dates and tenants. At 10%, a ₹900 completed booking produces ₹90 commission and ₹810 before other expenses.
- Check owner day/week calendars and filters. Exercise admin-only approval, suspension, category/user management, commission settings, disputes, audits and worker health. Verify customer and owner sessions cannot invoke admin actions.

## Phase 11 — Premium UI and animation polishing

- Walk through discovery, checkout and owner operations at phone, tablet and desktop sizes in both themes. Verify keyboard focus, dialog dismissal, readable charts, empty/loading/error states and absence of horizontal overflow.
- Verify reduced-motion mode works during deal updates and confirmation. Record browser results for navigation, filters, modals and checkout.

## Phase 12 — Testing, security and reliability

- Run Vitest unit/integration suites, Playwright, the Phase 4 contention and failure matrix, lint, typecheck and production build on isolated test data. Verify state after worker restarts, duplicate callbacks and payment/expiry races.
- Exercise session, role, tenant, CSRF and rate-limit controls. Verify client errors and structured logs redact sensitive values. Verify health checks report degraded dependencies. Fix failures and record suite counts and remaining limitations.

## Phase 13 — Documentation and demonstration

- Rehearse local setup from a fresh clone using only the README, environment guide, migrations and seed. Verify documented API examples, diagrams, local deployment guidance, security notes, test report, business model and future roadmap.
- Execute all 11 demonstration steps in specification §33, from regular listing and cancellation through competing reservations, simulated payment, QR check-in and reconciled owner/admin analytics. Record evidence for each step.

## Marketplace search

The phase-by-phase search implementation, verification evidence and remaining release work are tracked in [Search implementation progress](SEARCH_IMPLEMENTATION_PROGRESS.md).
