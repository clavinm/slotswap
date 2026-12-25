# SlotSwap architecture

Design baseline for Phase 0. The [roadmap](PROJECT_PLAN.md) identifies when each component becomes executable. Product rules and page inventories are in the [specification](docs/SLOTSWAP_SPEC.md).

## Runtime and ownership

```mermaid
flowchart LR
    Browser -->|HTTPS REST and SSE| Web[Next.js Node web process]
    Web -->|domain transactions| PG[(PostgreSQL)]
    Web -->|locks and rate limits| Redis[(Redis TCP)]
    Worker[BullMQ worker and outbox dispatcher] -->|poll outbox and reconcile| PG
    Worker <-->|background jobs| Redis
    PG -->|committed invalidations via LISTEN| Web
```

| Planned location | Responsibility |
| --- | --- |
| apps/web | App Router pages, accessible components, route handlers, session validation, REST and SSE. Server-render initial discovery, use TanStack Query for interactive reads and Zustand for transient UI state. |
| apps/worker | Persistent Node process for outbox dispatch, reconciliation, reminders, waitlist matching, price updates and retries. |
| packages/domain | Shared use cases, pricing, reservation transitions, tenant policy and simulated payment/notification adapter contracts used by both processes. |
| packages/database | Prisma client, scoped repositories and transaction boundary. PostgreSQL migrations, custom constraints and development seeds live here. |
| packages/shared | Zod request/response and event contracts, public DTOs and integer money types. Browser imports exclude private server modules. |
| tests and scripts | Integration, end-to-end, multiprocess contention and demo tooling. |

Use React, Tailwind, shadcn/ui and Lucide for presentation. Use React Hook Form with Zod for forms, Recharts for analytics, Leaflet for attributed maps and GSAP with reduced-motion support. Route handlers validate input, authenticate, authorize, invoke one use case and map results to HTTP. Business rules belong in the domain layer. Both runtimes use the same rules and repository transactions.

## Data model

```mermaid
erDiagram
    User ||--o{ BusinessMembership : holds
    Business ||--o{ BusinessMembership : grants
    Business ||--o{ BusinessBranch : operates
    Category ||--o{ Service : classifies
    BusinessBranch ||--o{ Service : offers
    BusinessBranch ||--o{ Resource : contains
    Service ||--o{ Slot : schedules
    Resource ||--o{ Slot : hosts
    Slot ||--o{ Booking : records
    Slot ||--o{ Deal : offers
    User ||--o{ Booking : makes
    Deal o|--o{ Booking : prices
    Booking ||--o{ BookingStatusHistory : tracks
    Booking ||--o{ Payment : receives
    Payment ||--o{ Refund : reverses
    Booking ||--o| CheckIn : admits
    Booking ||--o| Commission : earns
```

User owns Session and Account records. BusinessMembership binds user, business and workspace role. A branch exposes compatible services on resources and generates inventory from OperatingHour and BusinessHoliday. A slot occupies the entire resource for its half-open interval; resource capacity describes party size. Enforce same-branch service/resource references with composite keys. Use UUID primary keys, foreign keys, positive durations, unique membership and check-in constraints. Retire referenced resources and services by archival.

PricingRule belongs to a business; Deal links to its slot and optionally its source cancellation through a unique source booking ID. Booking retains customer, tenant, slot, optional deal and immutable price/commission snapshots. Index slot time and resource, active deal cutoff and category, reservation expiry, and pending OutboxEvent delivery. Waitlist stores user criteria; Notification records recipient and deduplication key. Favourite links a user and business; Review references an eligible completed booking. AuditLog records actor, tenant, action and target. IdempotencyRecord binds actor, operation and key to a request hash and result. OutboxEvent records changes within the originating transaction.

## Reservation and settlement

