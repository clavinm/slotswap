import Link from "next/link";
import {
  Gamepad2,
  Scissors,
  Volleyball,
  Clock3,
  ArrowUpRight,
} from "lucide-react";
import type { Offer } from "@/server/marketplace/search";
import { money, appointment, detailHref } from "./query";
import { Countdown } from "./time";
export function CategoryMark({ category }: { category: string }) {
  const Icon =
    category === "Salons"
      ? Scissors
      : category === "Gaming centres"
        ? Gamepad2
        : Volleyball;
  return <Icon aria-hidden size={21} />;
}
export function OfferCard({ o }: { o: Offer }) {
  return (
    <li className="offer-card" data-slot-id={o.id}>
      {o.image?.startsWith("https://") && (
        // Facility images are hosted by the owner and requested directly by the browser.
        // eslint-disable-next-line @next/next/no-img-element
        <img
          className="offer-photo"
          src={o.image}
          alt={o.resource + " at " + o.branch}
          loading="lazy"
          referrerPolicy="no-referrer"
        />
      )}
      <div className="offer-top">
        <span>
          <CategoryMark category={o.category} />
          {o.category}
        </span>
        {o.discount > 0 && <b>{o.discount}% off</b>}
      </div>
      <h3>
        <Link href={detailHref(o)}>{o.business}</Link>
      </h3>
      <p>
        {o.branch} · {o.distance.toFixed(1)} km
      </p>
      <div className="offer-time">
        <Clock3 size={15} />
        <time dateTime={o.startsAt}>{appointment(o.startsAt, o.timezone)}</time>
      </div>
      <p>
        {o.service} · {o.duration} min
      </p>
      <div className="offer-foot">
        <span>
          <strong key={o.price} className="quoted-price">
            {money(o.price)}
          </strong>{" "}
          {o.original > o.price && (
            <>
              <s>{money(o.original)}</s> · Save {money(o.original - o.price)}
            </>
          )}
        </span>
        <Link aria-label={"View slot at " + o.business} href={detailHref(o)}>
          View slot <ArrowUpRight size={15} aria-hidden />
        </Link>
      </div>
      {o.nextPriceAt && <Countdown pricing cutoff={o.nextPriceAt} />}
      {o.cutoffAt && <Countdown cutoff={o.cutoffAt} />}
    </li>
  );
}
export function Pager({
  page,
  pages,
  href,
}: {
  page: number;
  pages: number;
  href: (n: number) => string;
}) {
  if (pages <= 1) return null;
  return (
    <nav aria-label="Results pages" className="market-pager">
      {page > 1 && <Link href={href(page - 1)}>Previous</Link>}
      <span>
        Page {page} of {pages}
      </span>
      {page < pages && <Link href={href(page + 1)}>Next</Link>}
    </nav>
  );
}
