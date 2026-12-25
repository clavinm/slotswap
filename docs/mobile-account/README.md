# SlotSwap mobile component study

[Original design board](account-design.png)

The design starts with a question a returning customer can answer in one tap: do they want their booking, a place they saved, or another opening? Those three destinations sit immediately below the account card. The miniature tennis court and place pin connect the account to local venues. On dark surfaces, the illustrated tiles keep their distinct colours and the text stays light.

## Public references

| Reference | Detail studied | SlotSwap decision |
| --- | --- | --- |
| [Uber’s redesigned app](https://www.uber.com/us/en/u/redesigned-uber-app/) | Recent activity and frequent destinations are easy to reach. | Put bookings and saved venues ahead of account settings. |
| [Zomato’s Project Pixl](https://www.zomato.com/blog/project-pixl-creating-a-unique-set-of-icons-for-the-zomato-app/) | Consistent proportions and geometry make different objects feel related. | Draw tickets, a saved-place card, a folded map and a bell with a common viewing angle. Use simpler line icons for settings. |
| [Motion design at Swiggy](https://milanmaheshwari.framer.website/motion-design-system-at-swiggy) | Scale, rotation and movement can serve different kinds of feedback. | Give press, save and navigation distinct responses. Keep headings and reading surfaces steady. |
| [District visual design study at NID](https://youngdesigners.nid.edu/project-detail.php?q=3883) | A map-inspired identity connects discovery to real places. | Use an original court and location marker on the identity card. |

## Component decisions

| Area | Behaviour |
| --- | --- |
| Bottom tabs | The glass highlight travels to the selected tab. The icon lifts and gains a second tone as the page moves in the same direction. |
| Home and categories | Categories give a short press zoom. Campaign photos carry the visual weight. |
| Explore and venue detail | Saved hearts scale and fill on selection. The sticky search, filter sheet and venue photos keep their existing placements. |
| Slots and checkout | Existing date, time, price and bill controls retain their placement. Payment keeps its green swipe action, simulation loader and separate ticket QR. |
| Bookings | The live history filter slides between states. Empty history uses the same ticket illustration as the Account shortcut. |
| Saved venues | A heart illustration identifies the empty collection. The preview collection supports opening and removing saved venues. |
| Account | The court enters once. Shortcut tiles compress and their artwork tilts on press. The third shortcut opens Nearby for guests and Slot Alerts for signed-in customers. |
| Appearance and forms | Theme choices have miniature light, dark and split previews. Shared text fields have a consistent surface, outline and focus treatment. |
| Alerts and notifications | Empty screens reuse the bell illustration. Settings and read states retain text labels. |
| Accessibility | Feedback respects reduced motion. Shortcut labels wrap, and the identity card gives text priority at larger text sizes. |

## Pixel 6 preview

[Light and dark Account screens](pixel-account.jpg) · [Appearance and Saved venues](pixel-details.jpg) · [Eight-second interaction recording](pixel-account-motion.mp4)

## Follow-up from the supplied app recording

The subsequent Profile and Appearance revision follows the recorded interaction, including the pinned identity card, a separate Save preference action and a circular theme reveal. [Frame analysis and Pixel recording](reference-motion/README.md)
