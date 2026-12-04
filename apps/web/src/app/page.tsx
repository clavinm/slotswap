import { Hero } from "@/components/hero";
import { headers } from "next/headers";
import { viewer } from "@/server/auth";
import { LiveUpdates } from "@/components/live-updates";
import Image from "next/image";
import Link from "next/link";
import { ArrowDown, ArrowUpRight, Clock3, MapPin } from "lucide-react";
import { database } from "@slotswap/database";
import { Directory } from "@/components/directory";
import { search } from "@/server/marketplace/search";
import {
  defaults,
  money,
  detailHref,
  appointment,
} from "@/features/marketplace/query";
export const dynamic = "force-dynamic";
export default async function Home() {
  const db = database();
  const [user, featured, categories, review] = await Promise.all([
    viewer(await headers()),
    search({ ...defaults, category: "Sports courts", discount: 1 }, {}, 1),
    db.category.findMany({ select: { name: true }, orderBy: { name: "asc" } }),
    db.review.findFirst({
      where: {
        booking: {
          status: "COMPLETED",
          customer: { isDemo: true },
          slot: {
            resource: {
              branch: { business: { status: "APPROVED", archivedAt: null } },
            },
          },
        },
      },
      orderBy: { id: "asc" },
      select: { body: true, rating: true },
    }),
  ]);
  const o = featured.items[0];
  return (
    <main id="main" className="wrap" tabIndex={-1}>
      <LiveUpdates scope={user ? "feed" : "marketplace"} />
      <Hero>
        <div className="intro">
          <h1>
            Make time for
            <br />a better deal.
          </h1>
          <p>
            Find last-minute openings at sports courts, salons and gaming
            centres around Mangaluru.
          </p>
          <div className="hero-links">
            <Link className="hero-action" href="/marketplace">
              Find an appointment <ArrowUpRight size={17} aria-hidden />
            </Link>
            <a className="hero-secondary" href="#categories">
              Explore categories <ArrowDown size={15} />
            </a>
          </div>
        </div>
        <figure className="feature">
          <Image
            src="/images/tennis.webp"
            alt="A tennis player serving on a sunlit clay court"
            fill
            priority
            sizes="(max-width: 700px) 100vw, 52vw"
          />
          {o && (
            <figcaption>
              <div className="feature-info">
                <span className="feature-meta">
                  <Clock3 size={15} />
                  {appointment(o.startsAt, o.timezone)} · {o.duration} min
                </span>
                <strong>
                  <Link href={detailHref(o)}>{o.business}</Link>
                </strong>
              </div>
              <span className="pricing">
                {money(o.price)} <s>{money(o.original)}</s>
              </span>
            </figcaption>
          )}
        </figure>
      </Hero>
      <Directory names={categories.map((c) => c.name)} />
      <div className="home-guide">
        <section>
          <h2>How SlotSwap works</h2>
          <p>
            Choose a time and resource, check the price, then reserve the
            opening. Your booking shows the price and the time your hold ends.
          </p>
          <Link href="/marketplace">Browse open slots</Link>
        </section>
        <section>
          <h2>Have a slot to fill?</h2>
          <p>
            Register your business to list services, manage opening hours and
            offer appointments across branches.
          </p>
          <Link href="/workspace">Open your workspace</Link>
        </section>
      </div>
      {review && (
        <blockquote className="home-review">
          <small>Demo customer review · {review.rating}/5</small>
          <p>{review.body}</p>
        </blockquote>
      )}
      <section className="home-faq">
        <h2>Common questions</h2>
        <details>
          <summary>Can I browse without signing in?</summary>
          <p>
            Yes. Sign in when you want to save a business or reserve an
            appointment.
          </p>
        </details>
        <details>
          <summary>Can I search without sharing my location?</summary>
          <p>
            Choose a neighbourhood or enter coordinates in the marketplace
            filters.
          </p>
        </details>
      </section>
      <footer>
        <span>SlotSwap</span>
        <span>
          <MapPin size={14} />
          Mangaluru, Karnataka
        </span>
      </footer>
    </main>
  );
}
