# SlotSwap mobile design system

SlotSwap helps customers make use of openings at local venues. Photography establishes the venue. Dates and prices establish whether the slot fits. The main action stays within reach.

Use Manrope for headings and body text. Display amounts in whole rupees when exact and use tabular figures in the booking dock. Use 16 dp page gutters and at least 48 dp for touch targets. Venue photos use warm, realistic crops. Compact chips identify filters and status with text. Keep shadows for floating controls and sheets.

Home leads with the location masthead, search, and an editorial campaign built around venue photography. Illustrated categories sit above live opening collections. Explore presents photos and prices with compact savings indicators. Availability uses a date rail, a short daypart timeline and selectable times with explicit status. Confirmation uses a perforated event ticket with a separate scan area. The dark references inform the onboarding and confirmation treatments. The layouts and ticket styling are original to SlotSwap.

The Home masthead pairs the SlotSwap ticket mark with the neighbourhood control. Keep the find-and-book path compact. Explore uses a sticky search field, a scrollable category rail and a filter sheet with a pinned apply button. Active filters stay visible above the results. Use the same date across the card, venue and slot picker.

Live Home uses swipeable editorial campaigns, illustrations for supported categories, horizontal shelves for bookable offers and a compact vertical venue list. Explore shares the card typography and photo treatments in a list and a denser grid. Savings appear only when the server supplies a lower price. Appointment times and booking cutoffs use each branch’s time zone. Card photos fall back to the licensed category collection when a venue image is unavailable.

Live venue pages lead with a swipeable gallery, the branch name and directions. The time picker groups openings into three dayparts and shows a compact daily availability strip. Time cards use labels for held, booked and unavailable states and place original and current prices together when a deal applies. The sticky selection summary stays visible as customers scroll or change the date or resource.

Checkout shows the held slot, savings, expandable bill and cancellation policy. Proceeding opens payment options with simulated methods, consent and a sticky Pay action. On confirmation, show the frozen total, reference, directions and a customer-owned check-in QR on demand.

Booking history pairs venue photos with a clear status and amount. Account uses a court-green identity card above grouped settings. Saved venues use the same heart control as discovery. The inbox uses a tinted row for unread notices, and Slot Alerts uses sheets for selecting categories and venues. The Home bell shows the live unread count. Opt-in banners use a short message and an Open inbox action. Connection diagnostics shows when live updates are reconnecting.

Startup centres the ticket and wordmark on orange and transitions as soon as initialization finishes. Sign-in and registration use the paper surface, Manrope and the shared orange action. The forms keep validation close to each field and put guest browsing within reach. The neighbourhood picker uses searchable place rows, an optional current-location action and a recent section when the device has saved choices.

Use Flutter's platform navigation, safe areas and system text scaling. The location masthead collapses while search remains pinned. Input feedback and price changes use 160 ms transitions. Selection haptics come from the user's tap. The filter sheet opens in 280 ms and closes in 220 ms. The checkout action keeps its size while a test payment is processing, and the confirmation check appears without delaying access to the ticket.

Reduced motion shows the final state without entry movement, photo flights, price crossfades or selection haptics. The iOS back swipe stays available and completes without moving the page during the gesture. The loading skeletons follow the layout of the content. Busy states keep a visible static indicator when reduced motion is enabled. The prototype marks its fictional prices, availability and ticket states as preview data. See [photo credits](DESIGN_SYSTEM.md).

## Campaign and colour system

Home uses a pinned search field beneath the collapsing location masthead. The signature campaign blends orange, peach and a warm base in light mode and a deep orange into charcoal in dark mode. Sports, salon, gaming and festive campaigns have their own gradient definitions. A shaped crop gives venue photography a distinct silhouette. Home includes supported categories and renders tonight and recovered-deal shelves only when those offers exist.

| Role | Light | Dark |
| --- | --- | --- |
| Brand orange | #FC8019 | #FF702A |
| Strong action | #FF5200 | #FF5200 |
| Canvas | #F5F6F8 | #101114 |
| Main surface | #FFFFFF | #1B1C21 |
| Secondary or elevated surface | #F8F8FA | #25272E |
| Search input | #FFFFFF | #22242A |
| Primary text | #161A24 | #F4F4F5 |
| Secondary text | #686B78 | #A5A7B0 |
| Outline | #E8E9ED | #34363D |
| Savings | #1B873F on #EAF7EE | #49CB88 on #173326 |

Prominent orange actions use dark ink. Small links and savings labels use deeper light-theme foregrounds to maintain contrast. Standard page gutters are 16 dp. Search and primary actions start at 54 dp, and grouped payment and checkout surfaces have a 16 dp radius. Manrope remains bundled with its OFL notice. The launcher uses the original vector in `apps/mobile/assets/branding/launcher.svg`. [Redesign QA](MOBILE_UI_QA_REPORT.md)
