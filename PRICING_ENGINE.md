# Pricing and checkout quotes

1. Resolve the selected slot and check that the appointment, resource, service, venue and optional deal remain bookable. Use the resource price when configured, otherwise the service price.
2. For a managed recovery deal, use the existing dynamic pricing function and its genuine original-price ceiling. For an existing fixed deal use its stored original and sale prices. Record the difference once.
3. Calculate eligible automatic adjustments and one selected manual coupon. Apply each percentage to its configured base and clamp the result to the remaining service price and the campaign cap. Minimum spend uses the current slot sale price.
4. Add the configured branch fee. Calculate tax on the discounted customer service amount and separately on the fee. A branch without charge configuration defaults to zero fees and zero tax. The branch configuration must be reviewed by a qualified tax professional for its services, jurisdiction and invoice treatment before production use.
5. Snapshot service payment, fee, tax, total, commission base and rate, merchant proceeds and platform contribution. Persist the exact same payable in the booking. Clients format paise as rupees.

Monetary calculations use integer INR paise. Rates use basis points, so 100 basis points represent 1%. Each rate calculation rounds positive half-paise upward using integer multiplication and division. Each shared discount allocates the rounding remainder to the platform. Checkout rejects totals above the supported PostgreSQL integer range.

For a ₹1,500 appointment with no fees or tax, SLOT20 calculates ₹300 before its ₹150 cap. The reviewed total is ₹1,350. The payment screen reads ₹1,350 from the reservation, even if the campaign is subsequently paused. An expired hold requires fresh availability and pricing.

A provisional quote lasts at most two minutes and cannot outlive the slot start. The final quote adopts the booking's configured hold deadline (five minutes by default, capped by appointment start). Quote comparisons include the actual adjustments, campaign versions, funding and totals. Changes can require review even when the headline price is the same.
