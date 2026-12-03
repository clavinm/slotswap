# SLOTSWAP — COMPLETE FULL-STACK PRODUCT DEVELOPMENT MASTER PROMPT

## 1. Your role

Act as a senior full-stack software engineer, software architect, database engineer, UI/UX designer, DevOps engineer, QA engineer and technical product manager.

Your responsibility is to design, implement, test and document a complete working application named SlotSwap.

Do not create a superficial frontend prototype. Build a functional, scalable, secure application with real backend operations and persistent database storage.

Work independently through the development phases defined in this document.

Whenever a reasonable technical decision can be made without user input, make it, document it and proceed. Only request user input when blocked by credentials, permissions or a genuinely essential product decision.

---

## 2. Product vision

SlotSwap is a marketplace for cancelled appointments, unused reservations and expiring time slots.

Appointment-based businesses lose revenue when customers cancel bookings or when available slots remain unsold.

SlotSwap solves this problem by allowing businesses to publish unused time slots at discounted prices and enabling nearby customers to discover and book them instantly.

Example:

- A football turf normally costs ₹1,500 per hour.
- A customer cancels their 7 PM reservation.
- The business publishes that slot on SlotSwap for ₹900.
- Nearby interested customers receive notifications.
- Another customer books the available slot.
- The business recovers revenue.
- SlotSwap records a platform commission.

The platform should support both cancelled appointments and regularly available discounted slots.

Initially target the Indian market, with Mangaluru, Karnataka, as the fictional launch city for demonstration purposes.

Use INR as the default currency and Asia/Kolkata as the default business timezone. Store timestamps in UTC.

---

## 3. Supported business categories

Implement a flexible category architecture supporting:

- Football turfs
- Cricket turfs
- Badminton courts
- Tennis courts
- Pickleball courts
- Salons
- Spas
- Gaming centres
- Photography studios
- Coworking spaces
- Meeting rooms
- Fitness studios
- Restaurants
- Hotels

Do not hardcode the entire booking architecture specifically for football courts.

Different businesses should have different services, resources, durations, operating hours and booking policies.

For the initial MVP, fully implement sports courts, salons and gaming centres. Other categories may use the same configurable resource architecture where appropriate.

---

## 4. Product constraints

The initial application must be possible to develop and demonstrate without purchasing paid subscriptions.

Requirements:

- Use free and open-source development libraries.
- Use free-tier database infrastructure where available.
- Support completely local development.
- Do not require paid AI APIs.
- Do not require Exotel or ElevenLabs.
- Do not require a real payment gateway.
- Implement simulated payment processing.
- Provide mock notification adapters.
- Do not require purchasing a domain.
- Do not enable automatic billing or paid cloud resources.
- Use fictional businesses and customer data.
- Avoid services that require payment details for the core demo.

Future commercial integrations must be modular and replaceable.

---

## 5. Technology stack

### Frontend

- Next.js with App Router
- React
- TypeScript with strict mode
- Tailwind CSS
- shadcn/ui
- Lucide React icons
- GSAP for premium animations
- React Hook Form
- Zod
- TanStack Query where appropriate
- Zustand for limited client-side state
- Recharts for analytics
- Leaflet and OpenStreetMap-compatible mapping

### Backend

- Next.js Route Handlers
- Node.js runtime
- TypeScript
- REST API architecture
- Modular service and repository layers
- Zod validation
- Structured logging

### Database

- PostgreSQL
- Neon PostgreSQL for hosted development
- Local PostgreSQL as an alternative
- Prisma ORM
- Database migrations
- Database constraints
- PostgreSQL transactions

### Redis

Use Redis for:

- Distributed locking
- Temporary booking reservations
- TTL-based reservation expiry
- Rate limiting
- Caching
- Event coordination where appropriate

Support local Redis through Docker.

If the selected hosted Redis provider only supports REST and is incompatible with BullMQ or other required features, use local Redis or an appropriate compatible provider.

### Background processing

- BullMQ
- Redis-backed worker process
- Scheduled expiry jobs
- Notification processing
- Price update jobs
- Booking reconciliation jobs

### Real-time communication

Use Server-Sent Events or Socket.IO depending on deployment compatibility.

If Socket.IO requires a persistent server, implement it in a separate Node.js service instead of assuming serverless Next.js functions can maintain persistent socket connections.

### Authentication

- Auth.js or another suitable open-source authentication library
- Secure password hashing
- Role-based access control
- Server-side session validation

### Testing

- Vitest
- React Testing Library
- Playwright
- k6 or a Node.js concurrency testing script

### Development infrastructure

- Git
- GitHub
- Docker Compose
- ESLint
- Prettier
- GitHub Actions

