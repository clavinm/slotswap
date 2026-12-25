# SlotSwap

SlotSwap helps customers find discounted appointments in Mangaluru. The current implementation includes the landing page, category guide, account registration, sign-in, and database-backed customer, business owner and admin workspaces. The featured court offer and marketplace read current inventory from PostgreSQL. Customers can reserve available appointments, see their hold expiry and cancel from their workspace.

The native [Flutter app](apps/mobile/README.md) reads the same venues, account and bookings as the web app.

## Run locally

Use Node 26.13.1 and npm 11.20.0 from the repository root. With PostgreSQL 17 (including btree_gist) and Redis installed and their binaries on PATH, run:

```sh
npm ci
npm run local:start
npm run db:migrate
npm run dev
```

In a second terminal, run `npm run worker` for waitlist alerts and background processing.

Open [SlotSwap](http://localhost:3000) and open the account menu and select **Workspaces**. Use **Create a customer account** to register. Existing users are directed to their own workspace. Stop the web server with Ctrl+C. Run `npm run local:stop` to stop native data services while retaining their data in the ignored .slotswap-local directory.

After an update changes the Prisma schema, run `npm run db:generate` and `npm run db:migrate`, then restart any running web server and reservation worker. Long-running processes keep their previously loaded Prisma client.

For Docker Compose, replace `npm run local:start` with the following two commands. Use one infrastructure option per environment.

```sh
node scripts/local-env.mjs
docker compose up -d --wait
```

Use `docker compose stop` to stop the containers. The database volume persists across restarts.

### Set up an administrator

Create an account at [Sign in](http://localhost:3000/sign-in) with your own email and password. From the repository root, grant administrator access to that account in the database configured by `.env`.

```sh
npm run admin:grant -- your-email@example.com
```

Sign in again at [Sign in](http://localhost:3000/sign-in) with the same password, then open [Admin workspace](http://localhost:3000/workspace/admin). Use separate accounts for the administrator, the business owner and the customer that will book appointments. The command revokes existing sessions when it changes the account role.

New databases start with no bookings or businesses. Use `npm run db:seed` only for a dedicated test or demonstration database. Existing records stay in their database.

### Register and manage a business

From the customer workspace, choose **Register a business** and submit its name. An administrator reviews the application in **Pending registrations**. Once approved, the owner opens the business from **Your businesses**, adds a branch, creates a service and a compatible resource, and sets the branch’s weekly opening hours. A resource can have a category, capacity, HTTPS image links and a price override. Owners can still open their personal bookings.

In **Slot calendar**, choose a branch and day, then generate slots for the selected service and resource. Holidays close the whole branch. Generation includes only complete future sessions inside the opening hours. Repeating generation fills gaps and preserves existing slots and manual blocks. Changes that would invalidate held or booked appointments return a conflict. Schedule edits retire invalid available slots and withdraw their active deals.

### Explore the customer marketplace

Open [the marketplace](http://localhost:3000/marketplace). Search by business, service, resource or neighbourhood. Narrow results by category, price in rupees, minimum discount, branch-local date and radius. Choose a neighbourhood, enter coordinates manually or select **Use my location**. The browser asks permission on that action and rounds the coordinates to three decimals. Filter state travels in the URL.

Switch to **Map** to view the current results on an attributed Leaflet map. Each marker lists the openings at that location. Public street tiles are requested on demand and depend on internet access. The results list remains usable offline from the tile provider. [OpenStreetMap tile policy](https://operations.osmfoundation.org/policies/tiles/)

Select **View slot** to see the price, current deal, branch services, facilities, hours and customer reviews. Owners can add HTTPS facility images through the resource editor. Sign in to reserve or save the business. **My bookings** includes upcoming, past and cancelled bookings, saved businesses, existing waitlists, notifications and display-name settings.

### Owner reports and platform administration

Open a business from the owner workspace to see its revenue statement. Choose the first and last appointment dates in IST or use the default last 30 days. Switch the daily chart between net revenue, occupancy and cancellations. Expand **Daily commission statement** for exact amounts, and use **Slot calendar** to inspect one day or seven consecutive days by resource and slot state. Eligible bookings can be cancelled from their calendar details.

The administrator workspace includes platform totals, registration reviews, searchable account and business directories, categories, commission settings, a booking and payment ledger, disputes, audit records, system events and worker health. Suspending an account revokes its sessions. Suspending a business removes its published inventory from discovery. Changing the commission updates future reservations. Existing reservations retain their snapshot.

Customers can report an issue from **Checkout and ticket** and read the administrator’s resolution on the same booking. Dispute resolution records a response. Monetary adjustments use the booking and refund workflow.

### Live availability and calendars

Keep a marketplace listing open in one browser and its business calendar open in another. Reserving, confirming, cancelling or expiring a slot updates both views automatically. Published offers, withdrawals and pricing changes update open search results. Customers see a link to their inbox when a new in-app notification arrives.

The existing web server serves `/api/events` over Server-Sent Events. It opens a dedicated PostgreSQL session while browsers are connected. When using a transaction pooler for `DATABASE_URL`, set `DIRECT_DATABASE_URL` to a session-capable database endpoint. The local setup configures this automatically. A reverse proxy must allow streaming responses and idle connections between 15-second heartbeats. Reconnecting browsers fetch the current view, including changes made while they were offline.

### Reserve an appointment

Sign in to the customer workspace and select **Reserve slot** under **Available appointments**. The receipt shows the price and the local time when the hold ends. A hold lasts five minutes or until the appointment starts, whichever comes first. Use **Cancel reservation** in recent bookings to release it early.

The background worker reconciles holds, deals and payments on startup and every 15 seconds. A new reservation attempt also reclaims an overdue hold. Run `npm run bookings:expire` for a one-time maintenance pass.

### Waitlists and notification delivery

Open **My bookings → Create a waitlist**. Choose a category, locality, time window in IST and maximum price. You can limit a request to a business or resource. A matching alert links directly to the appointment and its current availability. Use **Leave waitlist** to end a request.

**Notification preferences** controls the channels available to your account. Each waitlist can narrow these further. In-app delivery is enabled by default. Email and WhatsApp are local simulations with database delivery receipts. The inbox shows unread counts, creation times and read state across sessions.

Keep `npm run worker` running alongside the web server. The admin workspace shows its heartbeat, queue counts and recent exhausted events. Each event has up to four attempts with 1, 2 and 4 second retry delays. Logs identify failed jobs by ID and attempt. A restarted worker reclaims stalled jobs and requeues overdue PostgreSQL events. New in-app alerts appear automatically. Marking an alert read updates other open inbox tabs.

The pooled database session uses UTC. The upgrade migration recognizes legacy local inventory from its deterministic demo identifiers and restores the intended UTC instants. Verify time-zone provenance separately before applying the upgrade to an imported or unseeded legacy installation.

Optional server settings are `BOOKING_HOLD_MINUTES` (default 5, range 1–60), `BOOKING_COMMISSION_BPS` (default 1000, or 10%) and `BOOKING_CANCEL_LEAD_MINUTES` (default 0, allowing confirmed cancellations until the appointment starts). Cancelling a settled reservation queues the refund due under its booking terms. The same worker also processes delayed local payments, sandbox status checks and pending refunds.

### Recover cancelled appointments

Open **Cancellation recovery** on an approved business’s dashboard. In **Recovery settings and pricing rules**, choose whether to publish replacement offers, set the lead time and maximum recovery window, and configure discounts, floors, cancellation deadlines and refunds. Automatic publishing starts disabled. The initial thresholds are 10% within 24 hours, 20% within 12 hours, 30% within 6 hours, 45% within 2 hours and 60% within 30 minutes.

Use **Pricing simulator** with the regular price and minutes until start. To publish manually, select the branch and date in **Slot calendar**, then open **Manage offers for the selected calendar day**. Leave fixed price empty for the saved pricing rules. A published offer becomes visible in the marketplace until its cutoff or reservation. The customer’s accepted price stays frozen during the hold. The existing expiry worker processes stale offers and due refunds.

Owner commands use `POST /api/businesses/{businessId}/manage` with the owner session, matching origin and a UUID `Idempotency-Key`. For example, `{"action":"price.preview","original":20000,"remaining":120,"fixed":null}` returns `{"message":"Estimated price ₹110 · Savings ₹90"}` under the initial rules. Monetary API fields use paise and discount rates use basis points.

### Test checkout and check-in

Reserve an appointment, open **Checkout and ticket** in your booking history, review the frozen total and accept the terms. Select **Open test checkout**, review the venue, appointment and bill, choose a simulated UPI app, card, wallet, bank or online payment, then confirm the displayed amount. The local checkout API also accepts a test scenario for failure, pending, duplicate and delayed callback checks. The delayed callback is due after ten seconds. Use **Check payment status** or leave the worker running. A pending simulated charge also has a manual completion control.

A confirmed booking shows its receipt, directions and a QR code. An assigned owner can scan the QR with a keyboard scanner or paste its code into **Ticket check-in** in the business dashboard. Check-in opens 30 minutes before the appointment and closes at its end. Each ticket can be used once.

### Razorpay checkout

Set `PAYMENT_GATEWAY=razorpay`, `RAZORPAY_KEY_ID` and `RAZORPAY_KEY_SECRET` in the ignored root `.env`. Run the database migration and restart the web server and worker. This adapter accepts Razorpay test credentials.

Web and mobile use the SlotSwap bill and reservation screens, then hand off payment method selection to Razorpay. SlotSwap verifies the payment against the saved link and amount before issuing the ticket. Razorpay requires links to be valid for at least 15 minutes. The worker cancels the link when the shorter SlotSwap hold closes and reconciles any payment already captured. [Razorpay Payment Links](https://razorpay.com/docs/api/payments/payment-links/create-standard/)

### Juspay HyperCheckout sandbox

1. Obtain a SlotSwap merchant ID and client ID from Juspay and generate the merchant API key under **Payments → Settings → Security** in the [sandbox dashboard](https://sandbox.portal.juspay.in/). [Juspay integration prerequisites](https://juspay.io/in/docs/hyper-checkout/web/overview/pre-requisites) Put them in the ignored root `.env` as `JUSPAY_API_KEY`, `JUSPAY_MERCHANT_ID` and `JUSPAY_CLIENT_ID`. Set `PAYMENT_GATEWAY=juspay-sandbox`.
2. Serve the test app on a reachable HTTPS origin. Set `JUSPAY_PUBLIC_ORIGIN` and `BETTER_AUTH_URL` to that origin without a trailing slash. Register the return endpoint `/api/payments/juspay/return` in your merchant setup where required.
3. Configure the sandbox dashboard to send order and refund webhooks to `/api/payments/webhook` on the same origin. Configure matching HTTP Basic credentials in the dashboard and the server-only `JUSPAY_WEBHOOK_USERNAME` and `JUSPAY_WEBHOOK_PASSWORD` settings. Restart the app and reservation worker after changing settings.
4. Make a new reservation and choose **Continue to Juspay sandbox**. Use the test instrument supplied for your merchant. After return, check the receipt and booking history. Cancel an eligible test booking and check its refund after the worker runs.

The adapter sends API calls exclusively to the Juspay sandbox. Switching to real payments requires a separate production configuration and verification. The local simulation and automated test suite work without a merchant account. Provider setup references are the [Session API](https://juspay.io/in/docs/hyper-checkout/web/base-sdk-integration/session), [Order Status API](https://juspay.io/in/docs/hyper-checkout/web/base-sdk-integration/order-status-api), [webhooks](https://docs.juspay.io/hyper-checkout/web/base-sdk-integration/webhooks) and [Refund Order API](https://juspay.io/in/docs/hyper-checkout/web/base-sdk-integration/refund-order-api).

### Configuration

The local setup command creates .env with owner-only permissions on first use. [.env.example](.env.example) lists the keys. Runtime requires DATABASE_URL, REDIS_URL, BETTER_AUTH_URL (the exact web origin, without a trailing slash) and BETTER_AUTH_SECRET (at least 32 characters). DIRECT_DATABASE_URL supplies the migration and live-listener connection when the application uses a transaction pooler. Hosted configuration requires a TLS-enabled database, TCP Redis with TLS and an HTTPS app origin. Keep all credentials server-side. Local seeding requires DEMO_PASSWORD. The other example keys configure Compose ports, credentials and project isolation.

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

With Google Chrome installed, use `PLAYWRIGHT_CHANNEL=chrome npm run test:e2e` in place of the last two commands. Playwright starts and stops the production build at 127.0.0.1:3478. Tests create fictional users in the dedicated test database. The contention suite also starts a second local production server on port 3479. Run just that suite with `npm run test:concurrency` under the same test environment after building. To stop native test services use `node --env-file=.env.test scripts/native-services.mjs stop --test`.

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
| POST | /api/bookings/reserve | Reserve a future slot, optionally at the price of a specified active deal. |
| GET | /api/bookings/{id} | Read the signed-in customer’s current booking status, frozen price and expiry. |
| POST | /api/bookings/{id}/cancel | Cancel an eligible personal reservation. Send an empty JSON object. |
| GET | /api/marketplace | Public, paginated appointment results with total, current page and page count. |
| POST | /api/favourites | Set the signed-in customer’s saved state using businessId and saved. |
| POST | /api/account | Update the current user’s display name. |
| POST | /api/waitlists | Join or leave a personal waitlist. |
| POST | /api/notifications | Update personal delivery preferences or mark an inbox item as read. |
| GET | /api/events | Stream marketplace, signed-in feed, personal or business updates. Only the business scope takes a businessId. |
| GET | /api/business/analytics | Read a business report for the current owner. Requires businessId and accepts inclusive from/to dates. |
| GET | /api/admin/analytics | Read the platform report as an administrator for the same date filters. |
| POST | /api/admin/manage | Set commission, update business or user status, create or rename a category, or resolve a dispute. |
| POST | /api/disputes | Report an issue on a booking belonging to the signed-in customer. |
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

Booking writes use the same cookie, Origin and UUID header conventions. A reservation body accepts `slotId`, an optional `dealId` and an optional integer `expectedPricePaise`. Supplying the displayed price prevents a changed price from being accepted. The response includes the booking ID, status, price and commission in paise, commission rate in basis points and the UTC expiry. Replaying a successful request returns its original receipt. Use GET to check its current status. A competing or stale offer returns HTTP 409. A dependency interruption returns HTTP 503 and the same request can be retried.

The marketplace accepts `q`, `category`, `min`, `max`, `discount`, `date`, `location`, `lat`, `lng`, `radius`, `sort` and `page`. Prices in the query string are rupees. Result prices are integer paise. Radius is in kilometres. Sort options are `soonest`, `price`, `discount` and `distance`. Invalid filters return HTTP 400. Favourites and account writes use the same session, origin and idempotency-key requirements as business writes.

## Hosted demo

The Vercel project runs the Next.js app from `apps/web`. Its free Neon and Redis resources belong to the separate `slotswap_demo` environment. The demo uses simulated payments and one customer account. Keep `SLOTSWAP_HOSTED_DEMO_OTP` in the deployment environment.

Run `npm run worker:hosted-demo` from the repo root during testing. It uses the private `.env.hosted-demo` file. Stop it with Ctrl+C when the session is over to conserve the free Redis and Postgres quotas. Run `npm run db:seed:hosted-demo` to add the next seven days of fictional openings.

For a test APK, set `SLOTSWAP_API_ORIGIN=https://slotswap-demo.vercel.app` and `SLOTSWAP_ALLOW_DEMO_SIGN_IN=true` with Flutter's `--dart-define` flags. The second flag lets the app enter the demo number. The server verifies the code.

## Design system

The web app serves Manrope and its category photographs locally. Theme tokens live in `apps/web/src/app/globals.css`, with responsive layouts in `product.css`. Shared controls use Radix primitives. See the [design system](DESIGN_SYSTEM.md), [component guidelines](COMPONENT_GUIDELINES.md) and [visual QA report](UI_QA_REPORT.md).

See the [project status](PROJECT_STATUS.md), [architecture](ARCHITECTURE.md) and [roadmap](PROJECT_PLAN.md).

## Marketplace search

For intelligent text and recorded voice search, see [search setup and deployment](SEARCH_ARCHITECTURE.md), [API contracts](SEARCH_API_DOCUMENTATION.md) and the [verification report](SEARCH_TEST_REPORT.md).
