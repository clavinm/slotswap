# SlotSwap design system

SlotSwap gives the opening time, venue and payable price priority on customer pages. Partner screens put the date range, operating metrics and resource schedule first. Both use the same wordmark, typeface, focus ring and status vocabulary.

## Colour and typography

| Role | Light | Dark |
| --- | --- | --- |
| Canvas / surface | #F7F7F5 / #FFFFFF | #181917 / #222320 |
| Main / secondary text | #141414 / #5C5D58 | #F9F8F3 / #C4C4BA |
| Brand mark | #FF5634 | #FF825F |
| Primary control / label | #AA311B / #FFFFFF | #FFA38A / #331710 |
| Keyline / focus | #DEDED8 / #B03E25 | #43443E / #FFAC90 |
| Success / attention / error | #126D49 / #935100 / #B52929 | #8ED7AE / #FFBE75 / #FFA69E |

Use readable labels for every state. Measured WCAG contrast ratios are 17.17:1 for light body text on canvas, 6.64:1 for white on the light primary control, 5.65:1 for the dark glyph on the orange mark and 8.99:1 for dark-theme secondary text on its surface. Use the primary token for small action text. The homepage photograph uses court green (#112C25) beneath cream text (#FFFAF2) and a search button in bright orange (#FF693F).

Manrope Variable is self-hosted through Fontsource. Body text starts at 15px with 1.55 line height. Standard page headings scale from 32–44px and section titles from 23–32px. The landing headline has its own editorial scale. Labels and numbers stay in the same family. Format currency from integer paise and show booking times in the branch timezone.

## Layout and interaction

- The main canvas caps at 1440px. Side gutters scale from 16px to 64px. Operators get a separate navigation column at desktop sizes. Phones get section navigation above operational reports and persistent customer destinations.
- Use 10px corners on controls and 16px on media. Cards have restrained borders. Elevation identifies floating elements such as a menu, sheet or fixed booking action. Reserve 4:3 space for marketplace photographs on wide screens and 16:10 on phones. Style standalone links as clearly labelled controls. Use a filled state for selected navigation and keep visible keyboard focus.
- Long schedules, category rails, date strips and financial tables scroll within their sections. Keep amount and action together when a phone keyboard, sheet or bottom navigation is visible.
- The landing reveal runs for 420ms with a 55ms stagger. Links, chips, cards and saved controls use short CSS transitions. Confirmation draws the checkmark once. Reduced motion removes nonessential movement and keeps content available immediately.

## Photography and implementation

Use venue-provided HTTPS photography when available. The local sports, salon and gaming images illustrate categories. Their accessible names distinguish them from venue photographs. An unknown category without a usable image gets a text fallback.

| Local asset | Photograph source |
| --- | --- |
| tennis.webp | [Original tennis photograph on Unsplash](https://images.unsplash.com/photo-1554068865-24cecd4e34b8) |
| clay-court.webp | [Pexels 209977](https://www.pexels.com/photo/209977/) |
| football.webp | [Pexels 274422](https://www.pexels.com/photo/274422/) |
| salon-cut.webp | [Pexels 3993453](https://www.pexels.com/photo/3993453/) |
| salon-wash.webp | [Pexels 3993449](https://www.pexels.com/photo/3993449/) |
| gaming-desk.webp | [Pexels 3165335](https://www.pexels.com/photo/3165335/) |
| gaming-keys.webp | [Pexels 735911](https://www.pexels.com/photo/735911/) |
| badminton.webp | [Pexels 2202685](https://www.pexels.com/photo/2202685/) |
| cricket.webp | [Pexels 20652481](https://www.pexels.com/photo/20652481/) |
| swimming.webp | [Pexels 261185](https://www.pexels.com/photo/261185/) |
| yoga.webp | [Pexels 23095853](https://www.pexels.com/photo/23095853/) |
| fitness-weights.webp | [Pexels 260352](https://www.pexels.com/photo/260352/) |
| photo-studio.webp | [Pexels 3379934](https://www.pexels.com/photo/3379934/) |
| coworking.webp | [Pexels 3184357](https://www.pexels.com/photo/3184357/) |
| restaurant-dining.webp | [Pexels 15297129](https://www.pexels.com/photo/15297129/) |
| hotel-room.webp | [Pexels 271624](https://www.pexels.com/photo/271624/) |

The Pexels images are locally compressed WebP assets distributed under the [Pexels license](https://www.pexels.com/license/). Theme tokens live in [globals.css](apps/web/src/app/globals.css), responsive compositions in [product.css](apps/web/src/app/product.css), and payment-sheet styles in [demo-screen.css](apps/web/src/features/payment/demo-screen.css).
