# Mobile priority screens

The review follows `Home → Explore → Venue → Slots → Checkout → Confirmation`. Bookings can reopen the latest sample ticket during the current app session. Account contains neighbourhood selection, in-memory saved venues and a link to the onboarding preview.

| Screen | First viewport | Interaction to review |
| --- | --- | --- |
| Home | SlotSwap wordmark, neighbourhood, rotating search suggestions, promotional carousel and live category grid | Open Explore with search focused, choose a category or browse a server-backed collection. Pull down to refresh. |
| Explore | Sticky search, category rail, filter chips, live result count and photo-first results | Apply sort, date, price range, minimum discount or radius. Switch views, clear filters or load another page. An opening shows the branch-local time and price before linking to the matching web venue and slot. |
| Venue | Immersive photo gallery, branch address, reviews, services, resources and cancellation terms | Swipe photos, switch branches, save or share the venue, open directions or start the native time picker. |
| Slot selection | Date rail and calendar, resource and service filters, daypart summary and live availability tiles | Review the current and original amounts. Only available slots are selectable. A changed quote requires reselection. Continue to the matching web appointment while native reservations are pending. |
| Checkout | Venue/time summary, test method choices and itemized bill | Select a simulated method and review the labelled demo action. |
| Confirmation | Short check animation and perforated venue ticket | Review date, time, amount, demo method and sample reference. Open Bookings to revisit the ticket or return home. The scan area is labelled as a preview. |

A separate three-page onboarding preview uses licensed photographs for discovery, savings and booking. It supports swipe, next and skip. Local persistence and session restoration belong to M3. Verify compact and large viewports, dark mode, system text scaling, keyboard, modal dismissal and reduced motion. Record delivered coverage in [MOBILE_STATUS.md](MOBILE_STATUS.md).
