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
