import { ResultLink } from "./result-link";
import { Photo } from "./photos";
import { SaveButton } from "./save-button";
import { Heart, Tag, Star } from "lucide-react";
import Link from "next/link";
import { Gamepad2, Scissors, Volleyball, Clock3 } from "lucide-react";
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
  reviewCount = 0,
  saved = false,
  trackSearch = false,
}: {
  o: Offer;
  role?: string;
  rating?: number;
  reviewCount?: number;
  saved?: boolean;
  trackSearch?: boolean;
}) {
  const href = detailHref(o);
  return (
    <li className="offer-card" data-slot-id={o.id}>
      <div className="offer-media">
        <Photo
          category={o.category}
          service={o.service}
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
        {rating !== undefined && reviewCount > 0 && (
          <span className="score">
            <Star size={13} fill="currentColor" />
            {rating.toFixed(1)} · {reviewCount}
          </span>
        )}
      </div>
      <h3>
        <ResultLink href={href} business={o.business} track={trackSearch} />
      </h3>
      <p>
        {o.service} · {o.duration} min · {o.distance.toFixed(1)} km
      </p>
      {o.availableCount && (
        <p>
          {o.availableCount} {o.availableCount === 1 ? "opening" : "openings"} ·
          From {money(o.startingPrice ?? o.price)}
        </p>
      )}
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
  const start = Math.max(1, Math.min(page - 1, pages - 2));
  const numbers = [
    ...new Set([1, start, start + 1, Math.min(start + 2, pages), pages]),
  ].sort((a, b) => a - b);
  return (
    <nav aria-label="Results pages" className="results-pagination">
      {page > 1 ? (
        <Link className="page-step" rel="prev" href={href(page - 1)}>
          Previous
        </Link>
      ) : (
        <span className="page-step" aria-disabled="true">
          Previous
        </span>
      )}
      <ol className="page-numbers">
        {numbers.map((n, index) => (
          <li key={n}>
            {index > 0 && n - numbers[index - 1] > 1 && (
              <span className="page-gap" aria-hidden="true">
                …
              </span>
            )}
            {n === page ? (
              <span
                className="page-number"
                aria-label={`Page ${n} of ${pages}`}
                aria-current="page"
              >
                {n}
              </span>
            ) : (
              <Link
                className="page-number"
                aria-label={`Page ${n}`}
                href={href(n)}
              >
                {n}
              </Link>
            )}
          </li>
        ))}
      </ol>
      <span className="compact-page-count" aria-current="page">
        Page {page} of {pages}
      </span>
      {page < pages ? (
        <Link className="page-step" rel="next" href={href(page + 1)}>
          Next
        </Link>
      ) : (
        <span className="page-step" aria-disabled="true">
          Next
        </span>
      )}
    </nav>
  );
}