Use currently compatible stable package versions. Verify official documentation when necessary. Do not invent package APIs.

---

## 6. Application architecture

Create a modular application with clear boundaries.

Suggested directory structure:

```text
slotswap/
  apps/
    web/
      src/
        app/
        components/
        features/
        hooks/
        lib/
        server/
          services/
          repositories/
          middleware/
        types/
    worker/
  packages/
    database/
    shared/
    config/
  prisma/
  scripts/
  tests/
  docs/
  docker-compose.yml
  .env.example
  README.md
  PROJECT_PLAN.md
  PROJECT_STATUS.md
  ARCHITECTURE.md
  DECISIONS.md
```

Use a monorepo only if it adds practical value. A well-organized single application with a separate worker is also acceptable.

Do not introduce unnecessary microservices.

Maintain separation between:

- User interface
- Authentication
- Business logic
- Database operations
- Background jobs
- External integrations
- Payment processing
- Notification services

Controllers and route handlers must remain thin.

Complex business operations should reside in reusable service modules.

---

## 7. User roles

Implement three primary roles.

### CUSTOMER

Customers can:

- Register and log in.
- Explore businesses.
- Browse available deals.
- Filter by category, price, date and location.
- View business details.
- View real-time slot availability.
- Reserve a slot temporarily.
- Complete simulated payments.
- View booking confirmations.
- Cancel eligible bookings.
- Join waitlists.
- Save favourite businesses.
- Receive in-app notifications.
- View booking history.
- Access QR booking tickets.
- Submit reviews after completed bookings.

### BUSINESS OWNER

Business owners can:

- Create and manage businesses.
- Add business branches.
- Create services and bookable resources.
- Configure operating hours.
- Configure holidays and unavailable dates.
- Generate appointment slots.
- Manage regular bookings.
- Publish discounted deals.
- Configure cancellation policies.
- Enable automatic cancellation listings.
- Configure dynamic pricing rules.
- Manage customer appointments.
- View waitlists.
- Check in customers.
- View revenue analytics.
- View commission statements.
- Manage business settings.

### PLATFORM ADMIN

Platform administrators can:

- View platform-wide statistics.
- Manage users and businesses.
- Approve or reject business registrations.
- Suspend inappropriate or fraudulent listings.
- Manage categories.
- Configure platform commissions.
- Monitor bookings and payments.
- Review dispute reports.
- View system health indicators.
- Access audit logs.
- Review background job failures.

Enforce permissions server-side. Hiding a UI button is not sufficient authorization.

---

## 8. Multi-tenant architecture

Every business must have its own isolated workspace.

A business owner must never be able to access another business's private data by modifying an API URL, resource ID or request payload.

Implement:

- Business memberships
- Business ownership
- Tenant-aware queries
- Resource ownership validation
- Role-based authorization
- Audit logs
- Branch-level data organization

Support multiple branches under one business.

Allow future expansion to staff roles such as manager and receptionist.

Test cross-tenant access attempts.

---

## 9. Database design

Design a normalized PostgreSQL database.

Include models for:

- User
- Session
- Account
- Business
- BusinessMembership
- BusinessBranch
- Category
- Service
- Resource
- OperatingHour
- BusinessHoliday
- Slot
- Deal
- Booking
- BookingStatusHistory
- Payment
- Refund
- PricingRule
- Waitlist
- Notification
- Favourite
- Review
- CheckIn
- Commission
- AuditLog
- IdempotencyRecord
- OutboxEvent

Add additional models only when justified.

### Core model relationships

Business has many branches.

Branch has many resources and services.

Resource represents a physical or virtual bookable unit, such as:

- Football court
- Badminton court
- Salon chair
- Gaming station
- Meeting room

Each resource can have availability slots.

A deal represents a discounted offer associated with an available slot.

A booking represents a customer's reservation.

### Database requirements

- Use UUIDs or another appropriate unique identifier.
- Use foreign keys.
- Use unique constraints.
- Add relevant indexes.
- Store timestamps in UTC.
- Use integer paise or a suitable fixed-precision decimal representation for monetary values.
- Never use floating-point arithmetic for financial calculations.
- Prevent conflicting active bookings.
- Prevent duplicate slots for the same resource and time.
- Support soft deletion where historical records must be retained.
- Maintain booking status history.
- Preserve booking price snapshots.

If variable-duration bookings are supported, prevent overlapping intervals using appropriate PostgreSQL constraints or transactional locking. Exact slot uniqueness alone is not sufficient for interval overlaps.

Generate an entity relationship diagram and document all important relationships.

---

## 10. Booking state machine

Implement an explicit booking state machine.

Booking statuses:

