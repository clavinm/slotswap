# Coupon API contract

Sign in with the existing SlotSwap session. The routes use private, uncached responses. POSTs require the configured app origin. All prices are INR paise. The server derives ownership, current price, funding and eligibility.

| Request | Required input | Result |
| --- | --- | --- |
| GET /api/cart | Session | Current recalculated cart or null |
| POST /api/cart, select | slotId, optional dealId and version | Create or change the selection and return a quote |
| POST /api/cart, apply | cartId, version, code | Full recalculated cart, including the actual discount |
| POST /api/cart, remove or discard | cartId, version | Updated cart or null on discard |
| POST /api/cart, quote | Session | Refresh the current provisional quote |
| POST /api/cart, reserve | quoteId and UUID Idempotency-Key header | Existing booking reservation response |
| GET /api/cart?view=redemptions | Session | Customer's own booking IDs, campaign titles, amounts, times and redemption states |
| GET /api/bookings/:id/checkout | Booking owner | Frozen booking totals, adjustments, expiry and payment status |
| GET /api/promotions | Operator session | Authorized campaign desk data |
| GET /api/promotions?export=1 | Operator session | Authorized JSON report download |
| POST /api/promotions | Operator session and action | Server-validated management result |

Cart POST bodies use the literal `action` from the table. Apply returns cart ID and version, selection, appointment, quote ID and expiry, bill, visible offers, best recommendation and a notice if a previous code became ineligible. The bill contains original, sale, dealSaving, service, adjustments, fee, tax and total. Customer responses omit funding, settlement and private audience lists. Submit the same reservation key on transport retries.

Each visible offer includes its advertised discount and the saving for this cart. When `percent` is true, `value` is in basis points. Otherwise `value` is in paise. The optional `cap`, the minimum booking value and the computed `saving` are in paise. A non-null `reason` disables selection and `message` explains the restriction.

Management actions are create, edit, duplicate, state, preview, code, target, assign, block, unblock and group. Create/edit use a typed config. Edits require the current version and confirm=true. State transitions require confirm=true. Preview is illustrative unless an administrator provides an actual customer ID for eligibility simulation. Budgets, percentage caps and funding are checked on the server.

Errors return `{code,error}`. A stale cart or expired/changed quote returns 409. Refresh the quote, present the changed bill and obtain confirmation again. An unavailable slot requires another selection. Coupon failures distinguish minimum value, timing, usage, stacking and budget. Unassigned private codes and unknown codes share the same customer-facing response. Applying codes is limited to 12 attempts per account per minute. Other cart mutations are limited to 120 per minute.
