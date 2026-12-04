# SlotSwap decision log

Accepted for implementation planning on 2026-12-03. Implementation and verification milestones are in [PROJECT_PLAN.md](PROJECT_PLAN.md).

| Decision | Rationale and consequence |
| --- | --- |
| Use npm workspaces, one Next.js Node application and one persistent BullMQ worker. | Both runtimes share pricing and booking transitions. Jobs survive browser requests and worker lifecycle is independent of the web process. Pin compatible package versions and create the lockfile during Phase 1 installation. |
| Model a slot as exclusive use of one resource for a half-open interval. | Courts, chairs and gaming stations share one inventory model. Enforce non-overlapping resource intervals in PostgreSQL and permit sequential bookings with adjoining endpoints. |
| Treat PostgreSQL as the authority; use local TCP Redis for short locks, queues and transient signals. | Token-checked lock release limits contention. Row locks, constraints, durable expiry and idempotency maintain correctness across retries and lock loss. See the [reservation design](ARCHITECTURE.md). |
| Use transactional outbox delivery and SSE invalidations. | A committed booking survives queue outages. At-least-once consumers deduplicate by event ID. Reconnecting clients refetch durable state; the local web runtime supports long-lived streams. |
| Enforce authorization per actor and tenant in server use cases. | Membership grants business access; customer records are owner-scoped and admin actions require a platform role. Repository predicates and composite foreign keys enforce the same boundaries on nested resources. |
| Store INR in paise, rates in basis points and instants in UTC. | Compute nonnegative amounts with integer arithmetic and round half up to the nearest paise. Snapshot the accepted price and commission. Display dates and generate branch schedules using Asia/Kolkata for the Mangaluru demo. |
| Use local infrastructure and simulated external integrations. | Compose Postgres and Redis form the local data plane. A local payment adapter and mock messaging adapters let tests cover retries and failures with fictional data and no billing account. Neon remains an optional future database configuration. |

## Phase 1 implementation decisions

- Pin Node 26.13.1 and direct package versions, and track the npm workspace lockfile. The tested frontend uses Next.js 16.5.0, React 19.3.1 and Tailwind CSS 4.3.5.
- Keep the three workspace shells public and visibly labeled as previews during Phase 1. They contain presentation only. Phase 2 must introduce server-side authorization before private reads or writes are attached.
- Bundle fonts and the landing photograph locally. Use semantic CSS variables across the shadcn/ui primitives, system theme by default and a browser-persisted override.

## Phase 2 implementation decisions

- Use Better Auth with its Prisma adapter for password hashing, transactional account creation and revocable PostgreSQL sessions. Roles come from the user record and business membership is checked separately. Demo identities are reserved, seeded with a locally generated password and denied during production sign-in and private session reads.
- Pin compatible stable Prisma 7.10.1 packages. Pin the CLI's transitive Effect dependency to the patched 3.22.6 release. The SQL migration includes PostgreSQL-specific integrity checks beyond the Prisma schema language.
- Support separate local development and test databases, secrets, TCP ports and data volumes. Keep development settings and native database storage ignored by Git. Docker Compose and native PostgreSQL/Redis use the same generated settings. Migrations can use an optional direct connection. Demonstration seeding is limited to local development and test databases.

## Phase 3 implementation decisions

- Registration creates a pending business and its membership in one transaction. An applicant gains an owner workspace and retains access to personal bookings. Only an administrator can approve or reject a pending registration.
- Serialize management writes per business in PostgreSQL. Validate the current membership before serving a retried command. Store the audit entry, result and domain changes in one transaction.
- Generate slots from the branch’s local calendar date, time zone and weekly hours. A holiday closes the branch. Manual blocks reserve their intervals until released. Superseded unsold inventory is retired so revised schedules can reuse the time while preserving historical references.

## Phase 4 implementation decisions

- Use a five-second Redis lease for admission and a configurable five-minute PostgreSQL hold. Bound a hold by appointment start. A deal cutoff controls entry into the hold. Subsequent changes in price leave the captured price and commission intact.
- Return the original receipt for a successful idempotent write. Expose current state through a customer-scoped booking read. A changed payload under the same key conflicts. Failed database transactions leave the key reusable.
- Reconcile due holds on the selected slot during reservation, on a due booking read, and through an independent local expiry command. Continuous mode scans every 15 seconds and resumes after interruptions. Phase 8 will schedule the same expiry logic using BullMQ.
- Permit cancellation of an unexpired temporary hold. A confirmed appointment follows the configured lead time. Cancelling a settled booking persists a refund-pending transition and outbox event for later settlement. Keep sold offers as historical records.
- Use UTC on every PostgreSQL application connection. The adapter sends UTC wall times without an offset. The database connection must interpret writes and return reads in the same time zone. Render appointment dates using the branch time zone.

## Phase 5 implementation decisions