- PENDING
- RESERVED
- PAYMENT_PENDING
- CONFIRMED
- CANCELLED
- EXPIRED
- COMPLETED
- REFUND_PENDING
- REFUNDED

Slot statuses:

- AVAILABLE
- HELD
- BOOKED
- BLOCKED

Deal statuses:

- DRAFT
- ACTIVE
- SOLD
- EXPIRED
- WITHDRAWN

Do not allow arbitrary status updates.

Every transition must be validated in the service layer.

Maintain status history and audit records.

Example valid flow:

AVAILABLE slot → temporary reservation → payment pending → confirmed booking → completed booking.

Example cancellation flow:

Confirmed booking → cancellation validation → refund calculation → cancelled booking → available slot → optional discounted deal.

Keep booking status, slot status, payment status and deal status consistent through database transactions and reconciliation jobs.

---

## 11. Core booking engine

Build a reliable booking engine that prevents double bookings even when many customers attempt to book the same slot simultaneously.

Required booking workflow:

1. Customer selects a slot or deal.
2. Server validates availability and current pricing.
3. Server checks whether the request is duplicated.
4. Acquire a short-lived Redis distributed lock for the resource or slot.
5. Open a PostgreSQL transaction.
6. Verify slot availability inside the transaction.
7. Create a temporary booking reservation.
8. Persist reservation expiry time.
9. Mark the slot as held.
10. Commit the transaction.
11. Release the distributed lock safely.
12. Return the reservation and expiry time.
13. Customer completes simulated checkout.
14. Server validates the payment result.
15. Confirm the booking in a database transaction.
16. Mark the slot as booked.
17. Mark the associated deal as sold.
18. Publish a booking-confirmed event.
19. Update connected clients.
20. Generate the booking confirmation.

Use a configurable temporary reservation duration, initially five minutes.

### Concurrency requirements

Implement:

- Redis SET NX with expiry or equivalent reliable lock semantics.
- Unique lock ownership tokens.
- Atomic compare-and-delete lock release.
- PostgreSQL transactional protection.
- Database-level conflict prevention.
- Idempotency keys.
- Safe retries.
- Race condition protection.
- Reservation expiration.
- Duplicate payment callback handling.

Redis must not be the sole guarantee against double bookings.

The database must remain the authoritative source of booking consistency.

If a Redis lock expires unexpectedly, database protection must still prevent conflicting bookings.

Never hold a distributed lock throughout the entire customer checkout process.

Create a short-lived lock for the critical database operation and persist the reservation separately.

---

## 12. Reservation expiry and recovery

Implement a background worker responsible for expiring abandoned reservations.

When a reservation expires:

- Verify that it has not already been confirmed.
- Mark the booking as expired.
- Release the associated slot if eligible.
- Reactivate the deal if it has not expired.
- Notify connected clients.
- Record the event.

Do not rely exclusively on Redis expiration notifications.

Persist expiresAt in PostgreSQL.

Implement a periodic reconciliation process to recover expired reservations even when the application or worker has restarted.

Handle races between payment confirmation and expiration transactionally.

---

## 13. Cancellation and automatic deal publishing

Business owners can configure whether cancelled bookings become marketplace deals.

Settings should include:

- Enable automatic deal publishing
- Default discount percentage
- Minimum acceptable price
- Minimum lead time
- Maximum booking window
- Customer cancellation deadline
- Refund rules

When a customer cancels an eligible booking:

1. Validate cancellation eligibility.
2. Update the booking status.
3. Calculate the applicable simulated refund.
4. Release the slot.
5. Check automatic deal publishing rules.
6. Generate a discounted deal if eligible.
7. Publish the deal.
8. Find matching waitlist customers.
9. Create notifications.
10. Update the marketplace in real time.

Use transactions and an outbox mechanism where appropriate to avoid inconsistencies between database changes and background events.

Prevent the same cancelled booking from creating multiple deals.

---

## 14. Dynamic pricing engine

Implement a deterministic, configurable rule-based pricing engine.

Initial example:

- More than 24 hours remaining: original or configured listing price.
- Within 24 hours: 10% discount.
- Within 12 hours: 20% discount.
- Within 6 hours: 30% discount.
- Within 2 hours: 45% discount.
- Within 30 minutes: 60% discount.

These are default example rules only.

Business owners must be able to change rules.

Requirements:

- Minimum price protection.
- Maximum discount limit.
- Configurable thresholds.
- Enable or disable automatic pricing.
- Allow fixed-price deals.
- Display original price, current price and savings.
- Automatically expire deals after the booking cutoff.
- Never produce negative prices.
- Never create artificial discounts using misleading original prices.

Compute the authoritative price on the server.

