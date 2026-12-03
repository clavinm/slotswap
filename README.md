# SlotSwap

SlotSwap helps customers find discounted appointments in Mangaluru. The current implementation includes the landing page, category guide, account registration, sign-in, and database-backed customer, business owner and admin workspaces. The featured court session is an illustration. Booking mutations are scheduled for Phase 4.

## Run locally

Use Node 26.13.1 and npm 11.20.0 from the repository root. With PostgreSQL 17 (including btree_gist) and Redis installed and their binaries on PATH, run:

```sh
npm ci
npm run local:start
npm run db:migrate
npm run db:seed
npm run dev
```

Open [SlotSwap](http://localhost:3000) and select **Workspaces**. Use **Create a customer account** to register. Existing users are directed to their own workspace. Stop the web server with Ctrl+C. Run `npm run local:stop` to stop native data services while retaining their data in the ignored .slotswap-local directory.

For Docker Compose, replace `npm run local:start` with the following two commands. Use one infrastructure option per environment.

```sh
node scripts/local-env.mjs
docker compose up -d --wait
```

Use `docker compose stop` to stop the containers. The database volume persists across restarts.

### Development accounts

| Role | Email | Workspace |
| --- | --- | --- |
| Customer | customer@demo.slotswap.test | Recent bookings |
| Business owner | owner@demo.slotswap.test | Assigned business |
| Second business owner | partner@demo.slotswap.test | Other demo businesses |
| Administrator | admin@demo.slotswap.test | Pending registrations |

Use the generated **DEMO_PASSWORD** value from your private root .env file for these accounts. Running the seed applies that password to the fictional accounts. Production mode rejects demo sessions. Registration always creates a customer. Slot times are stored in UTC and rendered in Asia/Kolkata.

### Register and manage a business

From the customer workspace, choose **Register a business** and submit its name. An administrator reviews the application in **Pending registrations**. Once approved, the owner opens the business from **Your businesses**, adds a branch, creates a service and a compatible resource, and sets the branch’s weekly opening hours. A resource can have a category, capacity, HTTPS image links and a price override. Owners can still open their personal bookings.

In **Slot calendar**, choose a branch and day, then generate slots for the selected service and resource. Holidays close the whole branch. Generation includes only complete future sessions inside the opening hours. Repeating generation fills gaps and preserves existing slots and manual blocks. Changes that would invalidate held or booked appointments return a conflict. Schedule edits retire invalid available slots and withdraw their active deals.

### Configuration

The local setup command creates .env with owner-only permissions on first use. [.env.example](.env.example) lists the keys. Runtime requires DATABASE_URL, REDIS_URL, BETTER_AUTH_URL (the exact web origin, without a trailing slash) and BETTER_AUTH_SECRET (at least 32 characters). Optional DIRECT_DATABASE_URL supplies the migration connection when the application uses a pooler. Hosted configuration requires a TLS-enabled database, TCP Redis with TLS and an HTTPS app origin. Keep all credentials server-side. Local seeding requires DEMO_PASSWORD. The other example keys configure Compose ports, credentials and project isolation.

### Verification

Create a separate test environment. It has its own PostgreSQL database named slotswap_test, Redis process, ports and credentials.

```sh
node scripts/local-env.mjs --test
node --env-file=.env.test scripts/native-services.mjs start --test
```

For Compose, use `docker compose --env-file .env.test up -d --wait` in place of the second command. The following shell block loads the generated test settings for the duration of the checks.

```sh
(
  set -ea
  . ./.env.test
  set +a
  npm run db:migrate
  npm run db:seed
  npm test
  npm run lint
  npm run format:check
  npm run typecheck
  npm run build
  npx playwright install chromium
  npm run test:e2e
)
```

With Google Chrome installed, use `PLAYWRIGHT_CHANNEL=chrome npm run test:e2e` in place of the last two commands. Playwright starts and stops the production build at 127.0.0.1:3478. Tests create fictional users in the dedicated test database. To stop native test services use `node --env-file=.env.test scripts/native-services.mjs stop --test`.

### API entry points

| Method | Path | Behavior |
| --- | --- | --- |
| POST | /api/auth/sign-up/email | Register with name, email and password of 12–128 characters. |
| POST | /api/auth/sign-in/email | Authenticate with email and password and set the session cookie. |
| GET | /api/auth/get-session | Return the current user's public account fields, or null. |
| POST | /api/auth/sign-out | Revoke the session and clear its cookie. |
| GET | /api/businesses/{id}/workspace | Read a business and its branches as an owner with a matching membership. |
| POST | /api/businesses | Submit a business name for admin review and create its owner membership. |
| POST | /api/admin/businesses/{id}/review | Review a pending registration with status APPROVED or REJECTED. |
| POST | /api/businesses/{id}/manage | Update the approved business’s branches, catalog, calendar or slots. |
| GET | /api/health | Return PostgreSQL and Redis availability. HTTP 503 indicates a degraded dependency. |

Auth writes use JSON, same-origin cookies and an Origin header matching BETTER_AUTH_URL. Private workspaces validate the current session server-side.

Business writes require a current session, matching Origin and a UUID in the Idempotency-Key header. Reuse the same key and body when retrying. A changed body with the same key returns HTTP 409. For example, send the following body to the management endpoint, substituting the three IDs and the desired local date.

```json
{
  "action": "slots.generate",
  "branchId": "<branch UUID>",
  "serviceId": "<service UUID>",
  "resourceId": "<resource UUID>",
  "date": "2027-01-15"
}
```

The response includes the number of newly created slots. See the [validated command fields](apps/web/src/features/business/contracts.ts) for the other management operations.

## Design system

Global theme, typography and layout tokens live in apps/web/src/app/globals.css. Shared shadcn/ui components use Radix primitives. DM Sans, Barlow Condensed and the [tennis photograph](https://images.unsplash.com/photo-1554068865-24cecd4e34b8) are served locally.

See the [project status](PROJECT_STATUS.md), [architecture](ARCHITECTURE.md) and [roadmap](PROJECT_PLAN.md).