- Treat an available service/resource interval as a marketplace result. Each card carries its branch, slot and current offer. PostgreSQL filters approved, active inventory and chooses the lowest-priced eligible deal. The landing preview, marketplace, listing availability and account suggestions share this query.
- Evaluate date filters in the branch time zone and price filters in integer paise. Compute straight-line distance from a manually selected centre or consented approximate coordinates using the Haversine formula. Stable ordering and a repeatable-read transaction keep each page consistent with its count.
- Give the Leaflet map the same page of offers as the list. Group co-located offers under a keyboard-accessible marker with individual appointment links. Browser tile requests occur only when the map is open. The list, marker data and distance filters work without street tiles.
- Store saved businesses under the existing user/business unique key. Scope reads and writes to the current session. Public results contain listing information only. The booking engine makes the final availability and price check when the customer reserves.

## Phase 6 checkout decisions

Use local simulation by default and the Juspay HyperCheckout hosted sandbox for merchant testing. Pin outbound requests to the sandbox host. Keep keys on the server and use a stable customer routing ID. Verify order, merchant, currency and frozen amount with the Order Status API before settlement. Browser returns and authenticated webhooks can both trigger the same verification.

Use one merchant order per reservation and one full-refund identifier per operation. A verified charge received after expiry is reversed while the original booking stays expired. Owner check-in opens 30 minutes before the appointment and closes at its end. QR codes contain only an opaque token, and the database stores its digest.

## Phase 7 — Recovery and pricing

- Automatic recovery is an owner opt-in. Every eligible confirmed cancellation releases inventory and applies the booking’s refund terms. Publication also requires an approved business, active inventory, sufficient lead time and a start inside the recovery window. Cancelling an unpaid hold only releases the hold.
- Apply the nearest qualifying time threshold, inclusive at its upper boundary. Without a qualifying rule, use the default discount. A fixed price bypasses time thresholds. Both modes respect the maximum discount and minimum price. Hide an offer when its floor exceeds the genuine listing price, or when a fixed price would violate current limits.
- Store integer paise. Round a calculated payable amount to the nearest paise, rounding halves up. Round the price required by a maximum-discount cap upward. For newly managed offers the original price is limited by both the publication-time regular price and the current catalogue price. Pre-existing deals keep their legacy prices.
- Save the business refund percentage and any explicit business cancellation deadline when the reservation is created. A blank deadline uses the existing platform setting. Default refunds are 100 percent. A zero refund needs no financial operation.

### Phase 8 — Durable notification delivery

- Use the PostgreSQL outbox as the durable source for event delivery and scheduled work. Use BullMQ for execution, stalled-job recovery and exponential retries. A dispatch lease covers the interval between committing a database claim and enqueuing a job.
- Intersect account preferences with the channels enabled on each waitlist at delivery time. Keep simulated email and WhatsApp receipts in PostgreSQL. Give legacy inbox items in-app visibility and default existing accounts to in-app delivery.
- Match the complete appointment window and the authoritative current price. Re-evaluate active deals when a waitlist is created or a held slot reopens. Apply one alert per deal and waitlist across price changes and replay.

### Phase 9 — Real-time views

- Deliver invalidations over the existing Node web server and the local PostgreSQL notification channel. Pin the PostgreSQL driver for the dedicated listener. All web processes receive committed outbox signals, including writes originating in the worker.
- Use database-backed rereads for initial connection and recovery. A missed signal requires only the latest authorized view. Live delivery has no independent durable cursor or replay queue.
- Separate public, recipient and owner subscriptions. Derive the recipient from the authenticated session, revalidate access during delivery and keep booking IDs, user IDs, dates, prices and notification contents out of browser event frames.

### Phase 10 — Reporting basis and administrative controls

- Use appointment dates for the statement so owners can reconcile the same inventory in the calendar. Apply refunds to the originating appointment cohort and preserve the frozen commission rate. A completed ₹900 booking at 10% yields ₹90 platform commission and ₹810 business earnings before other expenses.
- Measure slot occupancy using exclusive bookable intervals. Exclude blocked and retired intervals from capacity. Count recovered revenue only for replacement deals with a source booking. Manual discounted offers still contribute to general revenue and deal conversion.
- Use the existing cancellation and refund transitions for eligible owner calendar cancellations. Scope the booking to the selected business and record the owner as actor. Keep dispute resolution, user suspension and business suspension auditable and independent of monetary settlement.

### Phase 11 — Presentation and motion

- Server-render appointment prices, booking steps and report values in their final state. GSAP runs the landing entrance only when the visitor permits motion and reverts it if their preference changes. CSS handles short feedback on updated values, dialogs and confirmation.
- Use the platform theme for the simulated payment sheet and chart tooltip. Keep the checkout’s orange accent in both themes, show currency and percentage units on chart axes, and retain the daily statement for exact values.
