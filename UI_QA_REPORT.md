# Phase 11 visual verification

Tested on 4 December 2026 using two isolated local PostgreSQL and Redis environments. Screenshots use fictional data. Before images are from the earlier Phase 11 checkpoint `16f548f`. After images use a production build with newly registered local users and scoped owner/admin fixtures. Redeemable QR content is masked in the evidence.

## Before and after

Desktop captures are 1440 × 920. Phone captures are 390 × 844. The calendar, pricing and slot-selection captures show the relevant part of the page. Records and availability can differ between runs.

| Surface | Before | After | What to inspect |
| --- | --- | --- | --- |
| Discovery home | [Desktop](docs/ui/before/landing-1440.jpg) · [Phone](docs/ui/before/landing-390.jpg) | [Desktop](docs/ui/after/landing-1440.jpg) · [Phone](docs/ui/after/landing-390.jpg) | Headline, search, location and first photo shelf |
| Sign-in | [Desktop](docs/ui/before/sign-in-1440.jpg) · [Phone](docs/ui/before/sign-in-390.jpg) | [Desktop](docs/ui/after/sign-in-1440.jpg) · [Phone](docs/ui/after/sign-in-390.jpg) | Photo treatment and labelled form |
| Marketplace | [Desktop](docs/ui/before/marketplace-1440.jpg) · [Phone](docs/ui/before/marketplace-390.jpg) | [Desktop](docs/ui/after/marketplace-1440.jpg) · [Phone](docs/ui/after/marketplace-390.jpg) | Category rail, filter access, price, photography and favourite |
| Business details | [Desktop](docs/ui/before/business-1440.jpg) · [Phone](docs/ui/before/business-390.jpg) | [Desktop](docs/ui/after/business-1440.jpg) · [Phone](docs/ui/after/business-390.jpg) | Branch identity, gallery and availability |
| Selected slot | [Desktop](docs/ui/before/selection-1440.jpg) · [Phone](docs/ui/before/selection-390.jpg) | [Desktop](docs/ui/after/selection-1440.jpg) · [Phone](docs/ui/after/selection-390.jpg) | Price and current reservation action |
| Checkout | [Desktop](docs/ui/before/checkout-1440.jpg) · [Phone](docs/ui/before/checkout-390.jpg) | [Desktop](docs/ui/after/checkout-1440.jpg) · [Phone](docs/ui/after/checkout-390.jpg) | Held booking and amount due |
| Payment sheet | [Desktop](docs/ui/before/payment-1440.jpg) · [Phone](docs/ui/before/payment-390.jpg) | [Desktop](docs/ui/after/payment-1440.jpg) · [Phone](docs/ui/after/payment-390.jpg) | Method selection, simulation label and Pay action |
| Confirmation | [Desktop](docs/ui/before/confirmation-1440.jpg) · [Phone](docs/ui/before/confirmation-390.jpg) | [Desktop](docs/ui/after/confirmation-1440.jpg) · [Phone](docs/ui/after/confirmation-390.jpg) | Ticket hierarchy and check-in instructions |
| Customer dashboard | [Desktop](docs/ui/before/customer-1440.jpg) · [Phone](docs/ui/before/customer-390.jpg) | [Desktop](docs/ui/after/customer-1440.jpg) · [Phone](docs/ui/after/customer-390.jpg) | History filters, booking reference and account sections |
| Business directory | [Desktop](docs/ui/before/business-directory-1440.jpg) · [Phone](docs/ui/before/business-directory-390.jpg) | [Desktop](docs/ui/after/business-directory-1440.jpg) · [Phone](docs/ui/after/business-directory-390.jpg) | Authorized business selection |
| Business overview | [Desktop](docs/ui/before/owner-1440.jpg) · [Phone](docs/ui/before/owner-390.jpg) | [Desktop](docs/ui/after/owner-1440.jpg) · [Phone](docs/ui/after/owner-390.jpg) | Workspace navigation, metrics and revenue chart |
| Booking calendar | [Desktop](docs/ui/before/calendar-1440.jpg) · [Phone](docs/ui/before/calendar-390.jpg) | [Desktop](docs/ui/after/calendar-1440.jpg) · [Phone](docs/ui/after/calendar-390.jpg) | Resource columns, time rows, status and contextual actions |
| Dynamic pricing | [Desktop](docs/ui/before/pricing-1440.jpg) · [Phone](docs/ui/before/pricing-390.jpg) | [Desktop](docs/ui/after/pricing-1440.jpg) · [Phone](docs/ui/after/pricing-390.jpg) | Saved thresholds and editable policy |
| Administrator overview | [Desktop](docs/ui/before/admin-1440.jpg) · [Phone](docs/ui/before/admin-390.jpg) | [Desktop](docs/ui/after/admin-1440.jpg) · [Phone](docs/ui/after/admin-390.jpg) | Approvals, platform metrics and role-specific navigation |