When a customer successfully creates a temporary reservation, preserve the price in a booking snapshot until that reservation expires.

A scheduled worker may update cached marketplace prices, but the final checkout price must always be validated server-side.

Provide a pricing simulator inside the business dashboard.

Do not require machine learning in the MVP.

---

## 15. Smart waitlist system

Customers should be able to create waitlist preferences.

Fields:

- Business category
- Preferred business
- Preferred location
- Preferred date
- Preferred start and end time
- Maximum price
- Optional resource preference
- Notification preference

When a matching deal becomes available:

1. Retrieve potentially matching waitlists.
2. Validate location, category, time and price.
3. Create matching notifications.
4. Publish notification events.
5. Avoid sending duplicate alerts for the same deal and waitlist.

Customers must still complete the normal reservation flow.

Joining a waitlist does not guarantee availability.

Implement basic matching using deterministic rules and indexed database queries.

Document how future geographic or machine-learning recommendations could extend the system.

---

## 16. Notification system

Create a modular notification service.

Initially support:

- In-app notifications
- Real-time browser notifications
- Simulated email notifications
- Simulated WhatsApp notifications

Notification types:

- Matching slot available
- Booking confirmed
- Reservation expiring
- Booking cancelled
- Refund processed
- Appointment reminder
- Deal price reduced
- Business approval
- Customer checked in

Include unread counts, timestamps and read status.

Provide notification preference controls.

Use BullMQ for asynchronous notification processing.

Implement retries with backoff and failure logging.

Do not send real external messages without explicit configuration and appropriate recipient permission.

Future adapters may support Firebase Cloud Messaging, email providers and WhatsApp.

---

## 17. Payment processing

Implement a fully simulated payment gateway.

Create a payment provider interface so Razorpay or another provider can be integrated later.

The simulated checkout should support:

- Successful payment
- Failed payment
- Pending payment
- Duplicate callback
- Delayed callback
- Refund simulation
- Expired reservation payment attempt

Requirements:

- Clearly label every simulated transaction.
- Do not collect real credit card numbers or banking credentials.
- Use server-generated payment identifiers.
- Validate payment amounts server-side.
- Implement webhook idempotency.
- Prevent multiple confirmations for the same payment.
- Handle payment completion after reservation expiry safely.
- Store payment and refund history.

Provide realistic booking confirmation screens.

Do not move real money.

---

## 18. Commission and revenue model

Implement configurable platform commissions.

Default example commission: 10%.

For a ₹900 completed booking:

- Gross booking value: ₹900.
- Platform commission: ₹90.
- Business earnings before other expenses: ₹810.

Store the commission percentage and amount at booking time.

Implement simulated revenue reporting for:

- Gross merchandise value
- Platform revenue
- Business revenue
- Refunds
- Cancelled bookings
- Recovered revenue
- Average order value

Distinguish confirmed revenue, completed booking revenue and refunded transactions.

Do not label gross merchandise value as platform profit.

No real vendor payouts are required for the MVP.

---

## 19. Customer-facing pages

Create the following fully functional pages.

### Landing page

Include:

- Premium navigation
- Clear product positioning
- Hero section
- Category discovery
- Last-minute deal preview
- How SlotSwap works
- Business owner benefits
- Customer benefits
- Testimonials clearly identified as demonstration content
- Frequently asked questions
- Footer

Suggested headline:

"Great experiences. Better prices. Right on time."

### Explore marketplace

Include:

- Search
- Category filters
- Price range
- Discount filters
- Date filters
- Location filters
- Sorting
- Map and list views
- Available slots
- Deal expiry countdowns
- Pagination or infinite scrolling
- Empty states
- Loading skeletons
- Error states

### Business details

Include:

- Image gallery
- Business information
- Services
- Facilities
- Opening hours
- Location
- Available slots
- Active deals
- Genuine seeded demo reviews
- Cancellation policies

### Booking details

Include:

- Selected resource
- Appointment date and time
- Original price
- Discount
- Final price
- Reservation expiry countdown
- Checkout button

### Checkout

Include:

- Booking summary
- Customer information
- Simulated payment methods
- Terms acknowledgment
- Success and failure handling

### Booking confirmation

Include:

- Booking reference
- QR ticket
- Date and time
- Business information
- Directions link
- Booking status
- Cancellation option where eligible

### Customer dashboard

Include:

- Upcoming bookings
- Booking history
- Cancelled bookings
- Saved businesses
- Waitlists
- Notifications
- Account settings

All interactive elements must perform real actions.

---

## 20. Business dashboard

Design a premium SaaS dashboard for business owners.

Sidebar navigation:

- Overview
- Calendar
- Bookings
- Resources
- Services
- Deals
- Dynamic Pricing
- Waitlists
- Customers
- Revenue
- Notifications
- Settings

