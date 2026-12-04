# SlotSwap component guidelines

| Surface | Implementation | Usage |
| --- | --- | --- |
| Navigation | [Frame and Wordmark](apps/web/src/components/header.tsx) | Use the shared location and account menus. Provide an accessible name for icon buttons. Preserve a guest’s selected account section or appointment across sign-in. |
| Landing | [Home](apps/web/src/app/page.tsx), [Hero](apps/web/src/components/hero.tsx), [Directory](apps/web/src/components/directory.tsx) | Build shelves from public offers. Deduplicate businesses across shelves. Category dialogs support keyboard entry, Escape and focus restoration. |
| Discovery | [FilterForm](apps/web/src/features/marketplace/filters.tsx), [CategoryRail](apps/web/src/features/marketplace/category-rail.tsx) | Keep filters in the URL for reloads, sharing and map/list parity. The phone sheet submits the same fields as desktop. Ask for location only when requested. |
| Deal cards | [DealCard](apps/web/src/features/marketplace/offers.tsx), [Photo](apps/web/src/features/marketplace/photos.tsx), [SaveButton](apps/web/src/features/marketplace/save-button.tsx) | Make the selection link and saved toggle separate focus targets. Source price, savings and schedule from the offer. Show ratings only when completed-booking reviews exist. Preserve the idempotency key on a retry. |
| Listing and payment | [Business details](apps/web/src/app/marketplace/%5Bid%5D/page.tsx), [checkout](apps/web/src/app/checkout/%5Bid%5D/page.tsx) | Select the date and resource before choosing a time. Availability can change during browsing. Show the result of the reservation endpoint, use its locked price at checkout, and show the QR only to the authorized ticket holder. |
| Customer account | [CustomerWorkspace](apps/web/src/components/customer-workspace.tsx), [CustomerAccount](apps/web/src/features/marketplace/account.tsx) | Lead with the next appointment and its payment or ticket action. Show four bookings per page. Keep saved venues, waitlists, notifications and profile in separate URL-backed panels. |
| Partner workspace | [PortalNav](apps/web/src/components/portal-nav.tsx), [Operations](apps/web/src/features/business/operations.tsx), [Schedule](apps/web/src/features/business/schedule.tsx) | Scope all data to the authorized business. Group calendar cells by resource and time. Display status text in each entry and keep booking details reachable by keyboard. |
| Pricing | [Recovery](apps/web/src/features/business/recovery.tsx) | Present the saved policy and threshold timeline alongside the editable configuration. The price preview must use the existing calculation endpoint so the quoted customer amount and floor match publication. |
| Administration | [Admin reports](apps/web/src/features/reports/admin.tsx), [controls](apps/web/src/features/reports/controls.tsx) | Group secondary actions within the row menu. Show the subject and action before a consequential change. Keep table headings, date filters, empty results and pagination available on small screens. |

## Loading, feedback and accessibility

Use a skeleton with the same footprint as the loaded surface and one concise status announcement. Distinguish zero inventory from a failed query. Retain the user’s criteria on recoverable errors. Keep a visible text label alongside price changes, success, held and unavailable states.

Use shared Radix dialog semantics, named controls and native form submission where possible. Closing a dialog returns focus to its trigger. Wide tables have their own keyboard-focusable scroll region. The payment sheet’s scroll area and bottom Pay action must fit inside the viewport together. Keep customer details, booking references and ticket credentials out of public cards and shared screenshots.

## Menus and pickers

Use [Picker](apps/web/src/components/ui/picker.tsx) for single-value form fields. Pass a visible label and exact option values, including an empty value for choices such as All categories. The interactive list supports selection, keyboard typeahead and Escape. The native form control preserves submission, reset and validation behavior. Use the shared choice surface for action menus and the disclosure row for inline expandable content.
