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
  const input = parseFilters(await searchParams);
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
  const [user, results, categories] = await Promise.all([
    viewer(await headers()),
    search(f),
    database().category.findMany({
      select: { name: true },
      orderBy: { name: "asc" },
    }),
  ]);
  const info = await cardDetails(results.items, user);
  return (
    <main id="main" tabIndex={-1} className="wrap market">
      <LiveUpdates scope={user ? "feed" : "marketplace"} />
      <div className="market-title">
        <h1>Explore appointments</h1>
        <Link
          href="/workspace/customer?section=saved#saved"
          className="action-link"
        >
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
      <div className="market-resultbar">
        <h2>
          {results.total} {results.total === 1 ? "opening" : "openings"}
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
              {...info.get(o.businessId)}
            />
          ))}
        </ul>
      ) : (
        <div className="empty-filter">
          <CalendarSearch aria-hidden />
          <h3>No openings match these filters</h3>
          <p>Try another date or widen your search radius.</p>
          <Link href="/marketplace" className="action-link">
            Show all appointments
          </Link>
        </div>
      )}
      <Pager {...results} href={(page) => marketHref(f, { page })} />
    </main>
  );
}