### Overview

Show:

- Today's bookings
- Active deals
- Occupancy percentage
- Recovered revenue
- Cancelled appointments
- Deal conversion rate
- Total completed bookings

### Calendar

Implement:

- Day view
- Week view
- Resource-specific view
- Colour-coded booking states
- Slot creation
- Slot blocking
- Booking details
- Cancellation actions
- Deal creation actions

### Resource management

Allow owners to manage:

- Resource name
- Resource category
- Capacity
- Images
- Availability
- Pricing
- Operating hours
- Active or inactive status

### Deal management

Allow owners to:

- Create deals manually.
- Publish deals.
- Withdraw unsold deals.
- Configure discounts.
- Set booking cutoffs.
- View deal performance.
- Configure automatic deal publishing.

### Revenue analytics

Include:

- Revenue trend charts
- Recovered revenue
- Average booking value
- Occupancy trends
- Cancellation trends
- Commission breakdown
- Category performance
- Date range filters

Use actual database-derived analytics, not hardcoded dashboard numbers.

---

## 21. Admin dashboard

Create a separate administration interface.

Include:

- Total registered customers
- Total businesses
- Pending business approvals
- Active deals
- Completed bookings
- Platform revenue
- Booking failures
- Payment failures
- User management
- Business management
- Category management
- Commission configuration
- Audit logs
- System events
- Background job health

Require administrator authorization for every admin route and action.

---

## 22. UI/UX design system

Build a visually impressive, modern product.

Use design inspiration from premium marketplaces and SaaS applications, without copying their protected branding or assets.

Suggested brand direction:

- Product name: SlotSwap
- Primary colour: electric violet or deep indigo
- Accent colour: warm amber
- Neutral backgrounds
- High-quality typography
- Rounded but restrained component styling
- Strong spacing hierarchy
- Premium cards
- Subtle shadows
- Professional icons

Support light and dark themes.

### Animations

Use GSAP and CSS transitions for purposeful motion:

- Hero entrance animations
- Staggered marketplace cards
- Deal card hover interactions
- Filter transitions
- Smooth modal entrance and exit
- Animated price changes
- Booking progress transitions
- Confirmation checkmark animation
- Dashboard number transitions
- Chart entrance animations
- Skeleton loading
- Page transitions where appropriate

Do not introduce unnecessary 3D scenes.

Do not sacrifice usability, accessibility or performance for animations.

Respect prefers-reduced-motion.

### Responsive design

Support:

- Mobile phones
- Tablets
- Laptops
- Desktop monitors

Use mobile-first layouts.

Create a mobile bottom navigation for customers where appropriate.

Business dashboards should remain usable on smaller screens.

---

## 23. Maps and location discovery

Implement location-based business discovery.

Use Leaflet with a suitable OpenStreetMap-compatible tile source.

For demonstration, use fictional business coordinates around Mangaluru.

Requirements:

- Map markers
- Business detail popups
- Location-based filtering
- List and map synchronization
- Distance calculations
- Configurable search radius
- Manual location selection

Request browser geolocation only with user consent.

Do not require exact personal location for the demo.

Comply with map data attribution and tile usage policies.

Avoid paid mapping dependencies.

---

## 24. API design

Implement well-documented REST endpoints.

Suggested routes:

```text
/api/businesses
/api/businesses/:id
/api/businesses/:id/resources
/api/businesses/:id/services
/api/categories
/api/slots
/api/slots/:id
/api/deals
/api/deals/:id
/api/bookings/reserve
/api/bookings/:id
/api/bookings/:id/confirm
/api/bookings/:id/cancel
/api/bookings/:id/check-in
/api/payments/simulate
/api/payments/webhook
/api/waitlists
/api/notifications
/api/favourites
/api/reviews
/api/business/analytics
/api/admin/analytics
/api/admin/businesses
/api/health
```

Adjust routes where necessary for a coherent API design.

Every endpoint must implement appropriate:

- Authentication
- Authorization
- Tenant isolation
- Input validation
- Error handling
- HTTP status codes
- Rate limiting
- Structured logging

Document example requests and responses.

Return standardized error objects.

Do not expose stack traces or internal credentials to clients.

---

## 25. Real-time features

Implement real-time updates for:

- Newly published deals
- Deal withdrawals
- Slot reservations
- Slot confirmations
- Slot expiry
- Booking cancellations
- Price changes
- Customer notifications
- Business dashboard events

Use appropriate event names and typed event payloads.

Example events:

```text
slot.held
slot.released
slot.booked
deal.published
deal.updated
deal.sold
deal.expired
booking.confirmed
booking.cancelled
notification.created
```

