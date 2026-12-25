# Search API

All routes are same-origin. Configure the Flutter API origin as documented in the mobile README. GET requests for results or suggestions never initiate paid model work.

| Method and path | Inputs | Returned data |
| --- | --- | --- |
| GET /api/search | Marketplace filters, q up to 100 characters, grouped=true, optional omit | items, total groups or slots, openings, page, pages, originalQuery, normalizedQuery, correctedQuery, intent, appliedFilters, needsLocation, businesses, services, categories, requestId and executionMs |
| GET /api/marketplace | Existing marketplace parameters | Existing items, total, page and pages contract |
| GET /api/search/suggestions | q | Array named suggestions containing group and label, plus requestId |
| GET /api/search/categories | None | categories with public labels |
| GET /api/search/trending | None | items, source and live discovery groups. Optional lat/lng selects nearby popularity. Source is catalogue until qualifying counts exist |
| POST /api/search/interpret | q in query string | Validated intent. Only explicit submissions should call this endpoint |
| GET /api/search/voice | None | available, maxSeconds and live |
| POST /api/search/voice | Multipart field audio, optional language=en, hi or kn | transcript, nullable detectedLanguage and requestId |
| POST /api/search/voice/live | Optional language | Private newline-delimited JSON with session capability, deltas and final transcript |
| PATCH /api/search/voice/live | X-Voice-Session header, PCM16 chunks or action=finish / cancel | 204 when delivered, 410 after expiry |
| GET /api/search/history | Signed-in session | enabled and private items |
| POST /api/search/history | Signed-in session, enabled=true or false | Updated preferences and history |
| DELETE /api/search/history | Signed-in session | Cleared items and current preference |
| POST /api/search/events | type=suggestionSelected or resultOpened | 204 |
| POST /api/workspace/admin/search | Administrator, existing workspace mutation protocol | Audited configure or reindex action |

For example, a GET of `/api/search?q=haircut+under+300&grouped=true` returns only eligible offers priced at or below 30000 paise. The URL’s explicit min and max filters use rupees. Returned prices and intent.maxPricePaise use integer paise. The existing display discount uses whole percent, while intent.minDiscountBps uses basis points. Grouped cards identify an actual slot. Starting price and earliest time can belong to different slots in that same group.

Use a centre for nearby requests. Pass validated lat/lng and optional radius in kilometres. Supply date as YYYY-MM-DD. Sort values are relevance, soonest, price, discount, distance, rating and popular. To remove one parsed chip, send its intent field name in comma-separated omit, preserving the original q. For pagination use the server’s pages value. Marketplace inventory can change between page requests.

Invalid filters return 400. Private history requires sign-in. Rate or budget limits can return 429. Voice validates media bytes, packet duration, track count and upload size, and returns 413, 415 or 422 for rejected recordings. A provider outage can return 503. Client applications can retry a recording or continue with typed search.

Confirmed voice submissions may send source=voice. Opted-in signed-in users can receive a temporary searchId. A resultOpened event can include searchId and slot. The server validates ownership, uses a 30-minute click window and counts conversion only after the existing worker observes a real booking confirmation for that customer and slot. Rates use opted-in searches as the denominator. Short-lived attribution keys contain no raw query. Clearing history invalidates pending attribution for that account.


Administrator settings accept one-way aliases, corrections and categoryAliases. For example, `{"Sports courts":{"practice":["court"]}}` scopes a term to the Sports courts category. Add both directions to enable a reciprocal mapping. The models object accepts intent and voice identifiers allowed by the deployment. The voiceLimits object accepts seconds and megabytes and can tighten the deployment limits. The existing idempotency and audit requirements apply to each change.
