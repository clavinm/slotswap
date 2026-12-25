# Local search performance and relevance

Measured on December 13, 2026 against the existing development catalogue. The search index contained 40 eligible resource/service groups. The web application used local PostgreSQL, Redis and a real OpenSearch 3.10.1 node. The warm HTTP measurements include Next.js, transport, retrieval and hydration. They exclude typing debounce, UI rendering and recording time.

## Warm HTTP benchmark

Run `node scripts/search-benchmark.mjs http://localhost:3000` with the hostname the server actually listens on. The script reads live offers, runs catalogue-dependent judgments and warms each route. It then runs 12 batches of eight concurrent requests per route. GET requests incur no new inference or embedding charges.

| Development run, 96 requests per route | Standard search p50 / p95 | Suggestions p50 / p95 |
| --- | --- | --- |
| Before the short suggestion cache | 180 / 243 ms | 90 / 226 ms |
| With outbox-validated suggestion cache, during concurrent verification | 228 / 527 ms | 60 / 87 ms |
| Warm repeat after relevance fixes | 221 / 295 ms | 52 / 76 ms |
| Latest run with cache and usage counters | 137 / 168 ms | 40.4 / 100.7 ms |

In the latest run standard search met the 300 ms p95 target and suggestions exceeded the 100 ms target by 0.7 ms. Both p95 targets were met in the preceding warm repeat. Autocomplete also passed the 100 ms p95 target in the earlier cache-enabled run. Full search exceeded the 300 ms target under concurrent verification. These runs share hardware with other work and do not isolate one change. Validate using a production build, realistic inventory sizes, actual search distribution and separate database and search hosts before setting a release SLO.

## Relevance

The original eight-query baseline repeated each query three times sequentially. Canopy returned 18 openings and Canopy Bejai returned nine. The other six queries returned zero. The same eight inputs after implementation returned the same counts, including the radius query without a customer location. The zero-result rate was 75 percent in both runs. This comparison cannot establish a general increase in recall.

A separate five-query evaluation derives relevant branch/service groups from public live inventory, evaluates the first five grouped results, and skips missing reference categories. All five queries had a relevant first result and ideal binary ordering within the first five. Mean reciprocal rank at five was 1.00, mean NDCG at five was 1.00 and mean recall at five was 0.686. Each of the 14-group categories can return at most five of those groups in the first five results. The five judgments cover Canopy Sports courts, Canopy Bejai, hairct, Court session and saloon in Kadri. They do not evaluate every sport, script, accent or ambiguous intent.

## Provider latency

The hosted interpreter processed a confirmed complex English query in approximately 1.5 s in a development smoke test. A direct k-NN query returned three real catalogue documents. Repeated cached searches and one successful provider call do not establish cold semantic or intent latency percentiles. Synthetic transcription request timings and transcription accuracy are in SEARCH_TEST_REPORT.md. Conversion needs opted-in traffic and a completed attribution window.


Five complex English and Kannada queries submitted to the local interpreter and embedding path took 1.67–5.44 s to confirm on the initial pass. Reading the resulting inventory took 189–310 ms. An initial case returned a gaming session for “practice my shots tomorrow.” After adding activity constraints, that query returned 14 sports groups with a court session first. The Kadri relaxation query returned zero eligible wellness groups, removing a console-session mismatch. In this retest the five grouped reads took 156–266 ms. The other queries covered a rainy afternoon, activities near Bejai and a Kannada request for a badminton court. These five cases provide no general semantic accuracy estimate.
