# Search verification report

## Web, backend and index

Verification used the dedicated local slotswap_test database and test Redis for suites that write fixtures. The local development catalogue was read for benchmarks and used to build the development index. The migration, build, test and reindex paths do not require a reset of development inventory.

| Check | Observed result |
| --- | --- |
| Prisma generation and Next.js production build | Passed |
| Node domain/database/worker suite | 81 passed, including opt-in attribution, budget enforcement, model permissions and spelling recovery. One opt-in OpenSearch test ran separately and passed |
| Web and API end-to-end suite | 58 passed with Google Chrome, including five search tests |
| Reservation contention | Three scenarios passed. 100 customers competing for one slot produced one hold and 99 conflicts. Redis failure and reconnect checked |
| Isolated OpenSearch integration | Passed initial snapshot, update, repeat sync, business suspension, alias swap and old-index retention on a test alias |
| Production npm dependency audit | Zero reported vulnerabilities |
| Flutter | 69 unit/widget tests passed, including the native bounded PCM-to-WAV fallback. Flutter analysis passed. Both the Android emulator and the iOS 26.5 simulator passed the two dedicated search tests, including voice-unavailable recovery, a typed price filter and live native PCM transcription |

The existing Android marketplace journey also passed Home, pagination, search, explicit price sorting, grid mode, opening a real venue from a result, the empty state and clearing filters. The journey now scrolls to offscreen controls and waits for the venue request to finish.

The browser voice tests use a synthetic media stream and an intercepted transcription response. They check a denied microphone, real browser recording and automatic stop, media track cleanup, editable transcript and search navigation. A separate provider check exercised the real upload and transcription endpoint. No customer recordings were used.

The repository-wide format check reports seven files outside the search changes, in the business catalogue, marketplace actions, management/reporting, workspace rows and seed code.

## Live voice checks

A bounded synthetic English sample exercised the real gpt-live-transcribe WebSocket through the application relay. The first delta arrived after 1.23 s and the final transcript after 3.70 s from stream establishment, including real-time audio pacing. A separate Chrome run supplied the same generated speech to its microphone, saw partial text while recording, accepted 12 live requests, used zero fallback uploads, reviewed “Find a salon under five hundred rupees” and navigated to marketplace results. The results endpoint parsed the spoken amount as ₹500 and all returned prices met that limit. A domain regression test covers the spoken budget. On Android and iOS simulators, the native client also streamed a generated PCM fixture to the real provider and received partial words and a final transcript.

## Speech checks

Short synthetic samples used system text-to-speech voices. Timings are complete local HTTP requests to the configured provider, excluding synthesis and recording. Exact text WER is token edit distance divided by reference length, case-folded with punctuation removed. Differences in script or number formatting count as edits even where the meaning is preserved.

| Sample | Result |
| --- | --- |
| English haircut query | Real endpoint returned “Find a haircut appointment under 500 rupees.” |
| Indian English, Rishi, explicit English | “Find a salon under five hundred rupees” became “Find a salon under 500 rupees.” The price was preserved. 2.64 s |
| Hindi, automatic | The nine-word reference returned exactly in Hindi. WER 0/9, 2.16 s |
| Kannada, automatic | Seven target words were rendered in Devanagari. WER 7/7 against the Kannada-script reference, 2.03 s |
| Kannada, explicit Kannada | Same generated sentence returned exactly in Kannada script with tomorrow and six o’clock intact. WER 0/7, 1.20 s |
| Hindi/English, automatic | Two English tokens became Devanagari transliterations. WER 2/5, 1.51 s |
| Generated white noise, 10 dB signal-to-noise ratio | With an explicit language hint English preserved “salon under 500 rupees”. Kannada preserved “tomorrow at six” and mistranscribed the three activity/action words (WER 3/7). |
| Indian English, Aman | The generated sample failed container/duration validation. It supplies no transcription-quality measurement |

A generated Kannada-script Tulu request, “ಎಂಕ್ ಕದ್ರಿ ಸಲೂನ್ ಬೋಡು”, returned all seven eligible Kadri salon groups through live and recorded transcription. The audio used the macOS Soumya Kannada voice. Typed tests also compare Latin-script and Kannada-script booking phrases with equivalent English constraints.

These are small smoke tests. Native-speaker Tulu recognition, background noise, systematic silence recognition, iOS hardware, extended microphone interruption and broad multilingual word error rates remain unverified. The browser and device allow customers to edit a recognized query. Conversion percentages should only be interpreted with an adequately sized opted-in cohort.
