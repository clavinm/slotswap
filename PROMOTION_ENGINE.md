# Promotions and customer access

Open **Promotions and coupons** from the admin or business workspace. Create a draft, set the sales window, funding, discount and limits, check the projected bill against a slot, then activate. Future starts produce scheduled campaigns. Activation and financial configuration edits require explicit confirmation. Duplicating creates a new draft with copied targeting and a new code. Assign its private audience separately.

| Account | Scope |
| --- | --- |
| Platform administrator | Platform, merchant and shared campaigns, campaign groups, customer simulation and restrictions across campaigns |
| Business owner | Merchant-funded campaigns for businesses where the account holds an owner membership |
| Customer | Own cart, visible offers, manually entered codes and personal redemption history |

Campaigns can target business, branch, service, resource, category, city and locality. Additional target rows allow alternatives within a dimension. Dimensions must all match. Campaign sale windows and absolute appointment windows use UTC instants. Recurring appointment weekdays and minute ranges use the branch timezone. Daily, Monday-start weekly and calendar-month usage limits use UTC reservation timestamps. A code can expire ahead of its campaign.

Public listed offers may be shown with an eligibility explanation. Hidden codes require manual entry. Private and selected-customer offers require a current assignment even when entered by hand. Each customer can have temporary or permanent blocks scoped to one campaign, a campaign group or all promotional benefits. Blocking leaves regular booking available. Customer identity comes from the session. Group limits span aliases and different campaigns. First-booking checks include confirmation history and active first-booking allowances. An explicitly restored first-booking redemption can qualify again, subject to the rest of the customer's history.

The reconciliation job advances scheduled campaigns, marks ended campaigns expired and derives exhausted states from ledger balances. Pausing stops new holds. A paid or still-valid held quote retains its recorded terms. Archived campaigns are read-only. Audit events retain assignment, restriction, lifecycle and redemption changes.

Nine development fixtures exercise first booking, percentage caps, category, weekday, merchant, minimum spend, limited budget, expiry and private assignment. See `packages/database/promotion-seed.ts`. Future verified payment-method offers, referrals, membership and wallet benefits require additional rules and funding evidence. There is no customer cashback balance.

The offers interaction uses publicly described coupon concepts such as eligibility, spend thresholds and caps. [Swiggy offer terms](https://www.swiggy.com/offer-terms)

## Development examples

| Code | Seeded behavior |
| --- | --- |
| WELCOME100 | ₹100 on a first booking over ₹499, once per customer |
| SLOT20 | 20% on at least ₹500, capped at ₹150 |
| SPORTS10 | 10% on the seeded sports category |
| WEEKDAY50 | ₹50 on Monday–Friday appointments in the branch timezone |
| ARENA100 | ₹100 funded by the selected fixture merchant |
| BIGSAVE300 | ₹300 on bookings over ₹1,999 |
| LIMITED50 | ₹50, up to 10 uses and ₹500 in total |
| EXPIRED100 | Expired fixture for the unavailable state |
| PRIVATE200 | ₹200 for the explicitly assigned fixture customer, once |

The seed checks for existing normalized codes. Rerunning it preserves existing limits, budgets, assignments and usage. Enter a branch's city when configuring city-targeted campaigns. Locality and city are separate attributes.
