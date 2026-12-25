# AI usage and cost controls

Set OPENAI_API_KEY in the server and worker secret environments. Never prefix it NEXT_PUBLIC or pass it through a Flutter build. The defaults are gpt-6-luna for interpretation, text-embedding-3-small at 1536 dimensions for embedding, and gpt-transcribe for recorded speech. These three routes were exercised with the development account. Model availability depends on the deployment account. Change the OPENAI_SEARCH_MODEL, OPENAI_EMBEDDING_MODEL, OPENAI_EMBEDDING_DIMENSIONS and OPENAI_TRANSCRIPTION_MODEL variables to select another compatible model. Changing embedding configuration requires rebuilding the index.

Autocomplete, ordinary searches and price/date parsing incur zero OpenAI calls. Confirmed complex queries can use structured responses, with a one-hour intent cache and in-process coalescing. Embeddings are batched and cached for seven days by content, model and dimensions. The worker compares document hashes before rebuilding. Recorded transcription begins when capture ends. Opt-in live mode transcribes during capture. A live failure may also use the recorded path.

| Estimate using the configured defaults | USD |
| --- | ---: |
| 1,000 input tokens and 200 output tokens | 0.00020 |
| 1,000,000 embedding tokens | 0.02000 |
| 15 seconds of optional live transcription | 0.00425 |
| 15 seconds of recorded transcription | 0.001125 |

Redis atomically reserves the estimated maximum before each external request. Successful requests settle usage using reported tokens or validated audio duration. An uncertain timeout retains its reservation. Internal units are millionths of a dollar and estimates round up. The lower of the environment cap and administrator cap applies. Default daily request limits are 500 for interpretation, 500 for embedding and 100 for transcription, with a combined monthly estimate limit of USD 25. A budget warning appears in Search intelligence at 80 percent. The provider invoice is authoritative. Redis resets, eviction, deployment isolation and rate changes affect local estimates.

Prices and models are deployment inputs. Update the four AI_*_USD_* environment variables to reflect the account’s actual rates. Check official model and privacy documentation during release. [Query model](https://developers.openai.com/api/docs/models/gpt-6-luna) · [Embedding model](https://developers.openai.com/api/docs/models/text-embedding-3-small) · [Speech model](https://developers.openai.com/api/docs/models/gpt-transcribe) · [Provider data controls](https://developers.openai.com/api/docs/guides/your-data)


To permit model switching from Search intelligence, list compatible account-enabled models in OPENAI_ALLOWED_SEARCH_MODELS and OPENAI_ALLOWED_TRANSCRIPTION_MODELS. The deployment default is always selectable. Configure prices conservatively for the most expensive enabled model. Intent cache keys include the selected model. Embedding model and dimensions stay paired across the writer and reader.

The configured live estimate is USD 0.017 per minute. Live sessions reserve their maximum duration and settle on a completed transcript. Incomplete sessions retain the conservative reservation. [Live transcription model pricing](https://developers.openai.com/api/docs/models/gpt-live-transcribe)
