# Home, Profile and Appearance motion

The supplied recording runs for 62.53 seconds at 386 × 850. We decoded all 6,281 frames in presentation order and compared consecutive thumbnails. Timestamps below use the file’s presentation timestamps, which have irregular intervals. Frame numbers start at zero. The visual review focused on campaign changes, profile scrolling, opening the sheet, saving a preference and the two theme reveals.

| Reference frames | What is visible | SlotSwap implementation |
| --- | --- | --- |
| 210–241, 1.74–1.99 s, and 476–508, 3.95–4.21 s | The campaign slides horizontally below a stationary search field. The artwork and lettering move in separate layers. | A swipeable campaign stage moves for 260 ms. The booking ticket lifts and tilts above a folded envelope. Other campaigns introduce dimensional artwork on its own transform. The carousel pauses on touch and honours reduced motion. |
| 2,695 at 26.61 s, then 28–32 s | Profile opens with an initial avatar, an identity card and a dark full-width action. The card stays visible as the settings pass underneath. | A customer’s initial and profile details sit above the My bookings strip. Saved venues and Nearby or Slot Alerts sit underneath. Short screens and large text let the card scroll to preserve room for settings. |
| 4,425–4,442, 44.47–44.61 s | The profile dims. Three radio options sit in a bottom sheet below a separate close control. Selecting a row updates the draft. | Light, dark and device theme use separate selection and save actions. Dismissal discards the draft. |
| 47.23–48.89 s and 58.29–59.97 s | Saving introduces a full-screen moon or sun. A circular opening expands from near the centre to uncover the recoloured profile. | A 165 ms veil covers the old theme, the preference is saved, the symbol remains for 1.18 seconds, and a 350 ms circular reveal exposes the same route. Reduced motion applies the choice immediately. |

The home campaigns use SlotSwap booking content and original artwork. The live marketplace supplies the available offers. The emulator recording uses fictional preview venues.

[Pixel walkthrough](pixel-walkthrough.mp4) · [Pixel stills](pixel-screens.jpg)
