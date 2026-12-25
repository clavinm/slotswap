# Booking flow architecture

The mobile and web clients submit a slot and optional deal to the same cart service. PostgreSQL resolves the business, branch, service, resource and appointment from that slot. A customer can maintain one open, single-slot cart. Reviewing a cart or applying a coupon leaves the slot available to other customers.

Selecting, editing or refreshing returns a provisional quote with a version and deadline. At reservation the booking service locks inventory, serializes promotion allowance decisions, checks ownership, and recalculates the entire bill. If the version, terms, composition or amount has changed, the customer must review again. A successful transaction holds inventory, attaches the quote to the booking, records each reserved allowance and closes the cart to edits. Payment uses the booking ID and server-held amount. The existing verified payment transition consumes the allowance and writes the settlement.

## Data relationships

```mermaid
erDiagram
    User ||--o{ BookingCart : owns
    Slot ||--o{ BookingCart : selects
    BookingCart ||--o{ CheckoutQuote : versions
    Booking ||--o| CheckoutQuote : locks
    PromotionGroup o|--o{ Promotion : limits
    Promotion ||--o{ CouponCode : issues
    Promotion ||--o{ PromotionTarget : targets
    Promotion ||--o{ PromotionAssignment : assigns
    User ||--o{ PromotionRestriction : subject
    Promotion ||--o{ CouponRedemption : funds
    Booking ||--o{ CouponRedemption : reserves
    Booking ||--o| BookingSettlement : settles
    BookingSettlement ||--o{ SettlementReversal : adjusts
    Promotion o|--o{ PromotionEvent : audits
```

The slot represents the single cart item. Campaign columns hold typed pricing, budget and schedule rules. The quote's JSON captures the actual ordered adjustment lines, campaign versions, funding split, fees and taxes from that calculation. Foreign-keyed redemptions provide indexed transaction records. Database triggers protect finalized quotes, settlements, reversals and promotion events. Older bookings use the existing booking, commission and payment records.

## Concurrency and operations

Redis supplies a short slot lease. PostgreSQL slot locks and the booking idempotency receipt remain authoritative across lease expiry. A transaction-scoped advisory lock serializes final cross-slot allowance decisions and operator changes. This deliberately trades maximum throughput for a single order of decisions across overlapping campaigns, customer restrictions and shared groups. Monitor transaction wait time before increasing traffic. The worker scans database deadlines and recalculates campaign state from committed rows. Budget balances are derived directly from redemption state.

Implementation lives in `packages/domain/promotions/`, `packages/domain/bookings.ts`, and `apps/worker/main.ts`. The routes and failure recovery contract are in [Coupon API contract](COUPON_API_CONTRACT.md).