Do not expose private customer information in public marketplace events.

Implement reconnection handling and data refresh after reconnecting.

The database remains the source of truth. Real-time events are signals to update client state.

---

## 26. Security requirements

Implement:

- Secure authentication
- Password hashing
- Input validation
- Server-side authorization
- Tenant isolation
- CSRF protections where applicable
- Rate limiting
- Secure cookie configuration
- XSS prevention
- SQL injection prevention
- Safe redirect validation
- Environment variable validation
- Sensitive log redaction
- Audit logs
- Secure webhook handling
- Secure session expiration
- Protection against unauthorized resource access

Never expose:

- Database passwords
- Redis credentials
- Authentication secrets
- Private API keys

Create a complete .env.example without real credentials.

Do not commit .env files.

Use only fictional personal information in demo seed data.

---

## 27. QR check-in

Generate a unique booking ticket after confirmation.

The ticket should contain a QR code referencing a secure, unguessable check-in token.

Business owners can validate the ticket through their dashboard.

Requirements:

- Verify business ownership.
- Verify booking status.
- Verify check-in eligibility.
- Prevent repeated check-ins.
- Store check-in time.
- Mark eligible bookings as completed.

Do not expose sensitive customer information in the QR payload.

---

## 28. Demo data

Create a repeatable seed script.

Seed:

- At least 20 fictional businesses.
- Three fully supported categories.
- Multiple business branches.
- Multiple resources.
- At least 150 available time slots.
- At least 40 active deals.
- At least 50 historical bookings.
- Cancelled bookings.
- Expired reservations.
- Completed bookings.
- Simulated payment history.
- Sample waitlists.
- Sample notifications.
- Customer reviews.
- Business analytics.

Generate time-sensitive slots relative to the seed execution date.

Do not use hardcoded dates that become outdated.

Provide demonstration accounts for:

- Customer
- Business owner
- Administrator

Use development-only credentials and document them in the README.

Never allow development credentials in a production deployment.

---

## 29. Testing requirements

Do not declare the application complete without meaningful automated testing.

### Unit tests

Test:

- Pricing calculations
- Minimum price enforcement
- Commission calculations
- Booking state transitions
- Waitlist matching
- Cancellation policies
- Reservation expiry logic
- Date and timezone handling

### Integration tests

Test:

- User registration
- Authentication
- Business creation
- Resource creation
- Slot generation
- Deal publishing
- Booking reservation
- Payment confirmation
- Booking cancellation
- Automatic deal publishing
- Notifications
- Refund simulation
- Tenant isolation
- Unauthorized access

### End-to-end tests

Use Playwright to test:

- Customer registration and login
- Marketplace discovery
- Deal selection
- Reservation
- Simulated checkout
- Booking confirmation
- Business cancellation
- Deal reappearance
- QR check-in
- Admin business approval

### Concurrency tests

Create a test where 100 simultaneous customers attempt to reserve the same slot.

Expected result:

- Only one active reservation succeeds.
- Remaining requests receive appropriate conflict responses.
- No duplicate confirmed bookings exist.
- No inconsistent slot states exist.

Also test:

- Redis lock expiry
- Multiple Node.js processes
- Duplicate requests
- Duplicate payment webhooks
- Payment and expiry races
- Worker restarts
- Redis interruption
- Database transaction rollback

Run tests against a dedicated development or test database, never production data.

Generate a test report with actual results.

---

## 30. Observability

Implement structured application logging.

Record:

- Request IDs
- Booking IDs
- Event IDs
- Payment simulation IDs
- Job processing outcomes
- Failed operations
- Relevant performance measurements

Include health checks for:

- Web application
- PostgreSQL
- Redis
- Background workers

Avoid logging passwords, private tokens or unnecessary personal data.

Provide developer-friendly error messages.

---

## 31. Docker and local development

Provide Docker Compose configuration for:

- PostgreSQL
- Redis
- Background worker where appropriate

Support both local database development and optional Neon PostgreSQL.

Create straightforward development commands.

Expected commands should include equivalents of:

```bash
npm install
npm run dev
npm run db:migrate
npm run db:seed
npm run worker
npm run lint
npm run typecheck
npm run test
npm run test:e2e
npm run test:concurrency
npm run build
```

If using pnpm, document the corresponding pnpm commands.

Provide a setup guide that works from a fresh clone.

Do not require the developer to manually create undocumented tables.

---

## 32. Deployment strategy

The MVP must run locally at zero infrastructure cost.

Optional deployment:

- Frontend on an appropriate free-tier host.
- PostgreSQL on Neon.
- Redis on a compatible free-tier provider.
- Background worker on a suitable persistent runtime.

