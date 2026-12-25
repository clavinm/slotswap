import { Temporal } from "@js-temporal/polyfill";
import { Clock3, Star } from "lucide-react";

type Hours = { weekday: number; openMinute: number; closeMinute: number };

function clockTime(minutes: number) {
  return [Math.floor(minutes / 60), minutes % 60]
    .map((part) => String(part).padStart(2, "0"))
    .join(":");
}

export function VenueHours({
  hours,
  holidays,
  timezone,
}: {
  hours: Hours[];
  holidays: { date: Date }[];
  timezone: string;
}) {
  const today = Temporal.Now.plainDateISO(timezone);
  const closures = holidays.map(({ date }) => date.toISOString().slice(0, 10));
  const days = Array.from({ length: 7 }, (_, index) => {
    const date = today.add({ days: index });
    const intervals = hours.filter(
      (entry) => entry.weekday === date.dayOfWeek % 7,
    );
    const times = intervals.map(
      ({ openMinute, closeMinute }) =>
        clockTime(openMinute) + "–" + clockTime(closeMinute),
    );
    const label = closures.includes(date.toString())
      ? "Closed for a holiday"
      : times.join(", ") ||
        (hours.length ? "Closed" : "Hours have not been posted.");
    return {
      weekday: date.toLocaleString("en-IN", { weekday: "long" }),
      label,
    };
  });
  return (
    <section className="visit-hours">
      <h3>Opening hours</h3>
      <dl>
        <div className="visit-today">
          <dt>
            <Clock3 size={16} aria-hidden />
            Today · {days[0].weekday}
          </dt>
          <dd>{days[0].label}</dd>
        </div>
        {hours.length > 0 &&
          days.slice(1).map(({ weekday, label }) => (
            <div key={weekday}>
              <dt>{weekday}</dt>
              <dd>{label}</dd>
            </div>
          ))}
      </dl>
      {closures.length > 0 && (
        <p>
          Holiday closures ·{" "}
          {closures
            .map((date) =>
              Temporal.PlainDate.from(date).toLocaleString("en-IN", {
                day: "numeric",
                month: "short",
                year: "numeric",
              }),
            )
            .join(", ")}
        </p>
      )}
    </section>
  );
}

function ReviewStars({ rating }: { rating: number | null }) {
  return (
    <span
      className="visit-stars"
      role="img"
      aria-label={
        rating === null
          ? "Unrated"
          : `${Number(rating.toFixed(1))} out of 5 stars`
      }
    >
      {[0, 1, 2, 3, 4].map((index) => {
        const fill = Math.min(1, Math.max(0, (rating ?? 0) - index));
        return (
          <span key={index} aria-hidden>
            <Star />
            {fill > 0 && (
              <Star
                className="visit-star-fill"
                style={{ clipPath: `inset(0 ${100 - fill * 100}% 0 0)` }}
              />
            )}
          </span>
        );
      })}
    </span>
  );
}

type VenueReview = {
  id: string;
  rating: number;
  body: string | null;
  booking: { customer: { isDemo: boolean } };
};

export function VenueReviews({
  reviews,
  average,
  total,
}: {
  reviews: VenueReview[];
  average: number | null;
  total: number;
}) {
  return (
    <section
      id="reviews"
      className="visit-panel visit-reviews"
      aria-labelledby="venue-reviews-title"
    >
      <header className="visit-heading">
        <h2 id="venue-reviews-title">Customer reviews</h2>
        <div className="visit-score">
          {average !== null && <strong>{average.toFixed(1)}</strong>}
          <div>
            <ReviewStars rating={average} />
            <small>
              {total
                ? `${total} ${total === 1 ? "review" : "reviews"}`
                : "No customer reviews yet."}
            </small>
          </div>
        </div>
      </header>
      {reviews.length > 0 && (
        <ul className="visit-review-list">
          {reviews.map((review) => (
            <li key={review.id}>
              <ReviewStars rating={review.rating} />
              {review.body?.trim() && <p>{review.body}</p>}
              <small>
                {review.booking.customer.isDemo
                  ? "Demo review"
                  : "Customer appointment"}
              </small>
            </li>
          ))}
        </ul>
      )}
      {reviews.length < total && (
        <p className="visit-review-count">
          Showing {reviews.length} of {total} reviews
        </p>
      )}
    </section>
  );
}
