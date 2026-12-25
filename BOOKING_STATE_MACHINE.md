# Booking, quote and redemption states

| Event | Cart or booking | Coupon and budget |
| --- | --- | --- |
| Select or change appointment | OPEN cart, provisional quote | Eligibility checked, no allowance held |
| Apply or remove code | Updated cart version and quote | Apply event recorded on success |
| Discard | DISCARDED cart | No allowance to release |
| Reserve reviewed quote | Cart becomes RESERVED, booking enters RESERVED | One RESERVED row per applicable promotion |
| Begin checkout | PAYMENT_PENDING | Existing hold continues |
| Verified successful payment before expiry | CONFIRMED | REDEEMED, commission and settlement recorded |
| Failed or abandoned checkout | CANCELLED or EXPIRED according to the booking transition | RELEASED on cancellation, EXPIRED at deadline |
| Complete appointment | COMPLETED | Consumed |
| Cancel confirmed appointment within policy | CANCELLED | REDEEMED by default or REVERSED if restoration is allowed |
| Process a refund | REFUND_PENDING then REFUNDED for successful processing | Refund financial adjustment recorded separately |

Confirmed cancellation uses the booking's snapshotted cancellation deadline and refund basis points. Coupon restoration uses the policy saved on each adjustment. The options are never restore, restore on merchant cancellation, restore on eligible customer cancellation, or restore strictly before a configured appointment cutoff. Edits made after reservation cannot change those rules.

Payment confirmation and expiry contend on the same inventory lock. The booking service rejects expired holds and uses its existing late-payment reconciliation path. A duplicate callback or reservation retry cannot produce a second committed allowance or settlement. Expired inventory can be selected again through a new cart quote.

The reconciliation worker also checks batches of 100 anomalous RESERVED rows. A terminal unpaid cancellation or expiry releases the allowance. A confirmed or completed booking with a settlement establishes consumption. Each repair records the former and corrected states. A later worker pass sees the corrected state and performs no repeat adjustment.
