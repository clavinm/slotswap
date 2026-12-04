import { headers } from "next/headers";
import { viewer } from "@/server/auth";
import { database } from "@slotswap/database";
import Image from "next/image";
import Link from "next/link";
import { ArrowUpRight, ArrowRight, MapPin, Search, Clock3 } from "lucide-react";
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
  places,
} from "@/features/marketplace/query";
export const dynamic = "force-dynamic";
export default async function Home() {
  const [user, offers, nearby, categories] = await Promise.all([
    viewer(await headers()),
    search({ ...defaults, discount: 1, sort: "discount" }, {}, 72),
    search({ ...defaults, sort: "distance" }, {}, 72),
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
            Mangaluru, Karnataka
          </span>
          <h1>
            Last-minute plans.
            <br />
            <em>First-class deals.</em>
          </h1>
          <p>
            Courts, salon appointments and gaming sessions that just opened up
            near you.
          </p>
          <div className="hero-links">
            <Link className="hero-action" href="/marketplace">
              Explore deals <ArrowRight size={17} />
            </Link>
            <Link
              className="partner-link"
              href="/workspace/customer?section=partner#partner"
            >
              Become a partner <ArrowUpRight size={15} />
            </Link>
          </div>
          <form className="hero-search" action="/marketplace">
            <Search size={17} />
            <input
              name="q"
              aria-label="Search local experiences"
              placeholder="Search experiences"
            />
            <select aria-label="Search neighbourhood" name="location">
              {Object.keys(places).map((n) => (
                <option key={n}>{n}</option>
              ))}
            </select>
            <button aria-label="Search deals">
              <ArrowRight size={16} />
            </button>
          </form>
        </div>
        <figure className="feature">
          <Image
            src="/images/tennis.webp"
            fill
            priority
            sizes="(max-width:700px) 95vw, 50vw"
            alt="A player serving on a sunlit clay tennis court"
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
                <Link href={String(url)}>
                  See all <ArrowRight size={15} />
                </Link>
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
          <Link href="/workspace/customer?section=partner#partner">
            List your business <ArrowUpRight size={16} />
          </Link>
        </div>
        <ol>
          {[
            "Empty appointment",
            "Deal published",
            "Customer books",
            "Revenue recovered",
          ].map((s) => (
            <li key={s}>{s}</li>
          ))}
        </ol>
      </section>
      <footer className="product-footer">
        <div>
          <b>slotswap.</b>
          <p>Good things come last minute.</p>
        </div>
        <nav aria-label="Footer">
          <a href="#categories">Explore categories</a>
          <Link href="/marketplace">Browse deals</Link>
          <Link href="/workspace/customer">Bookings & support</Link>
          <Link href="/workspace/customer?section=partner#partner">
            Partner registration
          </Link>
        </nav>
        <small>Demo marketplace · Legal terms pending publication</small>
      </footer>
    </main>
  );
}
