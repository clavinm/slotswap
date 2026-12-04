import { Picker } from "@/components/ui/picker";
import { BranchMap } from "@/features/marketplace/map";
import { Photo } from "@/features/marketplace/photos";
import { ArrowLeft, Star, MapPin, Clock3 } from "lucide-react";
import { Prisma } from "@prisma/client";
import { LiveUpdates } from "@/components/live-updates";
import Link from "next/link";
import { headers } from "next/headers";
import { notFound } from "next/navigation";
import { z } from "zod";
import { database } from "@slotswap/database";
import { viewer } from "@/server/auth";
import { search } from "@/server/marketplace/search";
import {
  appointment,
  money,
  defaults,
  type Params,
} from "@/features/marketplace/query";
import { Pager } from "@/features/marketplace/offers";
import { SaveBusiness, ReserveSelection } from "@/features/marketplace/actions";
import { Countdown } from "@/features/marketplace/time";
import { cancellationLeadMinutes } from "@slotswap/domain";
const minute = (v: number) =>
  Math.floor(v / 60)
    .toString()
    .padStart(2, "0") +
  ":" +
  (v % 60).toString().padStart(2, "0");
export default async function Listing({
  params,
  searchParams,
}: {
  params: Promise<{ id: string }>;
  searchParams: Promise<Params>;
}) {
  const { id } = await params,
    query = await searchParams;
  const parsed = z
    .object({
      branch: z.uuid().optional(),
      slot: z.uuid().optional(),
      date: z.iso.date().optional(),
      resource: z.preprocess(
        (v) => (v === "" ? undefined : v),
        z.uuid().optional(),
      ),
      page: z.coerce.number().int().positive().max(1000000).default(1),
    })
    .safeParse(query);
  if (!z.uuid().safeParse(id).success || !parsed.success) notFound();
  const { branch: branchId, slot, page, date, resource } = parsed.data,
    db = database();
  const business = await db.business.findFirst({
    where: { id, status: "APPROVED", archivedAt: null },
    select: {
      name: true,
      cancelLeadMinutes: true,
      refundBps: true,
      branches: {
        orderBy: [{ name: "asc" }, { id: "asc" }],
        select: { id: true, name: true },
      },
    },
  });
  if (!business) notFound();
  const branch = await db.businessBranch.findFirst({
    where: {
      business: { id, status: "APPROVED", archivedAt: null },
      id: branchId ?? business.branches[0]?.id,
    },
    include: {
      resources: { where: { archivedAt: null }, orderBy: { name: "asc" } },
      services: {
        where: { archivedAt: null },
        include: { category: true },
        orderBy: { name: "asc" },
      },
      hours: { orderBy: [{ weekday: "asc" }, { openMinute: "asc" }] },
      holidays: {
        where: {
          date: { gte: new Date(new Date().toISOString().slice(0, 10)) },
        },
        orderBy: { date: "asc" },
        take: 14,
      },
    },
  });
  if (branchId && !branch) notFound();
  const user = await viewer(await headers());
  const [inventory, requested, reviews, saved] = await Promise.all([
    branch
      ? search(
          { ...defaults, page, date },
          { branchId: branch.id, resourceId: resource },
          12,
        )
      : null,
    branch && slot
      ? search(defaults, { branchId: branch.id, slotId: slot }, 1)
      : null,
    db.review.findMany({
      where: {
        booking: {
          status: "COMPLETED",
          slot: { resource: { branch: { businessId: id } } },
        },
      },
      orderBy: { id: "asc" },
      take: 6,
      select: {
        id: true,
        rating: true,
        body: true,
        booking: { select: { customer: { select: { isDemo: true } } } },
      },
    }),
    user
      ? db.favourite.findUnique({
          where: { userId_businessId: { userId: user.id, businessId: id } },
          select: { id: true },
        })
      : null,
  ]);
  const selected = slot ? requested?.items[0] : undefined;
  const base = "/marketplace/" + id,
    local = branch ? base + "?branch=" + branch.id : base;
  const signIn =
    "/sign-in?returnTo=" +
    encodeURIComponent(local + (slot ? "&slot=" + slot : ""));
  const lead = business.cancelLeadMinutes ?? cancellationLeadMinutes();
  const pictures = Array.from(
    new Set(
      branch?.resources
        .flatMap((r) => r.imageUrls)
        .filter((url) => /^https:\/\//i.test(url)) ?? [],
    ),
  );
  const category = branch?.services[0]?.category.name ?? "Appointments";
  const dates = branch
    ? await db.$queryRaw<
        { day: string }[]
      >`SELECT DISTINCT to_char(s."startsAt" AT TIME ZONE ${branch.timezone},'YYYY-MM-DD') AS day FROM "Slot" s JOIN "Resource" r ON s."resourceId"=r.id JOIN "Service" v ON s."serviceId"=v.id WHERE s."branchId"=${branch.id}::uuid AND s."startsAt">CURRENT_TIMESTAMP AND s."retiredAt" IS NULL AND r."archivedAt" IS NULL AND v."archivedAt" IS NULL ${resource ? Prisma.sql`AND r.id=${resource}::uuid` : Prisma.empty} ORDER BY day LIMIT 45`
    : [];
  const unavailable =
    branch && date
      ? await db.$queryRaw<
          { id: string; status: string; startsAt: Date; name: string }[]
        >`SELECT s.id,s.status,s."startsAt",r.name FROM "Slot" s JOIN "Resource" r ON r.id=s."resourceId" JOIN "Service" v ON v.id=s."serviceId" WHERE s."branchId"=${branch.id}::uuid AND s."startsAt">CURRENT_TIMESTAMP AND (s."startsAt" AT TIME ZONE ${branch.timezone})::date=${date}::date AND s."retiredAt" IS NULL AND r."archivedAt" IS NULL AND v."archivedAt" IS NULL AND s.status IN ('HELD','BOOKED','BLOCKED') ${resource ? Prisma.sql`AND r.id=${resource}::uuid` : Prisma.empty} ORDER BY s."startsAt" LIMIT 48`
      : [];
  const filtered =
    local +
    (date ? "&date=" + date : "") +
    (resource ? "&resource=" + resource : "");
  const periods = ["Morning", "Afternoon", "Evening"];
  const period = (iso: string) => {
    const hour = Number(
      new Intl.DateTimeFormat("en-GB", {
        timeZone: branch?.timezone,
        hour: "2-digit",
        hourCycle: "h23",
      }).format(new Date(iso)),
    );
    return periods[hour < 12 ? 0 : hour < 17 ? 1 : 2];
  };
  return (
    <main id="main" tabIndex={-1} className="wrap market listing">
      <LiveUpdates scope={user ? "feed" : "marketplace"} />
      <Link className="back-to-market" href="/marketplace">
        <ArrowLeft size={16} aria-hidden />← All appointments
      </Link>
      <div className="market-title">
        <h1>{business.name}</h1>
        {user ? (
          user.role !== "ADMIN" && <SaveBusiness id={id} saved={!!saved} />
        ) : (
          <Link href={signIn}>Sign in to save</Link>
        )}
      </div>
      {branch && (
        <>
          <nav className="branch-tabs" aria-label="Listing branches">
            {business.branches.map((b) => (
              <Link
                key={b.id}
                href={base + "?branch=" + b.id}
                aria-current={b.id === branch.id ? "page" : undefined}
              >
                {b.name}
              </Link>
            ))}
          </nav>
          <div className="listing-lead">
            <div className="listing-cover">
              <Photo
                priority
                category={category}
                identity={business.name}
                src={pictures[0]}
                alt={branch.name + " venue"}
                sizes="(max-width:700px) 93vw, 65vw"
              />
            </div>
            <div className="venue-intro">
              <span className="city-label">
                <MapPin size={15} />
                {branch.locality}, Mangaluru
              </span>
              <h2>
                {category} at {branch.name}
              </h2>
              <p>{branch.services.map((s) => s.name).join(" · ")}</p>
              {reviews.length > 0 && (
                <a className="action-link muted-action" href="#reviews">
                  <Star size={16} /> Read customer reviews
                </a>
              )}
              <a href="#slots" className="action-link">
                Choose a time <span aria-hidden>↓</span>
              </a>
            </div>
          </div>
          <div className="listing-columns">
            <section id="slots" className="slot-panel">
              <h2>Available slots</h2>
              <p>
                {branch.name} · {branch.locality} · {branch.timezone}
              </p>
              {slot && !selected && (
                <p role="status">
                  That slot is no longer available. Choose another opening
                  below.
                </p>
              )}
              <nav className="date-strip" aria-label="Appointment dates">
                <Link
                  aria-current={!date ? "date" : undefined}
                  href={local + (resource ? "&resource=" + resource : "")}
                >
                  All dates
                </Link>
                {dates.map(({ day }) => (
                  <Link
                    key={day}
                    aria-current={date === day ? "date" : undefined}
                    href={
                      local +
                      "&date=" +
                      day +
                      (resource ? "&resource=" + resource : "")
                    }
                  >
                    {new Date(day + "T12:00:00Z").toLocaleDateString("en-IN", {
                      weekday: "short",
                      day: "numeric",
                      month: "short",
                      timeZone: "Asia/Kolkata",
                    })}
                  </Link>
                ))}
              </nav>
              <form className="resource-picker">
                <input name="branch" type="hidden" value={branch.id} />
                {date && <input type="hidden" name="date" value={date} />}
                <label>
                  Resource{" "}
                  <Picker
                    label="Resource"
                    name="resource"
                    defaultValue={resource ?? ""}
                    options={[
                      { value: "", label: "All resources" },
                      ...branch.resources.map((r) => ({
                        value: r.id,
                        label: r.name,
                      })),
                    ]}
                  />
                </label>
                <button type="submit">Show times</button>
              </form>
              {periods.map((label) => {
                const group =
                  inventory?.items.filter(
                    (o) => period(o.startsAt) === label,
                  ) ?? [];
                const closed = unavailable.filter(
                  (o) => period(o.startsAt.toISOString()) === label,
                );
                return (
                  group.length + closed.length > 0 && (
                    <section className="slot-group" key={label}>
                      <h3>
                        <Clock3 size={14} />
                        {label}
                      </h3>
                      <ul className="slot-list">
                        {group.map((o) => (
                          <li key={o.id}>
                            <Link
                              aria-current={
                                selected?.id === o.id ? "true" : undefined
                              }
                              href={
                                filtered +
                                "&page=" +
                                inventory?.page +
                                "&slot=" +
                                o.id +
                                "#reservation"
                              }
                            >
                              <time>{appointment(o.startsAt, o.timezone)}</time>
                              <small>
                                {o.resource} · {money(o.price)}
                              </small>
                              <span>
                                {selected?.id === o.id
                                  ? "Selected"
                                  : o.discount
                                    ? o.discount + "% off · Select"
                                    : "Select"}
                              </span>
                            </Link>
                          </li>
                        ))}
                        {closed.map((o) => (
                          <li key={o.id} data-unavailable="true">
                            <div>
                              {appointment(
                                o.startsAt.toISOString(),
                                branch.timezone,
                              )}
                              <small>
                                {o.name} ·{" "}
                                {o.status === "HELD"
                                  ? "Held"
                                  : o.status === "BOOKED"
                                    ? "Booked"
                                    : "Unavailable"}
                              </small>
                            </div>
                          </li>
                        ))}
                      </ul>
                    </section>
                  )
                );
              })}
              {!inventory?.items.length && (
                <p>No available slots at this branch.</p>
              )}
              {inventory && (
                <Pager {...inventory} href={(n) => filtered + "&page=" + n} />
              )}
            </section>
            <aside className="booking-side">
              {" "}
              {selected && (
                <section
                  id="reservation"
                  className="selected-slot"
                  aria-label="Selected appointment"
                >
                  <span className="city-label">Your appointment</span>
                  <h3>{selected.service}</h3>
                  <p>
                    {appointment(selected.startsAt, selected.timezone)} ·{" "}
                    {selected.duration} min
                  </p>
                  <p>
                    {selected.resource} · Up to {selected.capacity}{" "}
                    {selected.capacity === 1 ? "guest" : "guests"}
                  </p>
                  <p className="summary-amount">
                    Final amount
                    <br />
                    <strong className="quoted-price" key={selected.price}>
                      {money(selected.price)}
                    </strong>{" "}
                    {selected.price < selected.original && (
                      <>
                        <s>{money(selected.original)}</s> ·{" "}
                        {selected.discount > 0 &&
                          selected.discount + "% off · "}
                        Save {money(selected.original - selected.price)}
                      </>
                    )}
                  </p>
                  {selected.nextPriceAt && (
                    <Countdown pricing cutoff={selected.nextPriceAt} />
                  )}
                  {selected.cutoffAt && (
                    <Countdown cutoff={selected.cutoffAt} />
                  )}
                  {user ? (
                    user.role === "ADMIN" ? (
                      <p>Use a personal booking account to reserve.</p>
                    ) : (
                      <ReserveSelection
                        slotId={selected.id}
                        price={selected.price}
                        dealId={selected.dealId}
                      />
                    )
                  ) : (
                    <Link className="market-cta" href={signIn}>
                      Sign in to reserve
                    </Link>
                  )}
                </section>
              )}
              {!selected && (
                <div className="selected-slot">
                  <h3>Book an appointment</h3>
                  <p>Choose an available time to see the final price.</p>
                  <a href="#slots">View times</a>
                </div>
              )}
            </aside>
          </div>
          <section className="branch-info">
            <h2>At this branch</h2>
            <p>{branch.locality}, Mangaluru</p>
            <a
              className="market-text"
              href={
                "https://www.openstreetmap.org/?mlat=" +
                branch.latitude +
                "&mlon=" +
                branch.longitude +
                "#map=17/" +
                branch.latitude +
                "/" +
                branch.longitude
              }
            >
              View location on OpenStreetMap
            </a>
            <h3>Services</h3>
            {branch.services.length ? (
              <ul>
                {branch.services.map((s) => (
                  <li key={s.id}>
                    {s.name} · {s.durationMinutes} min · {money(s.pricePaise)}
                  </li>
                ))}
              </ul>
            ) : (
              <p>No services listed.</p>
            )}
            <BranchMap
              items={inventory?.items ?? []}
              centre={[branch.latitude, branch.longitude]}
            />
            <h3>Facilities</h3>
            {branch.resources.length ? (
              <ul>
                {branch.resources.map((r) => (
                  <li key={r.id}>
                    {r.name} · Capacity {r.capacity}
                  </li>
                ))}
              </ul>
            ) : (
              <p>No facilities listed.</p>
            )}
            <h3>Opening hours</h3>
            {branch.hours.length ? (
              <ul>
                {branch.hours.map((h) => (
                  <li key={h.id}>
                    {
                      [
                        "Sunday",
                        "Monday",
                        "Tuesday",
                        "Wednesday",
                        "Thursday",
                        "Friday",
                        "Saturday",
                      ][h.weekday]
                    }{" "}
                    · {minute(h.openMinute)}–{minute(h.closeMinute)}
                  </li>
                ))}
              </ul>
            ) : (
              <p>Hours have not been posted.</p>
            )}
            {branch.holidays.length > 0 && (
              <p>
                Closed on{" "}
                {branch.holidays
                  .map((h) => h.date.toISOString().slice(0, 10))
                  .join(", ")}
                .
              </p>
            )}
            <h3>Cancellation policy</h3>
            <p>
              Eligible cancellation refund · {business.refundBps / 100}% of the
              paid amount.
            </p>
            <p>
              Release an active hold from My bookings.{" "}
              {lead
                ? "Cancel a confirmed booking more than " +
                  lead +
                  " minutes before it starts."
                : "Cancel a confirmed booking before the appointment starts."}
            </p>
          </section>
          {pictures.length > 0 && (
            <section>
              <h2>Branch photos</h2>
              <div className="branch-gallery">
                {pictures.map((url, i) => (
                  <a key={url} href={url} target="_blank" rel="noreferrer">
                    {/* Owner-provided HTTPS images load directly in the browser. */}
                    {/* eslint-disable-next-line @next/next/no-img-element */}
                    <img
                      src={url}
                      alt={branch.name + " facility photo " + (i + 1)}
                      loading="lazy"
                      referrerPolicy="no-referrer"
                    />
                  </a>
                ))}
              </div>
            </section>
          )}
        </>
      )}
      {branch && (
        <div className="mobile-bookbar">
          <span>
            {selected ? money(selected.price) : "Available appointments"}
          </span>
          <a href={selected ? "#reservation" : "#slots"}>
            {selected ? "Review appointment" : "Choose a time"}
          </a>
        </div>
      )}
      {!branch && <p>No branches are listed yet.</p>}
      <section className="reviews" id="reviews">
        <h2>Customer reviews</h2>
        {reviews.length ? (
          reviews.map((r) => (
            <blockquote key={r.id}>
              <strong>{r.rating}/5</strong>
              <p>{r.body}</p>
              <small>
                {r.booking.customer.isDemo
                  ? "Demo review"
                  : "Completed appointment"}
              </small>
            </blockquote>
          ))
        ) : (
          <p>No reviews from completed appointments yet.</p>
        )}
      </section>
    </main>
  );
}