1. Validate identity, input and idempotency key. Acquire a short Redis SET NX lock with expiry and random ownership token; release atomically only on token match. On Redis failure reject new holds with a retryable response.
2. In a PostgreSQL transaction lock the slot row. Recheck availability, deal cutoff, effective price and request identity. Store a five-minute reservation, price/commission snapshot, UTC expiry, history, idempotency result and outbox event. Set slot to HELD. Release the Redis lock after the transaction.
3. Enforce one active booking per slot with a partial unique index covering RESERVED, PAYMENT_PENDING and CONFIRMED. PENDING is a pre-hold state with no inventory claim. Completed inventory stays BOOKED. Use a PostgreSQL GiST exclusion constraint over resource equality and overlapping UTC timestamp ranges for generated slots; enforce end after start and allow adjacent intervals. Serialize changes to availability through the slot row.
4. Simulated checkout verifies the server-issued payment ID, snapshot amount and expiry under the same slot-then-booking row lock order as the expiry path. Deduplicate callbacks. Atomically confirm booking, mark slot BOOKED and deal SOLD, write settlement history and queue the confirmation. An expired hold cannot be confirmed; record/reverse any late simulated success idempotently.
5. A delayed job and periodic database scan both call the same expiry service. Release inventory only if the expiring booking still owns the hold. Reopen eligible unexpired deals. Cancellation checks configured policy, records any refund due, releases eligible future inventory and optionally creates one replacement deal. Refund completion operates on financial records without releasing inventory again.

Use validated transitions from PENDING to RESERVED, then PAYMENT_PENDING to CONFIRMED, followed by COMPLETED or eligible CANCELLED. Holds can expire from RESERVED or PAYMENT_PENDING; cancellation may proceed from CANCELLED through REFUND_PENDING to REFUNDED. Write history on every transition. A slot may also be BLOCKED by its owner when available. Deals move from DRAFT to ACTIVE, then SOLD, EXPIRED or WITHDRAWN. A held slot gates availability even if its deal remains ACTIVE.

Store money in integer paise and percentages in basis points. Apply documented integer rounding once per calculated amount. Use INR, store UTC instants, and generate local schedules in Asia/Kolkata. The booking snapshot freezes the accepted price. Compute analytics from booking, payment, refund and commission rows with explicit status and date filters.

## Access, events and operations

Validate a Better Auth database-backed session on protected requests. Derive user and tenant membership on the server and scope every private query and mutation to the authorized business or customer. Require platform admin authorization for administration; require ownership and approval for business publication. Validate inputs, redirects and CSRF protections, expire sessions, hash passwords, rate-limit sensitive operations and use secure cookies in production. Generate opaque QR tokens, store a digest and redeem transactionally for one eligible booking.

Use resource-oriented REST for discovery and explicit commands for reserve, confirm, cancel and check-in. Return stable error codes and request IDs, including 409 for contention and 503 for unavailable dependencies. Structured logs carry correlation IDs and redact tokens, credentials and personal details. Public discovery gets sanitized fields. Private streams authorize tenant/user scope before subscription.

The worker dispatches committed outbox entries to BullMQ with stable IDs. Consumers persist deduplication alongside side effects before acknowledging work. Retry with backoff and expose failed jobs and worker heartbeat. SSE signals trigger an authoritative REST refresh, including on reconnect. Reconcile overdue reservations and deals directly from PostgreSQL after downtime.

Run web and worker as local Node processes alongside Compose PostgreSQL and TCP Redis. Use a dedicated test database. Provide health checks for web, database, Redis and worker heartbeat. Demo payments, refunds, email and WhatsApp use local simulations; in-app notifications persist. Use fictional businesses near Mangaluru and manual location entry, with browser geolocation by consent. Optional hosting requires a compatible persistent worker and streaming runtime. All core flows must work locally without billing accounts.

## Implemented persistence boundary

The database workspace owns the [Prisma schema](packages/database/prisma/schema.prisma), versioned SQL migrations and fictional seed. Slot and booking tenants are derived through the resource branch. Composite foreign keys on a slot require both its service and its resource to belong to that branch. A booking that references a deal must reference the same slot. PostgreSQL enforces interval exclusion, one active booking per slot and monetary checks alongside Prisma's generated constraints.

