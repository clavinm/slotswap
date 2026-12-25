# Funding and settlement

Each quote line records the actual discount, merchant share and platform share in paise. Merchant funding charges the full line to the merchant. Platform funding charges it to the platform. Shared funding applies the configured merchant basis points, rounds, and assigns the exact remainder to the platform. Payment-partner funding is reserved for a future verified integration.

For a slot sale S, merchant-funded promotion M, platform-funded promotion P, fee F and tax T, the accounting is:

| Amount | Calculation |
| --- | --- |
| Customer payment | S − M − P + F + T |
| Commission | Rounded configured rate on S − M |
| Merchant settlement | S − M − commission |
| Platform contribution | Commission + F − P |
| Reconciliation | Merchant settlement + platform contribution + T = customer payment |

A negative platform contribution is possible when the platform subsidizes a booking. A merchant deal is already reflected in S. Every campaign may cap its total funded discount, merchant share and platform share. RESERVED and REDEEMED rows commit budget. RELEASED, EXPIRED and REVERSED rows return allowance. These balances represent coupon policy; net financial reversals are recorded separately.

A successful refund reverses the corresponding proportion of merchant settlement, commission and tax. The remaining paise go to platform contribution. The existing payment system supports one refund per order and caps it at the settled customer payment. A fully subsidized cancellation can reverse merchant/platform funding at the booking's refund rate with zero customer money movement. Historical settlement and adjustment rows remain immutable. No vendor payout is executed.

Campaign analytics show value associated with confirmed bookings, application-to-confirmation conversion, and funding. A booking in two campaigns appears in both cohorts. Do not add those cohorts to derive marketplace-wide revenue.
