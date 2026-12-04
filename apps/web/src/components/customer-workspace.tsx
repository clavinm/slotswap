import Link from "next/link";
import { headers } from "next/headers";
import { redirect } from "next/navigation";
import {
  ArrowUpRight,
  Bell,
  CalendarDays,
  Heart,
  ListChecks,
  Plus,
  Ticket,
  UserRound,
} from "lucide-react";
import { viewer } from "@/server/auth";
import {
  customerBookings,
  type CustomerBooking,
} from "@/server/workspace-rows";
import {
  bookingHistory,
  bookingsPerPage,
  customerHref,
  type BookingHistory,
  type CustomerSection,
} from "@/lib/customer-sections";
import { appointment, money } from "@/features/marketplace/query";
import { BookingAction } from "@/features/booking/action";
import { Photo } from "@/features/marketplace/photos";
import { CustomerAccount } from "@/features/marketplace/account";
import { LiveUpdates } from "./live-updates";

const sections = {
  bookings: { label: "Bookings", title: "My bookings", icon: Ticket },
  saved: { label: "Saved", title: "Saved businesses", icon: Heart },
  waitlists: { label: "Waitlists", title: "Waitlists", icon: ListChecks },
  notifications: { label: "Alerts", title: "Notifications", icon: Bell },
  profile: { label: "Profile", title: "Account settings", icon: UserRound },
} as const;

const statusLabels: Record<CustomerBooking["status"], string> = {
  PENDING: "Pending",
  RESERVED: "Payment due",
  PAYMENT_PENDING: "Payment pending",
  CONFIRMED: "Confirmed",
  CANCELLED: "Cancelled",
  EXPIRED: "Expired",
  COMPLETED: "Completed",
  REFUND_PENDING: "Refund pending",
  REFUNDED: "Refunded",
};

function BookingCard({ booking }: { booking: CustomerBooking }) {
  const {
    id,
    venue,
    service,
    branch,
    startsAt,
    timezone,
    status,
    expiresAt,
    pricePaise,
  } = booking;
  const payable = status === "RESERVED" || status === "PAYMENT_PENDING";
  const ticket = status === "CONFIRMED";
  return (
    <li className="booking-card">
      <div className="booking-thumb">
        <Photo
          category={booking.category}
          identity={venue}
          src={booking.photo}
          sizes="84px"
        />
      </div>
      <div className="booking-copy">
        <div className="booking-card-title">
          <h3>{venue}</h3>
          <span className="booking-status" data-status={status}>
            {statusLabels[status]}
          </span>
        </div>
        <p>
          {service}
          {branch !== venue && <> · {branch}</>}
        </p>
        <time dateTime={startsAt.toISOString()}>
          <CalendarDays size={15} aria-hidden />
          {appointment(startsAt.toISOString(), timezone)}
        </time>
        {payable && expiresAt && (
          <small className="booking-hold">
            Hold ends{" "}
            {new Intl.DateTimeFormat("en-IN", {
              timeZone: timezone,
              hour: "numeric",
              minute: "2-digit",
            }).format(expiresAt)}
          </small>
        )}
      </div>
      <div className="booking-card-actions">
        <strong>{money(pricePaise)}</strong>
        <Link className="action-link booking-open" href={"/checkout/" + id}>
          {payable
            ? "Continue payment"
            : ticket
              ? "View ticket"
              : "View booking"}
          <ArrowUpRight size={15} aria-hidden />
        </Link>
        {booking.canCancel && (
          <BookingAction
            endpoint={"/api/bookings/" + id + "/cancel"}
            body={{}}
            label="Cancel reservation"
            variant="ghost"
          />
        )}
      </div>
    </li>
  );
}

export async function CustomerWorkspace({
  section,
  history,
  page,
  inboxPage,
}: {
  section?: CustomerSection;
  history: BookingHistory;
  page: number;
  inboxPage: number;
}) {
  const user = await viewer(await headers());
  if (!user)
    redirect(
      section
        ? "/sign-in?returnTo=" + encodeURIComponent(customerHref(section))
        : "/sign-in",
    );
  if (user.role === "ADMIN") redirect("/workspace");

  const active = section ?? "bookings";
  const title =
    active === "partner" ? "Partner registration" : sections[active].title;
  const rows = section ? [] : await customerBookings(user.id, history, page);
  const historyUrl = (filter: BookingHistory, n = 1) =>
    customerHref() + "?history=" + filter + (n > 1 ? "&page=" + n : "");

  return (
    <main id="main" tabIndex={-1} className="wrap customer-page">
      <LiveUpdates scope="feed" />
      <div className="customer-layout">
        <aside className="customer-rail">
          <nav aria-label="Account sections">
            {Object.entries(sections).map(([key, { label, icon: Icon }]) => (
              <Link
                key={key}
                href={customerHref(
                  key === "bookings" ? undefined : (key as CustomerSection),
                )}
                aria-current={
                  key === active || (active === "partner" && key === "profile")
                    ? "page"
                    : undefined
                }
              >
                <Icon size={17} aria-hidden />
                {label}
              </Link>
            ))}
          </nav>
        </aside>
        <div className="customer-content">
          <div className="customer-title">
            <h1>{title}</h1>
            {!section && (rows.length > 0 || history !== "upcoming") && (
              <Link className="action-link customer-new" href="/marketplace">
                <Plus size={17} aria-hidden />
                <span>Find a slot</span>
              </Link>
            )}
          </div>
          {!section ? (
            <section id="bookings" aria-label="Booking list">
              <nav
                className="booking-filters"
                aria-label="Booking history filters"
              >
                {(
                  Object.entries(bookingHistory) as [BookingHistory, string][]
                ).map(([key, label]) => (
                  <Link
                    key={key}
                    href={historyUrl(key)}
                    aria-current={key === history ? "page" : undefined}
                  >
                    {label}
                  </Link>
                ))}
              </nav>
              {rows.length ? (
                <ul className="booking-list">
                  {rows.slice(0, bookingsPerPage).map((booking) => (
                    <BookingCard key={booking.id} booking={booking} />
                  ))}
                </ul>
              ) : (
                <div className="bookings-empty">
                  <Ticket size={25} aria-hidden />
                  <h2>
                    {history === "upcoming"
                      ? "No upcoming bookings"
                      : "No bookings here yet"}
                  </h2>
                  <p>
                    {history === "upcoming"
                      ? "Choose a court, salon, or gaming session and it’ll appear here."
                      : "Choose another filter to see your bookings."}
                  </p>
                  <Link
                    className="action-link"
                    href={
                      history === "upcoming"
                        ? "/marketplace"
                        : historyUrl("upcoming")
                    }
                  >
                    {history === "upcoming" ? "Find a slot" : "View upcoming"}
                  </Link>
                </div>
              )}
              {(page > 1 || rows.length > bookingsPerPage) && (
                <nav
                  className="booking-page-nav"
                  aria-label="Booking history pages"
                >
                  {page > 1 && (
                    <Link
                      className="action-link"
                      href={historyUrl(history, page - 1)}
                    >
                      Previous
                    </Link>
                  )}
                  <span>Page {page}</span>
                  {rows.length > bookingsPerPage && (
                    <Link
                      className="action-link"
                      href={historyUrl(history, page + 1)}
                    >
                      Next
                    </Link>
                  )}
                </nav>
              )}
            </section>
          ) : (
            <CustomerAccount
              section={section}
              inboxPage={inboxPage}
              user={user}
            />
          )}
        </div>
      </div>
    </main>
  );
}
