# Booking flow audit

## Existing customer journey

The marketplace prices recovered deals through PostgreSQL. Venue selection in Flutter rechecks availability, then calls CheckoutStore.reserve before navigating to the review screen. The booking service obtains a short Redis lease, a shared business lock and an exclusive slot row lock. It uses server catalogue prices, rejects a mismatched expected price, snapshots commission, cancellation terms and price, and grants a five-minute hold bounded by appointment start. The client-supplied expected price is a comparison only.

Payment creation reads Booking.pricePaise. Verified confirmation writes booking history, check-in, commission and an outbox event in one transaction. Both the periodic expiry scan and payment callbacks lock the same slot. Cancellation computes refunds on the settled payment and can publish a fresh dynamic deal. These paths are the integration points for allowances.

## Findings before implementation

- The schema contains deals, pricing rules and commissions. It has no campaign, code, usage allowance, funding allocation, cart or provisional quote.
- Slot selection starts the paid checkout clock while customers are still reviewing. Browsing coupons inside the existing review would unnecessarily hold inventory.
- The native checkout route always returns zero fees. Flutter derives total savings from original and payable. That difference cannot distinguish a merchant deal from a platform coupon.
- Booking commission uses Math.round with a numeric division. The original SQL booking constraint bounds commission by customer payment, which fails for platform-subsidized bookings. Reports also infer merchant proceeds from the customer payment.
- An existing immutable reservation is suitable as the payment input. The Redis lease alone is insufficient to protect limits spanning different slots.
- Administrative and business workspaces have role checks but no promotion controls. The dedicated PAYMENT_ARCHITECTURE.md named in the brief is absent. ARCHITECTURE.md, MOBILE_API_CONTRACT.md, the payment domain and checkout HTTP handlers describe the implemented flow.

## Resolution

The cart now defers inventory locking until the customer accepts the server quote. Web and mobile use the same pricing and eligibility modules, and the existing booking transition owns redemption, release and settlement writes. Existing bookings without a finalized promotion quote continue through their original receipt and reporting paths. [Flow architecture](BOOKING_FLOW_ARCHITECTURE.md) · [Verification](PROMOTION_TEST_REPORT.md)