## Responsive and accessibility checks

Google Chrome 158.0.8127.107 exercised each of the 14 surfaces at 320, 375, 390, 430, 768, 1024, 1440 and 1920 CSS pixels. All 112 comparisons of document width to viewport width passed. Individual category rails, data tables and calendars retain deliberate local scrolling. Both screenshot sets were visually reviewed at mobile and desktop sizes.

The production walkthrough reported zero browser console errors and zero unhandled page errors. Axe-core 4.14.1 reported zero violations across 28 scans using WCAG 2 A/AA and 2.1 AA tags at 390 and 1440 pixels. Keyboard checks covered skip navigation, search, filter dialogs, focus restoration, payment selection and confirmation. Automated scans cover the rendered states sampled here. Physical-device keyboards, assistive technology and device-specific safe-area behavior require separate hands-on testing.

### Browser coverage and layout stability

A separate WebKit 27.2 walkthrough passed at 390px. It followed the Saved link through registration, checked its active mobile tab, filtered by category, reserved an opening, paid through the simulator and reopened the confirmation layout at 1440px. Firefox 159 verification remains open. The installed browser exited before navigation because it could not open its temporary profile on this Mac. Physical Safari and iOS devices were outside the observed coverage.

A Chrome layout-shift observer captured cold page loads through font readiness and one additional second. Moving the mobile filter layout into CSS removed a measured 0.169 shift during hydration.

| Final layout-shift score | 390px | 1440px |
| --- | --- | --- |
| Landing | 0.0012 | 0.0009 |
| Marketplace | 0 | 0 |
| Selected appointment | 0 | 0 |

## Changes exercised

The narrow header was compacted after the initial 320px inspection. The background header stays inside the viewport during payment-sheet resizing. The skip link restores focus when Next replaces a streamed loading landmark. The mobile filter sheet uses an explicit category label. The public outage test closes its live event stream before shutting down the test replica.

Theme tokens, typography, image credits and motion are documented in [the design system](DESIGN_SYSTEM.md). Ownership and interaction contracts are in [the component guidelines](COMPONENT_GUIDELINES.md). Most changes are in `apps/web/src/app`, `components`, and the marketplace, business, reports and payment features. The additional server reads supply scoped operational records, reviews and saved state. The font change replaces DM Sans and Barlow Condensed with Manrope Variable 5.3.0. Axe and the QA browser binaries were installed only in temporary test tooling.

## Regression scope

A fresh source export used locked dependencies, generated test-only settings, PostgreSQL and Redis on loopback, and the Next.js production server. Formatting, ESLint, TypeScript and the production build passed. Vitest passed 41 tests in eight files in 13.03 seconds. The suites exercise authentication, exclusive reservations, cancellation recovery, simulated payments, idempotency, waitlists, worker restart, reporting and tenant boundaries.

The final production Playwright run passed all 40 tests in 44.0 seconds. In each of two 100-request races across two web processes, one reservation succeeded, 99 requests returned HTTP 409 and one hold persisted. The [project status](PROJECT_STATUS.md) records the migration, seed, build and recovery-test results.

## Data and gateway limits

The seed includes sports courts, salons and gaming centres. Other categories appear unavailable until an administrator configures them. Category photography illustrates the service when the business has no image. Price, availability, savings, ratings and reporting values come from application records. The checkout walkthrough used the local payment simulator. The previous Phase 6 requirement for merchant-hosted Juspay verification remains open pending a sandbox account and merchant credentials.
