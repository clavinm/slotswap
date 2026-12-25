"use client";
import { useEffect, useState } from "react";
import Link from "next/link";
import { marketHref, type Filters } from "./query";
export function SearchDiscovery({ f }: { f: Filters }) {
  const [labels, setLabels] = useState<string[]>([]),
    [source, setSource] = useState("catalogue");
  const [groups, setGroups] = useState<{ title: string; labels: string[] }[]>(
    [],
  );
  const [history, setHistory] = useState<{
    enabled: boolean;
    items: string[];
  } | null>(null);
  const [error, setError] = useState("");
  useEffect(() => {
    const c = new AbortController();
    const near =
      f.lat !== undefined && f.lng !== undefined
        ? "?lat=" + f.lat + "&lng=" + f.lng
        : "";
    fetch("/api/search/trending" + near, { signal: c.signal })
      .then((r) => r.json())
      .then((d) => {
        if (!c.signal.aborted && Array.isArray(d.items)) {
          setSource(d.source);
          setLabels(d.items);
          setGroups(d.groups ?? []);
        }
      })
      .catch(() => {});
    fetch("/api/search/history", { signal: c.signal })
      .then(async (r) => {
        if (r.ok) {
          const d = await r.json();
          if (!c.signal.aborted) setHistory(d);
        }
      })
      .catch(() => {});
    return () => c.abort();
  }, [f.lat, f.lng]);
  async function change(method: "POST" | "DELETE") {
    try {
      const r = await fetch(
        "/api/search/history" +
          (method === "POST" ? "?enabled=" + !history?.enabled : ""),
        { method },
      );
      if (!r.ok) throw new Error();
      setHistory(await r.json());
      setGroups((old) =>
        old.filter((g) => g.title !== "Recently viewed businesses"),
      );
      setError("");
    } catch {
      setError("Could not update search preferences.");
    }
  }
  return (
    <section className="catalogue-discovery" aria-label="Search discovery">
      {labels.length > 0 && (
        <div>
          <strong>
            {source === "trending"
              ? "Trending searches"
              : "Explore by category"}
          </strong>
          {labels.slice(0, 6).map((label) => (
            <Link
              key={label}
              href={marketHref(f, { q: label, page: 1, sort: "relevance" })}
            >
              {label}
            </Link>
          ))}
        </div>
      )}
      {groups.map((group) => (
        <div key={group.title}>
          <strong>{group.title}</strong>
          {group.labels.map((label) => {
            const suffix: Record<string, string> = {
              "Popular near you": " within 5 km",
              "Popular this weekend": " this weekend",
              "Available today": " today",
              "Last-minute deals": " last minute offers",
            };
            return (
              <Link
                key={label}
                href={marketHref(f, {
                  q: label + (suffix[group.title] ?? ""),
                  page: 1,
                  sort: "relevance",
                })}
              >
                {label}
              </Link>
            );
          })}
        </div>
      ))}
      {history && (
        <details>
          <summary>Search history and personalization</summary>
          <p>
            When enabled, SlotSwap remembers your searches, uses favourites and
            recent booking categories to rank results and measures whether a
            search leads to a booking.
          </p>
          <button onClick={() => change("POST")}>
            {history.enabled
              ? "Turn off personalized search"
              : "Turn on personalized search"}
          </button>
          {history.enabled && history.items.length > 0 && (
            <div>
              <strong>Recent searches</strong>
              {history.items.map((label) => (
                <Link key={label} href={marketHref(f, { q: label, page: 1 })}>
                  {label}
                </Link>
              ))}
              <button onClick={() => change("DELETE")}>Clear history</button>
            </div>
          )}
          {error && <p role="alert">{error}</p>}
        </details>
      )}
    </section>
  );
}