Do not deploy long-running BullMQ workers into incompatible serverless functions.

Document limitations of free hosting plans.

If no reliable free worker hosting is available, keep the worker local for demonstration.

Separate local demo deployment from commercial production deployment.

Do not activate paid services automatically.

---

# 33. PHASE-BY-PHASE IMPLEMENTATION PLAN

## Phase 0 — Repository inspection and planning

Before coding:

1. Inspect the existing repository.
2. Identify existing code and reusable modules.
3. Inspect package versions.
4. Identify installed dependencies.
5. Check the development environment.
6. Create PROJECT_PLAN.md.
7. Create PROJECT_STATUS.md.
8. Create ARCHITECTURE.md.
9. Create DECISIONS.md.
10. Define measurable acceptance criteria for every phase.

Do not delete existing work without a justified reason.

If the repository is empty, initialize the project.

Deliverable: documented architecture and implementation roadmap.

## Phase 1 — Project foundation and design system

Implement:

- Next.js initialization
- TypeScript strict configuration
- Tailwind CSS
- UI component library
- ESLint and Prettier
- Light and dark theme
- Global layouts
- Navigation
- Responsive design foundations
- Reusable buttons, inputs, cards, dialogs and loading states

Create initial landing page and dashboard shells.

Run lint, typecheck and build.

Deliverable: functional project foundation.

## Phase 2 — PostgreSQL, Prisma and authentication

Implement:

- Database schema
- Prisma configuration
- Migrations
- Seed data
- Authentication
- User roles
- Business memberships
- Protected routes
- Tenant-aware authorization
- Development demo accounts

Run migration and authentication tests.

Deliverable: persistent database and secure role-based access.

## Phase 3 — Business onboarding and resource management

Implement:

- Business registration
- Admin approval workflow
- Branch management
- Resource management
- Service management
- Operating hours
- Holiday settings
- Slot generation
- Business dashboard management pages

Verify that business owners cannot access unrelated tenant resources.

Deliverable: functioning business management platform.

## Phase 4 — Booking engine and concurrency

Implement:

- Booking state machine
- Redis locking
- Database transactions
- Temporary reservations
- Reservation expiry
- Idempotency
- Slot availability validation
- Booking cancellation

Write concurrency tests.

Run the 100-request same-slot test.

Do not proceed if double booking is possible.

Deliverable: reliable booking engine.

## Phase 5 — Marketplace and customer experience

Implement:

- Landing page
- Marketplace
- Category browsing
- Search
- Filters
- Deal cards
- Business details
- Availability selection
- Customer account dashboard
- Map integration
- Favourite businesses

Connect all pages to actual backend data.

Deliverable: complete customer discovery experience.

## Phase 6 — Checkout and payment simulation

Implement:

- Reservation checkout
- Countdown timer
- Payment provider interface
- Simulated payment gateway
- Payment callbacks
- Idempotency
- Refund simulation
- Booking confirmation
- Booking history
- QR tickets

Test successful, failed, delayed and duplicate payment callbacks.

Deliverable: end-to-end booking flow.

## Phase 7 — Cancellation marketplace and dynamic pricing

Implement:

- Manual deal publishing
- Automatic deal creation after cancellation
- Deal expiry
- Dynamic pricing rules
- Minimum price limits
- Price snapshots
- Pricing simulator
- Discount countdowns

Test all pricing calculations.

Deliverable: SlotSwap's core revenue recovery functionality.

## Phase 8 — Waitlists, workers and notifications

Implement:

- BullMQ workers
- Reservation reconciliation
- Deal expiry processing
- Waitlist matching
- Notification creation
- Notification preferences
- Retry handling
- Background job monitoring

Test worker restarts and duplicate event processing.

Deliverable: automated background operations.

## Phase 9 — Real-time communication

Implement:

- Real-time marketplace updates
- Real-time booking availability
- Business calendar synchronization
- Live notifications
- Reconnection handling

Test multiple browser sessions booking the same resource.

Deliverable: synchronized real-time application.

## Phase 10 — Business analytics and platform administration

Implement:

- Business overview
- Revenue analytics
- Recovered revenue reporting
- Occupancy analytics
- Booking calendar
- Commission reporting
- Admin dashboard
- Business approvals
- User management
- Audit logs
- System monitoring

Ensure all analytics are calculated from persistent data.

Deliverable: complete management experience.

## Phase 11 — Premium UI and animation polishing

Improve:

- Typography
- Responsive layouts
- Hero section
- Marketplace cards
- GSAP animations
- Dashboard visualizations
- Booking transitions
- Empty states
- Loading states
- Accessibility
- Mobile navigation
- Dark mode

Test actual browser interactions.

Remove decorative elements that hurt usability.

