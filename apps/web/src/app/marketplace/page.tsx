import { venueGuide } from "@/server/marketplace/venue-guide";
import { IntentChips } from "@/features/marketplace/intent-chips";
import { SearchDiscovery } from "@/features/marketplace/discovery";
import { profileEnabled } from "@/server/search/activity";
import { selectedArea } from "@/features/location/preference";
import { areaFilters } from "@/features/location/place";
import { cardDetails } from "@/server/marketplace/card-details";
import {
  CategoryRail,
  FilterChips,
} from "@/features/marketplace/category-rail";
import { CalendarSearch, Heart, List, MapPin } from "lucide-react";
import { headers } from "next/headers";
import { viewer } from "@/server/auth";
import { LiveUpdates } from "@/components/live-updates";
import Link from "next/link";
import { database } from "@slotswap/database";
import { FilterForm } from "@/features/marketplace/filters";
import {
  centre,
  MARKETPLACE_PAGE_SIZE,
  marketHref,
  parseFilters,
  type Params,
} from "@/features/marketplace/query";
import { search } from "@/server/marketplace/search";
import { DealCard, Pager } from "@/features/marketplace/offers";
import { ResultsMap } from "@/features/marketplace/map";
export const metadata = { title: "Explore appointments" };
export default async function Page({
  searchParams,
}: {
  searchParams: Promise<Params>;
}) {
  const params = await searchParams;
  const saved = await selectedArea();
  const fallback =
    saved &&
    !params.location &&
    params.lat === undefined &&
    params.lng === undefined
      ? areaFilters(saved)
      : {};
  const input = parseFilters({
    ...Object.fromEntries(
      Object.entries(fallback).map(([k, v]) => [k, String(v)]),
    ),
    ...params,
  });
  if (!input.success)
    return (
      <main id="main" tabIndex={-1} className="wrap market">
        <h1>Check your filters</h1>
        <p role="alert">
          Choose a valid date, price range and search location.
        </p>
        <Link href="/marketplace" className="action-link">
          Reset filters
        </Link>
      </main>
    );
  const f = input.data;
  const user = await viewer(await headers());
  if (f.q && !params.sort) f.sort = "relevance";
  const personalId =
    user &&
    f.sort === "relevance" &&
    (await profileEnabled(user.id).catch(() => false))
      ? user.id
      : undefined;
  const [results, categories] = await Promise.all([
    search(f, {}, MARKETPLACE_PAGE_SIZE, { grouped: true, personalId }),
    database().category.findMany({
      select: { name: true },
      orderBy: { name: "asc" },
    }),
  ]);
  const guide = venueGuide(f, results.intent);
  const info = await cardDetails(results.items, user);
  return (
    <main id="main" tabIndex={-1} className="wrap market">
      <LiveUpdates scope={user ? "feed" : "marketplace"} />
      <div className="market-title">
        <h1>Explore appointments</h1>
        <Link href="/workspace/customer?section=saved" className="action-link">
          <Heart size={17} aria-hidden />
          Saved businesses
        </Link>
      </div>
      <CategoryRail f={f} names={categories.map((c) => c.name)} />
      <FilterForm
        key={marketHref(f)}
        f={f}
        categories={categories.map((c) => c.name)}
      />
      <FilterChips f={f} />
      {results.correctedQuery && (
        <p className="text-sm" role="status">
          Showing results for{" "}
          <Link
            className="font-semibold underline"
            href={marketHref(f, { q: results.correctedQuery, page: 1 })}
          >
            {results.correctedQuery}
          </Link>
        </p>
      )}
      <IntentChips intent={results.intent} f={f} />
      {!f.q && <SearchDiscovery f={f} />}
      {guide.length > 0 && (
        <details
          key={f.category + "|" + f.q}
          open={Boolean(f.category || f.q)}
          className="my-4 rounded-xl border bg-card p-4"
        >
          <summary className="cursor-pointer font-semibold">
            Mangaluru venue guide
          </summary>
          <p className="my-3 text-sm text-muted-foreground">
            Check availability directly with these venues.
          </p>
          <ul className="grid gap-3 sm:grid-cols-2">
            {guide.map((venue) => (
              <li key={venue.url} className="rounded-xl border bg-card p-4">
                <a
                  className="font-semibold underline underline-offset-4"
                  href={venue.url}
                >
                  {venue.name}
                </a>
                <p className="text-sm text-muted-foreground">
                  {venue.area} · {venue.services}
                </p>
              </li>
            ))}
          </ul>
        </details>
      )}
      <div className="market-resultbar">
        <h2 id="openings" tabIndex={-1} className="scroll-mt-4">
          {results.openings} {results.openings === 1 ? "opening" : "openings"}
        </h2>
        <nav aria-label="Results view">
          {(["list", "map"] as const).map((view) => (
            <Link
              key={view}
              aria-current={f.view === view ? "page" : undefined}
              href={marketHref(f, { view, page: results.page })}
            >
              {view === "map" ? (
                <MapPin size={16} aria-hidden />
              ) : (
                <List size={16} aria-hidden />
              )}
              {view === "map" ? "Map" : "List"}
            </Link>
          ))}
        </nav>
      </div>
      {f.view === "map" && (
        <ResultsMap items={results.items} centre={centre(f)} />
      )}
      {results.total ? (
        <ul className="offer-grid">
          {results.items.map((o) => (
            <DealCard
              key={o.id}
              o={o}
              role={user?.role}
              trackSearch={!!f.q}
              {...info.get(o.businessId)}
            />
          ))}
        </ul>
      ) : (
        <div className="empty-filter">
          <CalendarSearch aria-hidden />
          <h3>No openings match these filters</h3>
          <p>
            {results.needsLocation
              ? "Choose your location to see nearby openings."
              : "Try another date or widen your search radius."}
          </p>
          <Link href="/marketplace" className="action-link">
            Show all appointments
          </Link>
        </div>
      )}
      <Pager
        {...results}
        href={(page) => marketHref(f, { page }) + "#openings"}
      />
    </main>
  );
}