The web server resolves the current user from the session cookie and PostgreSQL on each private request. Role changes and logout take effect on the next request. Owner reads include the membership predicate inside the database query. The browser cannot choose a role when registering. The auth API returns a minimal result and sets an HTTP-only cookie. Redis holds expiring request counters. The health endpoint checks both data services without returning connection details.

## Implemented business management

The management endpoints validate a session, origin, rate limit, idempotency key and typed request. The owner command locks the business and its matching owner membership before checking approval. All nested writes constrain the branch or resource to that business. Admin review conditionally updates a pending application. Changes and audit entries commit with the idempotency result. See the [management services](apps/web/src/server/management).

Generation converts branch-local working windows to UTC and inserts complete future sessions. PostgreSQL enforces uniqueness and interval exclusion across every nonretired slot, including manual blocks. Catalog and calendar edits retire invalid available slots and withdraw active deals atomically. A conflict with a held or booked slot rolls the edit back. Retired slot rows retain their identity for existing booking and deal references.

## Implemented booking engine

The [booking domain](packages/domain/bookings.ts) serves the authenticated web routes and the expiry runner. A request-scoped PostgreSQL advisory lock serializes duplicate keys. A distinct reserve operation acquires a five-second, token-owned Redis lease. It then locks the business in shared mode and the slot for update, using the same parent-first order as catalog edits. After the locks are granted, PostgreSQL supplies the time for eligibility and expiry checks. The partial unique index on active bookings protects the slot independently of the Redis lease.

Each reservation saves the price, commission, history, audit, outbox events and idempotent receipt in the same transaction as the slot update. Cancellation, lazy expiry and batch reconciliation acquire the same slot lock and re-read the durable booking. The expiry runner scans indexed due rows in batches of 100. A repeated or stale release cannot free a newer customer’s hold. Later checkout handlers must acquire the same locks and recheck expiry before confirming payment.

## Implemented customer marketplace

The public marketplace, business pages, featured offer and customer suggestions use the [inventory query](apps/web/src/server/marketplace/search.ts). PostgreSQL joins each future available slot to its approved business and active catalog, and uses a lateral join for its cheapest active, unexpired deal. The query binds search inputs and restricts sort orders to a fixed set. The page count and items share a database snapshot. OpenStreetMap supplies browser-requested street tiles. Leaflet renders the same result IDs used by the list, including co-located slots.

Listing actions carry the selected slot, deal and displayed price into the existing reservation API. Customer-scoped favourites, booking history, notifications, waitlists and account settings are read server-side. Saving a business and changing a display name use the existing authenticated, origin-checked, idempotent write handler.

### Phase 6 checkout and check-in

The customer checkout route reads an owned reservation and its frozen amount. The payment domain stores a durable order before contacting a provider. Session creation, status verification and refunds run outside inventory transactions. Reconciliation locks the business and slot, checks expiry with the database clock and commits booking, slot, deal, commission, ticket, audit and outbox changes together. The worker claims outstanding callbacks and refunds from PostgreSQL and reuses their identifiers after interruption. A late charge records a refund without claiming inventory.

The Juspay adapter creates hosted test sessions on the sandbox endpoint. Browser returns and Basic-authenticated webhooks fetch authoritative merchant order details. Receipt pages require the customer's session. Owner check-in matches the QR digest, tenant membership, eligible time window and confirmed booking before redeeming the ticket under the slot lock.

### Phase 7 pricing and cancellation recovery

PostgreSQL computes the offer price from an observation time, appointment start, regular price, optional fixed price, business limits and threshold rows. The marketplace uses the result before filtering, sorting and pagination. The owner simulator and reservation transaction call the same pricing function. A changed displayed price returns a conflict before the reservation is created. Checkout then uses the stored price and commission.

Owner settings, previews, publication and withdrawal use the existing authenticated management route. Cancellation serializes against owner writes and other bookings through the business and slot locks. The slot release, eligible refund intent, replacement offer and publication event commit together. The unique source booking ID and transactional request receipts handle repeated cancellations. The payment worker reuses the refund reference for retries and records the actual partial or full amount. Deal expiry is visible immediately to readers. The worker persists the expired status and event in batches of 100 using locked rows.

