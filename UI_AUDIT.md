# SlotSwap interface audit

Reviewed checkpoint `16f548f` in Chrome using the seeded local application. The [before captures](docs/ui/before) cover guest, customer, owner and administrator sessions at 390 and 1440 pixels. All names and transactions in these captures are fictional. The QR credential is masked.

| Surface | Observed problem | Redesign direction |
| --- | --- | --- |
| Landing and sign-in | A deep violet block and condensed lettering dominate the hero. Sign-in is a small isolated box with little visual connection to the marketplace. | Use a single local font, compact editorial introduction, category photography and an identifiable orange time mark. |
| Discovery | The filter panel consumes most of the initial screen. Resources without uploaded photography look identical. A saved business is only accessible from its detail page. | Make location and category immediately accessible, give imagery a fixed aspect ratio and allow saving from the result. |
| Listing and selection | An undifferentiated list repeats dates and names. The selected price sits above the list while opening hours dominate the separate sidebar. | Group choices by day and resource, move the selected booking into a dedicated summary, and keep the mobile booking action reachable. |
| Payment and history | The two checkout panels have similar visual weight. The history repeats checkout and cancellation controls against dense lines of text. | Prioritize the amount due and ticket, and present booking records as recognizable appointments. |
| Owner and admin | Pills above the report compete with the global links. Financial totals, operational controls and settings share the same hierarchy. The calendar is a flat list. | Use persistent operational navigation, compact metrics, a resource timetable and a separate pricing workspace. |
| Small screens | Dense forms and wrapping navigation push decisions down the page. | Provide compact navigation, filter sheets and local scrolling for wide data. |

Preserve server-authorized sessions and tenant membership, database-backed search and live updates, price snapshots, Redis reservation leases, PostgreSQL exclusivity, idempotent simulated settlement and scoped QR check-in. Use real records for ratings, inventory, earnings and recovery counts.

Reference review covered location/category discovery, short editorial shelves and distinct partner entry points on [Airbnb](https://www.airbnb.com/), [Swiggy](https://www.swiggy.com/), [District](https://www.district.in/) and [BookMyShow](https://in.bookmyshow.com/). Operational grouping and navigation references were [Linear](https://linear.app/), [Stripe](https://stripe.com/) and [Vercel](https://vercel.com/).
