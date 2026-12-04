import { Photo } from "./photos";
import { SaveButton } from "./save-button";
import { Heart, Tag, Star } from "lucide-react";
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
export function DealCard({
  o,
  role,
  rating,
  saved = false,
}: {
  o: Offer;
  role?: string;
  rating?: number;
  saved?: boolean;
}) {
  const href = detailHref(o);
  return (
    <li className="offer-card" data-slot-id={o.id}>
      <div className="offer-media">
        <Photo
          category={o.category}
          identity={o.businessId}
          src={o.image}
          alt={o.resource + " at " + o.branch}
        />
        {o.discount > 0 && (
          <span className="discount-stamp">
            <Tag size={13} />
            {o.discount}% off
          </span>
        )}
        {role !== "ADMIN" &&
          (role ? (
            <SaveButton id={o.businessId} name={o.business} saved={saved} />
          ) : (
            <Link
              href={"/sign-in?returnTo=" + encodeURIComponent(href)}
              className="save-heart"
              aria-label={"Sign in to save " + o.business}
            >
              <Heart size={19} />
            </Link>
          ))}
      </div>
      <div className="offer-caption">
        <span>
          {o.category} · {o.locality}
        </span>
        {rating !== undefined && (
          <span className="score">
            <Star size={13} fill="currentColor" />
            {rating.toFixed(1)}
          </span>
        )}
      </div>
      <h3>
        <Link href={href} aria-label={"View slot at " + o.business}>
          {o.business}
        </Link>
      </h3>
      <p>
        {o.service} · {o.duration} min · {o.distance.toFixed(1)} km
      </p>
      <div className="offer-time">
        <Clock3 size={15} />
        <time dateTime={o.startsAt}>{appointment(o.startsAt, o.timezone)}</time>
      </div>
      <div className="offer-foot">
        <span>
          <strong className="quoted-price" key={o.price}>
            {money(o.price)}
          </strong>{" "}
          {o.original > o.price && <s>{money(o.original)}</s>}
        </span>
        <span className="offer-open" aria-hidden>
          <ArrowUpRight size={17} />
        </span>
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