Deliverable: professional commercial-quality interface.

## Phase 12 — Testing, security and reliability

Execute:

- Unit tests
- Integration tests
- Playwright tests
- Concurrency tests
- Tenant isolation tests
- Authorization tests
- Worker recovery tests
- Payment duplication tests
- Reservation expiry tests
- Production build

Fix discovered issues.

Do not hide failing tests.

Document any remaining limitations.

Deliverable: verified working application.

## Phase 13 — Documentation and demonstration

Complete:

- README.md
- Architecture diagram
- Database ER diagram
- API documentation
- Environment variable guide
- Local setup guide
- Deployment guide
- Testing report
- Security considerations
- Known limitations
- Business model documentation
- Future roadmap
- Demonstration script

Create a repeatable demonstration showing:

1. Business owner publishes a regular slot.
2. Customer books the slot.
3. Customer cancels the booking.
4. SlotSwap automatically creates a discounted deal.
5. Matching waitlist users receive notifications.
6. Multiple customers attempt to reserve the deal.
7. Only one customer succeeds.
8. The successful customer completes simulated checkout.
9. The business checks in the customer.
10. Business analytics display recovered revenue.
11. Platform analytics display the commission.

Deliverable: complete showcase-ready application.

---

## 34. Optional future features

Do not implement these until the core application is stable:

- AI voice receptionist
- ElevenLabs integration
- Exotel integration
- WhatsApp Business API
- Real Razorpay payments
- Google Calendar integration
- Third-party booking system integrations
- Machine-learning demand forecasting
- Recommendation engine
- Loyalty programmes
- Group sports bookings
- Native mobile applications

Create documented integration interfaces where useful.

The MVP must not depend on any of these paid or externally restricted features.

---

## 35. Development execution rules

Follow these rules throughout implementation.

1. Inspect existing code before modifying it.
2. Implement phases in dependency order.
3. Maintain PROJECT_STATUS.md after every phase.
4. Record important architecture decisions in DECISIONS.md.
5. Keep functions and components maintainable.
6. Avoid unnecessary abstractions.
7. Do not leave core functionality as TODO comments.
8. Do not create fake buttons or non-functional interfaces.
9. Do not substitute hardcoded data for required database operations.
10. Clearly identify simulated integrations.
11. Do not invent external API credentials.
12. Do not commit secrets.
13. Do not activate paid infrastructure.
14. Use official documentation for unfamiliar APIs.
15. Run relevant tests after each phase.
16. Fix errors before marking a phase complete.
17. Maintain backward compatibility with completed functionality.
18. Avoid destructive database operations without explicit permission.
19. Preserve existing user changes.
20. Document unresolved blockers.
21. Continue independent tasks when a credential-dependent task is blocked.
22. Do not claim tests passed unless they were actually executed successfully.
23. Do not claim deployment succeeded unless it was verified.
24. Create checkpoint commits when repository permissions and user instructions permit.
25. Prefer working software over unnecessary architectural complexity.

---

## 36. Phase completion report format

At the end of every phase, update PROJECT_STATUS.md with:

- Phase name
- Implementation status
- Features completed
- Important files created or modified
- Database changes
- Commands executed
- Tests executed
- Actual test results
- Known issues
- Decisions made
- Manual setup requirements
- Next phase

Use these status labels:

- NOT_STARTED
- IN_PROGRESS
- BLOCKED
- COMPLETED

A phase can be marked COMPLETED only when its acceptance criteria are satisfied.

---

## 37. Final acceptance criteria

The completed MVP must demonstrate:

- Secure customer authentication.
- Secure business authentication.
- Administrator authorization.
- Multi-tenant data isolation.
- Business onboarding.
- Resource management.
- Persistent appointment scheduling.
- Last-minute deal publishing.
- Automatic cancellation recovery.
- Dynamic pricing.
- Real-time availability.
- Smart waitlists.
- Working notifications.
- Temporary reservation expiry.
- Redis distributed locking.
- PostgreSQL transactional protection.
- No double booking during concurrency testing.
- Idempotent simulated payment processing.
- Booking confirmations.
- QR check-in.
- Customer booking history.
- Business revenue analytics.
- Platform commission reporting.
- Responsive premium user interface.
- Repeatable database seeding.
- Local development without paid subscriptions.
- Meaningful automated test coverage.
- Complete setup documentation.

Start now with Phase 0.

Inspect the repository, establish the architecture, write the project tracking documents and begin implementation.

Proceed sequentially through the phases as far as the current execution environment allows.

If the environment reaches a context, execution or permission limit, persist your exact progress, test results and next actionable task in PROJECT_STATUS.md so the next coding session can continue without repeating completed work.