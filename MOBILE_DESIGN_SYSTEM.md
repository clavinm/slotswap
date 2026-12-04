# SlotSwap mobile design system

SlotSwap helps customers make use of openings at local venues. Photography establishes the venue. Dates and prices establish whether the slot fits. The main action stays within reach.

| Token | Light | Dark |
| --- | --- | --- |
| Canvas | #F7F7F3 | #171C18 |
| Surface | #FFFFFF | #222823 |
| Main text | #19231D | #F5F4EC |
| Court green | #122D25 | #122D25 |
| Action orange | #FC601D | #FF9568 |
| Availability | #176B4A | #9AD5B8 |

Use Manrope for headings and body text. Display amounts in whole rupees when exact and use tabular figures in the booking dock. Use an 8-point spacing scale, 16 or 24 pixels for page gutters, and a minimum 48-pixel touch area. Venue photos use warm, realistic crops. Compact chips identify filters and status with text. Keep shadows for floating controls and sheets.

Home leads with search and a court photograph, followed by category photographs and nearby openings. Explore presents photos and prices with compact savings indicators. Availability uses a date rail, a short daypart timeline and selectable times with explicit status. Confirmation uses a perforated event ticket with a separate scan area. The dark references inform the onboarding and confirmation treatments. The layouts and ticket styling are original to SlotSwap.

The Home masthead pairs the SlotSwap wordmark with the neighbourhood control. Keep the find-and-book path compact. Explore uses a sticky search field, a scrollable category rail and a filter sheet with a pinned apply button. Active filters stay visible above the results. Use the same date across the card, venue and slot picker.

Live Home uses a swipeable editorial banner, photos for supported categories and horizontal shelves for available openings. Explore shares the card typography and photo treatments in a list and a denser grid. Savings appear only when the server supplies a lower price. Appointment times and booking cutoffs use each branch’s time zone. Card photos fall back to the licensed category collection when a venue image is unavailable.

Live venue pages lead with a swipeable gallery, the branch name and directions. The time picker groups openings into three dayparts and shows a compact daily availability strip. Time cards use labels for held, booked and unavailable states and place original and current prices together when a deal applies. The sticky selection summary stays visible as customers scroll or change the date or resource.

Native checkout follows the web Payments screen with a warm paper surface, photo booking card, green savings strip, expandable method rows, fixed demo UPI choices, booking offers and a bill. A sticky orange Pay action follows the test consent control. On confirmation, show the frozen total, reference, directions and a customer-owned check-in QR on demand.

Booking history pairs venue photos with a clear status and amount. Account uses a court-green identity card above grouped settings. Saved venues use the same heart control as discovery. The inbox uses a tinted row for unread notices, and Slot Alerts uses sheets for selecting categories and venues. The Home bell shows the live unread count. Opt-in banners use a short message and an Open inbox action. Connection diagnostics shows when live updates are reconnecting.

Startup centres the wordmark on court green and transitions as soon as initialization finishes. Sign-in and registration use the paper surface, Manrope and the shared orange action. The forms keep validation close to each field and put guest browsing within reach. The neighbourhood picker uses searchable place rows, an optional current-location action and a recent section when the device has saved choices.

Use Flutter's platform navigation, safe areas and system text scaling. Home reveals its header once. Input feedback and price changes use 160 ms transitions. Selection haptics come from the user's tap. The filter sheet opens in 280 ms and closes in 220 ms. The checkout action keeps its size while a test payment is processing, and the confirmation check appears without delaying access to the ticket.

Reduced motion shows the final state without entry movement, photo flights, price crossfades or selection haptics. The iOS back swipe stays available and completes without moving the page during the gesture. The loading skeletons follow the layout of the content. Busy states keep a visible static indicator when reduced motion is enabled. The prototype marks its fictional prices, availability and ticket states as preview data. See [photo credits](DESIGN_SYSTEM.md).