### Phase 8 waitlists and workers

The web process commits domain events in PostgreSQL alongside their originating changes. A separate BullMQ worker claims up to 100 due events every two seconds using row locks and a 30-second dispatch lease. Each event has a stable queue job ID. Delivery locks the event and atomically commits the notification, simulated channel receipts, recipient-scoped notification event and completion timestamp. Scheduled warnings, hold expiry and appointment reminders use durable due times. A periodic reconciliation sweep also handles overdue holds, deal cutoffs, price changes and payment recovery after downtime.

Waitlists use an indexed category and date lookup, case-insensitive locality, full slot containment within the requested time window, optional business/resource IDs and the effective price in paise. Deal publication, falling prices, released inventory and new waitlists can trigger matching. One database key identifies each deal and waitlist pair. Opening an alert enters the regular reservation flow. A future radius search could narrow candidates by branch coordinates. Recommendation scores could rank eligible candidates after enforcing the customer's explicit time, price and channel constraints.

PostgreSQL retains in-app read state and mock adapter receipts. Only an enabled in-app alert creates a recipient-scoped notification event. The live listener uses these committed records to refresh the recipient’s inbox. Queue failures remain in Redis and exhausted event IDs remain available in the admin workspace. Heartbeat age above one minute flags an overdue worker.

### Phase 9 live communication

An insert trigger on the transactional outbox uses PostgreSQL `NOTIFY` to signal committed changes to each web process. Each process shares one dedicated `LISTEN` connection among its browsers and releases it when its last subscriber leaves. The worker still owns notification creation, expiry and price reconciliation. The live signal is available as soon as the transaction commits, independently of queue dispatch. [PostgreSQL notification semantics](https://www.postgresql.org/docs/17/sql-notify.html)

The Node route at `/api/events` serves named SSE events with a typed view to refresh. Public marketplace frames contain only the view name. The signed-in feed adds the current user's booking and inbox events. The personal stream omits public traffic. A business subscription includes that tenant's calendar and the viewer's own personal events. The server checks the session and owner membership when opening a private stream, before each outgoing batch and at idle heartbeats. The transport has no customer ID parameter.

The browser establishes its listener before refreshing the current server-rendered route. It also refreshes after each reconnect, covering the initial render gap, missed commits and connection loss without replaying obsolete transitions. Nearby signals coalesce. Filters, branch, calendar date and pagination come from the current URL. A database listener failure closes its SSE streams so browsers can reconnect.

### Phase 10 reporting and administration

Both report endpoints and workspaces use one PostgreSQL read model. The owner read checks membership inside the repeatable-read transaction. The platform read requires an administrator. The report restricts inventory by appointment start and business before computing financial totals. Payments and successful refunds aggregate per booking before joining to slots. This preserves occupancy counts for a slot that was cancelled and booked again.

The reporting period uses inclusive IST dates and an exclusive upper UTC bound. Gross merchandise value is the sum of captured payments, including subsequently refunded payments. Net revenue subtracts successful refunds. Net commission prorates the recorded commission by the retained share of each booking’s payment and rounds to the nearest paise. Earnings are net revenue less net commission. Confirmed and completed revenue are separate current-status subtotals. Recovered revenue is the retained payment for a deal linked to its source cancellation. Occupancy counts booked slots divided by non-retired, unblocked slots. Deal conversion counts sold offers divided by published offers for the selected appointments. Today’s confirmed and completed appointments and the count of currently available active deals are live counters outside the range filter.

The admin write handler uses the shared origin, session, role, rate-limit, idempotency and transaction checks. Each change commits an audit record. Commission configuration falls back to the environment setting until an administrator saves a value. The reservation transaction snapshots the current rate, including zero. Account suspension also clears sessions. Business suspension gates discovery and new bookings. A booking has at most one dispute. Customers see the decision on their own booking, and the administrator’s identity is retained in the audit log.

## Marketplace search

[Search architecture and deployment](SEARCH_ARCHITECTURE.md) describes OpenSearch retrieval, the PostgreSQL inventory check, Redis usage controls and worker synchronization.
