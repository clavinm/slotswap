import { headers } from "next/headers";
import { redirect } from "next/navigation";
import Link from "next/link";
import { database } from "@slotswap/database";
import { allowedModels, settings } from "@slotswap/domain/search/settings";
import { indexClient } from "@slotswap/domain/search/provider";
import { viewer } from "@/server/auth";
import { trending, metrics } from "@/server/search/activity";
import { Controls } from "./controls";
export default async function Page() {
  const user = await viewer(await headers());
  if (!user) redirect("/sign-in");
  if (user.role !== "ADMIN") redirect("/workspace");
  const [cfg, data, control, healthy, oldestChange, topics] = await Promise.all(
    [
      settings(),
      metrics().catch(() => null),
      database().searchControl.findUnique({ where: { id: 1 } }),
      indexClient()
        ?.ping()
        .then((r) => r.body)
        .catch(() => false),
      database().searchChange.findFirst({
        orderBy: { createdAt: "asc" },
        select: { createdAt: true },
      }),
      trending().catch(() => []),
    ],
  );
  return (
    <main id="main" className="wrap workspace grid gap-6">
      <Link href="/workspace/admin">Platform overview</Link>
      <h1>Search intelligence</h1>
      <section>
        <h2>Today’s search activity</h2>
        <p>UTC reporting day</p>
        {data ? (
          <dl className="grid gap-2 sm:grid-cols-3">
            {Object.entries({
              "Opted-in sessions (30-minute idle window)":
                data.counts.sessions ?? 0,
              "Autocomplete selections per request": data.counts
                .suggestionRequests
                ? (
                    (100 * Number(data.counts.suggestionSelected ?? 0)) /
                    Number(data.counts.suggestionRequests)
                  ).toFixed(1) + "%"
                : "No requests",
              "Transcriptions per audio upload": data.counts.voiceUploads
                ? (
                    (100 * Number(data.counts.transcribed ?? 0)) /
                    Number(data.counts.voiceUploads)
                  ).toFixed(1) + "%"
                : "No audio uploads",
              "Confirmed searches": data.counts.confirmed ?? 0,
              "Result requests": data.counts.results ?? 0,
              "Distinct opted-in accounts": data.accounts,
              ...Object.fromEntries(
                ["text", "voice"].flatMap((source) => {
                  const n = Number(data.counts[source + "Searches"] ?? 0);
                  return [
                    [
                      "Search-to-booking · " + source,
                      n
                        ? (
                            (Number(data.counts[source + "Converted"] ?? 0) *
                              100) /
                            n
                          ).toFixed(1) +
                          "% (" +
                          n +
                          " opted-in searches)"
                        : "No opted-in searches",
                    ],
                    [
                      "Click-through · " + source,
                      n
                        ? (
                            (Number(data.counts[source + "Clicked"] ?? 0) *
                              100) /
                            n
                          ).toFixed(1) + "%"
                        : "No opted-in searches",
                    ],
                  ];
                }),
              ),
              "Suggestion cache hit rate":
                Number(data.counts.suggestionCacheHit ?? 0) +
                Number(data.counts.suggestionCacheMiss ?? 0)
                  ? (
                      (100 * Number(data.counts.suggestionCacheHit ?? 0)) /
                      (Number(data.counts.suggestionCacheHit ?? 0) +
                        Number(data.counts.suggestionCacheMiss ?? 0))
                    ).toFixed(1) + "%"
                  : "No requests",
              "Empty result requests": data.counts.zeroResults ?? 0,
              "Result opens": data.counts.resultOpened ?? 0,
              "Autocomplete selections": data.counts.suggestionSelected ?? 0,
              "Audio uploads": data.counts.voiceUploads ?? 0,
              "Completed transcriptions": data.counts.transcribed ?? 0,
              "Mean search latency":
                data.meanMs === null ? "No samples" : data.meanMs + " ms",
              "Transcription p95":
                data.transcriptionP95 === null
                  ? "No samples"
                  : data.transcriptionP95 + " ms",
              "Search p95":
                data.p95Ms === null ? "No samples" : data.p95Ms + " ms",
            }).map(([k, v]) => (
              <div className="rounded-xl border p-4" key={k}>
                <dt>{k}</dt>
                <dd className="text-xl font-bold">{v}</dd>
              </div>
            ))}
          </dl>
        ) : (
          <p>Activity metrics are temporarily unavailable.</p>
        )}
      </section>
      {data && Object.keys(data.filters).length > 0 && (
        <section>
          <h2>Filters used</h2>
          <ul>
            {Object.entries(data.filters)
              .sort((a, b) => Number(b[1]) - Number(a[1]))
              .map(([name, count]) => (
                <li key={name}>
                  {name} · {count} requests
                </li>
              ))}
          </ul>
        </section>
      )}
      {topics.length > 0 && (
        <section>
          <h2>Trending searches</h2>
          <p>{topics.join(" · ")}</p>
        </section>
      )}
      {data && (
        <section>
          <h2>AI usage this month</h2>
          <p>
            Estimated provider cost $
            {(Number(data.meter.estimatedMicroUsd ?? 0) / 1000000).toFixed(5)} ·
            Budget ${cfg.monthlyBudgetUsd}
          </p>
          <p>
            {data.meter.input ?? 0} input tokens · {data.meter.output ?? 0}{" "}
            output tokens · {data.meter.embedding ?? 0} embedding tokens ·{" "}
            {Number(data.meter.audioSeconds ?? 0).toFixed(1)} recorded audio
            seconds · {Number(data.meter.liveSeconds ?? 0).toFixed(1)} live
            audio seconds
          </p>
          {data.reserved >= cfg.monthlyBudgetUsd * 800000 && (
            <p role="status">
              Search AI has reached 80% of its configured monthly budget.
            </p>
          )}
        </section>
      )}
      <section>
        <h2>Catalogue index</h2>
        <p>
          {healthy ? "Connected" : "PostgreSQL fallback"} ·{" "}
          {control?.indexedCount ?? 0} indexed service and facility pairs
        </p>
        <p>
          {oldestChange
            ? "Oldest pending change · " + oldestChange.createdAt.toISOString()
            : "No pending catalogue changes"}
        </p>
        <p>Last synchronized {control?.lastSyncAt?.toISOString() ?? "—"}</p>
      </section>
      <p>
        Available interpretation models · {allowedModels("intent").join(", ")}
        <br />
        Available transcription models · {allowedModels("voice").join(", ")}
      </p>
      <Controls initial={JSON.stringify(cfg, null, 2)} />
    </main>
  );
}
