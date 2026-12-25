import { HomeVoiceSearch } from "@/features/marketplace/home-voice-search";
import { AreaPicker } from "@/features/location/picker";
import { selectedArea } from "@/features/location/preference";
import { areaFilters } from "@/features/location/place";
import { headers } from "next/headers";
import { viewer } from "@/server/auth";
import { database } from "@slotswap/database";
import { Photo } from "@/features/marketplace/photos";
import Link from "next/link";
import { MapPin, Search, Clock3 } from "lucide-react";
import { Hero } from "@/components/hero";
import { Directory } from "@/components/directory";
import { LiveUpdates } from "@/components/live-updates";
import { search, type Offer } from "@/server/marketplace/search";
import { cardDetails } from "@/server/marketplace/card-details";
import { DealCard } from "@/features/marketplace/offers";
import {
  defaults,
  detailHref,
  money,
  appointment,
} from "@/features/marketplace/query";
export const dynamic = "force-dynamic";
export default async function Home() {
  const area = await selectedArea();
  const filters = { ...defaults, ...(area ? areaFilters(area) : {}) };
  const [user, offers, nearby, categories] = await Promise.all([
    viewer(await headers()),
    search({ ...filters, discount: 1, sort: "discount" }, {}, 72),
    search({ ...filters, sort: "distance" }, {}, 72),
    database().category.findMany({
      orderBy: { name: "asc" },
      select: { name: true },
    }),
  ]);
  const seen = new Set<string>();
  function distinct(items: Offer[]) {
    const selected: Offer[] = [];
    for (const o of items) {
      if (seen.has(o.businessId)) continue;
      seen.add(o.businessId);
      selected.push(o);
      if (selected.length === 4) break;
    }
    return selected;
  }
  const best = distinct(offers.items);
  const near = distinct(nearby.items);
  const featured = offers.items.find((o) => o.category === "Sports courts");
  const info = await cardDetails([...best, ...near], user);
  return (
    <main className="wrap landing" id="main" tabIndex={-1}>
      <LiveUpdates scope={user ? "feed" : "marketplace"} />
      <Hero>
        <div className="intro">
          <span className="city-label">
            <MapPin size={14} />
            {area?.name || "Local appointments"}
          </span>
          <h1>Make the most of an open slot.</h1>
          <p>Find a court, a table, a workspace or an appointment near you.</p>
          <form className="hero-search" action="/marketplace">
            <Search size={17} />
            <input
              name="q"
              autoComplete="off"
              aria-label="Search local experiences"
              placeholder="Find a slot"
            />
            <HomeVoiceSearch />
            <AreaPicker variant="hero" />
            {area &&
              Object.entries(areaFilters(area)).map(([name, value]) => (
                <input key={name} type="hidden" name={name} value={value} />
              ))}
            <button type="submit" aria-label="Search deals">
              Search
            </button>
          </form>
          <Link className="hero-browse" href="/marketplace">
            Browse all openings
          </Link>
        </div>
        <figure className="feature">
          <Photo
            category={featured?.category ?? "Sports courts"}
            service={featured?.service ?? "tennis"}
            identity={featured?.businessId ?? "tennis"}
            src={featured?.image}
            priority
            sizes="(max-width:700px) 100vw, 50vw"
            alt={
              featured
                ? featured.resource + " at " + featured.branch
                : undefined
            }
          />
          {featured && (
            <figcaption>
              <div className="feature-info">
                <span className="feature-meta">
                  <Clock3 size={14} />
                  {appointment(featured.startsAt, featured.timezone)}
                </span>
                <strong>
                  <Link href={detailHref(featured)}>{featured.business}</Link>
                </strong>
              </div>
              <span className="pricing">
                {money(featured.price)}
                <s>{money(featured.original)}</s>
              </span>
            </figcaption>
          )}
        </figure>
      </Hero>
      <Directory names={categories.map((c) => c.name)} />
      {[
        [best, "Best deals near you", "/marketplace?sort=discount&discount=1"],
        [near, "More to explore nearby", "/marketplace?sort=distance"],
      ].map(
        ([items, title, url]) =>
          (items as Offer[]).length > 0 && (
            <section className="deal-shelf" key={String(title)}>
              <div className="shelf-head">
                <h2>{String(title)}</h2>
                <Link href={String(url)}>See all</Link>
              </div>
              <ul className="offer-grid">
                {(items as Offer[]).map((o) => (
                  <DealCard
                    key={o.id}
                    o={o}
                    role={user?.role}
                    {...info.get(o.businessId)}
                  />
                ))}
              </ul>
            </section>
          ),
      )}
      <section className="partner-band">
        <div>
          <h2>Turn an empty slot into a booking.</h2>
          <p>
            Publish an opening, set your price and track the revenue you
            recover.
          </p>
          <Link href="/workspace/customer?section=partner">
            List your business
          </Link>
        </div>
      </section>
      <footer className="product-footer">
        <p>Good things come last minute.</p>
        <nav aria-label="Footer">
          <a href="#categories">Explore categories</a>
          <Link href="/marketplace">Browse deals</Link>
          <Link href="/workspace/customer">Bookings & support</Link>
          <Link href="/workspace/customer?section=partner">
            Partner registration
          </Link>
        </nav>
        <small>Demo marketplace · Legal terms pending publication</small>
      </footer>
    </main>
  );
}
