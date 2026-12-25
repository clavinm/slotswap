# SlotSwap search architecture and deployment

The web marketplace and Flutter Explore query the same TypeScript service. OpenSearch nominates catalogue entries. PostgreSQL decides which slots customers can actually reserve and what each one costs.

## Request and inventory path

1. Suggestions normalize the input, look up edge n-gram matches and hydrate public names from the current catalogue. Typing never starts a model request. The PostgreSQL path also works without OpenSearch.
2. A confirmed query can call the interpretation endpoint. The deterministic parser recognizes units, local calendar expressions, synonyms, spelling corrections, distance and participant counts. Selected complex requests can use a strict structured OpenAI response and cached embedding. Explicit parsed constraints take precedence.
3. The retriever asks OpenSearch for BM25 and eligible k-NN candidates, combines their ranks with reciprocal rank fusion and passes resource/service IDs to PostgreSQL. The fallback uses PostgreSQL text search, literal names and optional pg_trgm. An exact approved venue or branch name is protected from expansion.
4. PostgreSQL checks approval, retirement, holidays, time, capacity, selected location, slot state, current price and discount. Time filters use the branch timezone. Search results are read in a repeatable-read transaction. The existing reservation and checkout paths independently validate each booking.
5. Grouped queries show a representative slot per branch and service, opening count and starting price. Sort options include relevance, distance, price, discount, popularity, rating and start time. An opt-in score uses favourites and categories booked in the last 90 days. Explicit sort choices bypass this score. Inventory SSE refreshes use the existing marketplace connections.

## Synchronization

The two additive migrations create SearchControl, the scoped SearchChange outbox and text indexes. The first successful snapshot enables trigger-based tracking. The existing BullMQ worker checks for changes every five seconds. It reads the latest state of each affected branch, skips identical document hashes, removes stale pairs and periodically reconciles the full catalogue. A PostgreSQL advisory lock serializes writers. The snapshot transaction acknowledges only changes it observed. Failed jobs leave the work available for retry.

The active alias is `slotswap-catalogue`. Rebuilding populates a new physical index and moves the alias after successful indexing and refresh. Prior physical indexes remain available. The worker checks embedding model and dimension metadata before reuse. Public branch, business, service, facility and location fields supply embedding text. The current data model has limited descriptive and amenity metadata.

## Local startup

Follow the root README for PostgreSQL, Redis and the Node version. Configure the server environment using .env.example. For the optional local OpenSearch node, run these commands from the repository root with the existing Compose environment loaded.

```sh
docker compose --profile search up -d opensearch
npm run db:generate
npm run db:migrate
npm run search:reindex
npm run worker
```

Set OPENSEARCH_URL to http://127.0.0.1:19200 for local development. Run the web app with `npm run dev` in another terminal. Without Docker, the same integration works with a compatible local OpenSearch distribution and matching k-NN plugin. The benchmarked host used OpenSearch 3.10.1. Development and test must use separate databases, Redis keyspaces and OpenSearch clusters or disable the test search node.

## Deployment and rollback

1. Verify the target DATABASE_URL and Redis deployment. Back up the database according to the existing deployment procedure. Deploy the additive migrations. The optional pg_trgm extension needs managed-database support.
2. Provide a private, authenticated HTTPS OpenSearch endpoint, CA trust and a role authorized to read documents, update documents, create indexes and move the alias. Configure replica count with OPENSEARCH_REPLICAS for the production topology. Loopback HTTP and the Compose security settings are for development.
3. Load the server-only provider credentials and flags into both web and worker processes. Configure the trusted ingress, quotas and prices. Exclude query strings and X-Voice-Session from proxy access logs and tracing. Confirmed voice searches can carry the edited transcript in the same query parameter as typed search. Use a persistent Redis deployment with sufficient memory and no eviction for budget keys. The local queue reported volatile-lru. Evicted counters can undercount a monthly budget, so verify noeviction and external provider billing alerts on the release target.
4. Start the worker and build the first index. Check its document count, sampled result IDs, vector dimensions and live availability before enabling traffic. Open the administrator’s Search intelligence page for last reconciliation, usage and request latency.
5. Roll out to a small cohort. Measure on representative catalogue sizes, latency, transcription quality and booking outcomes before increasing traffic. The local measurements do not establish production capacity.

To fall back, disable model switches and unset OPENSEARCH_URL for web and worker, then restart them. PostgreSQL search and booking remain available. For an index-only rollback, pause the search writer, point the alias back to the retained compatible index, and restore the matching model configuration before resuming synchronization. Booking tables do not require reversal.

## Investigating failures

A zero result with needsLocation means the customer must select a centre. Inspect current slot status, holiday, deal cutoff, timezone and price before investigating retrieval. For index lag inspect worker failures, oldest SearchChange and lastSyncAt. For live captions, allow unbuffered streaming responses and check shared Redis pub/sub across replicas. For vector failures verify k-NN support, dimensions, budgets, credentials and model access. For an AI timeout the same search can still be typed and filtered. See the API, performance, cost and voice reports for bounds and expected fallbacks.
