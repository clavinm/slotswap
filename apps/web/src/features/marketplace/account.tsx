import Link from "next/link";
import {
  ArrowLeft,
  ArrowRight,
  Bell,
  Building2,
  CalendarClock,
  CircleCheck,
  ListChecks,
  Mail,
  MapPin,
  Tag,
  Ticket,
} from "lucide-react";
import { database } from "@slotswap/database";
import { Card } from "@/components/ui/card";
import { AreaPicker } from "../location/picker";
import { SignOut } from "@/components/sign-out";
import { Register } from "@/features/business/forms";
import { customerHref, type CustomerSection } from "@/lib/customer-sections";
import { JoinWaitlist, LeaveWaitlist, MarkRead, Preferences } from "./alerts";
import { AccountName, SaveBusiness } from "./actions";
import { appointment, money } from "./query";

const inboxDay = new Intl.DateTimeFormat("en-IN", {
  timeZone: "Asia/Kolkata",
  weekday: "long",
  day: "numeric",
  month: "long",
  year: "numeric",
});
const inboxTime = new Intl.DateTimeFormat("en-IN", {
  timeZone: "Asia/Kolkata",
  hour: "numeric",
  minute: "2-digit",
});

function AlertIcon({ kind }: { kind: string }) {
  if (kind === "booking.confirmed" || kind === "booking.completed")
    return <CircleCheck aria-hidden size={19} />;
  if (kind.startsWith("waitlist.") || kind.startsWith("deal."))
    return <Tag aria-hidden size={19} />;
  if (kind.startsWith("reservation.") || kind.includes("reminder"))
    return <CalendarClock aria-hidden size={19} />;
  if (kind.startsWith("booking.")) return <Ticket aria-hidden size={19} />;
  return <Bell aria-hidden size={19} />;
}

async function SavedBusinesses({ userId }: { userId: string }) {
  const db = database();
  const saved = await db.favourite.findMany({
    where: {
      userId,
      business: { status: "APPROVED", archivedAt: null },
    },
    select: { business: { select: { id: true, name: true } } },
    orderBy: { business: { name: "asc" } },
  });
  return (
    <Card id="saved" className="customer-panel">
      {saved.length ? (
        <ul>
          {saved.map(({ business: b }) => (
            <li className="desk-row" key={b.id}>
              <Link className="action-link" href={"/marketplace/" + b.id}>
                {b.name}
              </Link>
              <SaveBusiness id={b.id} saved />
            </li>
          ))}
        </ul>
      ) : (
        <p>
          No saved businesses yet.{" "}
          <Link className="action-link" href="/marketplace">
            Explore appointments
          </Link>
        </p>
      )}
    </Card>
  );
}

async function Waitlists({ userId }: { userId: string }) {
  const db = database();
  const approved = { status: "APPROVED" as const, archivedAt: null };
  const [waitlists, categories, businesses, resources] = await Promise.all([
    db.waitlist.findMany({
      where: { userId, endsAt: { gt: new Date() } },
      orderBy: { startsAt: "asc" },
      select: {
        id: true,
        locality: true,
        startsAt: true,
        endsAt: true,
        maxPricePaise: true,
        business: { select: { name: true } },
        resource: { select: { name: true } },
        category: { select: { name: true } },
      },
    }),
    db.category.findMany({
      orderBy: { name: "asc" },
      select: { id: true, name: true },
    }),
    db.business.findMany({
      where: approved,
      orderBy: { name: "asc" },
      select: { id: true, name: true },
    }),
    db.resource.findMany({
      where: { archivedAt: null, branch: { business: approved } },
      orderBy: { name: "asc" },
      select: {
        id: true,
        name: true,
        branch: {
          select: {
            businessId: true,
            name: true,
            business: { select: { name: true } },
          },
        },
      },
    }),
  ]);
  return (
    <section id="waitlists" className="waitlist-view" aria-label="Waitlists">
      <div className="waitlist-banner">
        <div className="waitlist-banner-copy">
          <h2>Get a heads-up when a slot opens.</h2>
          <p>
            Tell us what works for you. We’ll alert you when a matching deal
            becomes available.
          </p>
          <JoinWaitlist
            categories={categories}
            businesses={businesses}
            resources={resources.map((r) => ({
              id: r.id,
              name: [r.branch.business.name, r.branch.name, r.name].join(" · "),
              businessId: r.branch.businessId,
            }))}
          />
        </div>
        <div className="waitlist-signal" aria-hidden>
          <Bell size={31} />
        </div>
      </div>
      <section className="waitlist-entries" aria-labelledby="active-waitlists">
        <h2 id="active-waitlists">
          Active waitlists{" "}
          {waitlists.length > 0 && <span>{waitlists.length}</span>}
        </h2>
        {waitlists.length ? (
          <ul className="waitlist-list">
            {waitlists.map((w) => (
              <li key={w.id} className="waitlist-row">
                <span className="account-symbol">
                  <ListChecks size={20} aria-hidden />
                </span>
                <div>
                  <h3>{w.category.name}</h3>
                  <p>
                    <MapPin size={14} aria-hidden /> {w.locality}
                    {w.business && " · " + w.business.name}
                    {w.resource && " · " + w.resource.name}
                  </p>
                  <p>
                    <CalendarClock size={14} aria-hidden />{" "}
                    <time dateTime={w.startsAt.toISOString()}>
                      {appointment(w.startsAt.toISOString(), "Asia/Kolkata")}
                    </time>{" "}
                    –{" "}
                    <time dateTime={w.endsAt.toISOString()}>
                      {appointment(w.endsAt.toISOString(), "Asia/Kolkata")}
                    </time>{" "}
                    IST
                  </p>
                </div>
                <div className="waitlist-row-actions">
                  <strong>Up to {money(w.maxPricePaise)}</strong>
                  <LeaveWaitlist id={w.id} />
                </div>
              </li>
            ))}
          </ul>
        ) : (
          <div className="account-empty-row">
            <span className="account-symbol">
              <ListChecks size={19} aria-hidden />
            </span>
            <p>No active waitlists.</p>
          </div>
        )}
      </section>
    </section>
  );
}

async function Notifications({
  userId,
  inboxPage,
}: {
  userId: string;
  inboxPage: number;
}) {
  const db = database();
  const visible = { userId, inApp: true };
  const [notifications, unread, account] = await Promise.all([
    db.notification.findMany({
      where: visible,
      orderBy: [{ createdAt: "desc" }, { id: "desc" }],
      skip: (inboxPage - 1) * 10,
      take: 11,
      select: {
        id: true,
        kind: true,
        message: true,
        createdAt: true,
        readAt: true,
        href: true,
      },
    }),
    db.notification.count({ where: { ...visible, readAt: null } }),
    db.user.findUniqueOrThrow({
      where: { id: userId },
      select: { alertChannels: true },
    }),
  ]);
  const days = new Map<string, typeof notifications>();
  for (const notice of notifications.slice(0, 10)) {
    const day = inboxDay.format(notice.createdAt);
    const entries = days.get(day) ?? [];
    entries.push(notice);
    days.set(day, entries);
  }
  const pageHref = (page: number) =>
    customerHref("notifications") + (page > 1 ? "&inbox=" + page : "");

  return (
    <section
      id="notifications"
      className="alerts-inbox"
      aria-label="Notifications"
    >
      <header className="inbox-toolbar">
        <p className="inbox-unread" aria-live="polite">
          <span aria-hidden /> {unread} unread
        </p>
        <Preferences enabled={account.alertChannels} />
      </header>
      {days.size ? (
        <div className="inbox-feed">
          {[...days].map(([day, entries]) => (
            <section className="inbox-day" key={day}>
              <h2>{day}</h2>
              <ul>
                {entries.map((n) => (
                  <li className="inbox-row" key={n.id} data-unread={!n.readAt}>
                    <span className="account-symbol">
                      <AlertIcon kind={n.kind} />
                    </span>
                    <div className="alert-copy">
                      {n.href ? (
                        <Link href={n.href} className="alert-title">
                          {n.message}
                        </Link>
                      ) : (
                        <p className="alert-title">{n.message}</p>
                      )}
                      <time dateTime={n.createdAt.toISOString()}>
                        {inboxTime.format(n.createdAt)} IST
                      </time>
                    </div>
                    {!n.readAt && <MarkRead id={n.id} />}
                  </li>
                ))}
              </ul>
            </section>
          ))}
        </div>
      ) : (
        <div className="account-empty-row">
          <span className="account-symbol">
            <Bell size={19} aria-hidden />
          </span>
          <p>
            {inboxPage === 1
              ? "No notifications yet."
              : "No alerts on this page."}
          </p>
        </div>
      )}
      {(inboxPage > 1 || notifications.length > 10) && (
        <nav className="inbox-pages" aria-label="Notification pages">
          {inboxPage > 1 && (
            <Link
              className="action-link muted-action"
              href={pageHref(inboxPage - 1)}
            >
              <ArrowLeft size={15} aria-hidden /> Newer alerts
            </Link>
          )}
          {notifications.length > 10 && (
            <Link
              className="action-link muted-action"
              href={pageHref(inboxPage + 1)}
            >
              Older alerts <ArrowRight size={15} aria-hidden />
            </Link>
          )}
        </nav>
      )}
    </section>
  );
}

function Profile({ user }: { user: { name: string; email: string } }) {
  const initials = user.name
    .trim()
    .split(/\s+/u)
    .slice(0, 2)
    .map((word) => Array.from(word)[0])
    .join("")
    .toLocaleUpperCase("en-IN");
  return (
    <section
      id="profile"
      className="customer-profile"
      aria-label="Account settings"
    >
      <div className="profile-identity">
        <span className="profile-initials" aria-hidden>
          {initials || <Mail size={25} />}
        </span>
        <div>
          <h2>{user.name}</h2>
          <p>
            <Mail size={15} aria-hidden /> {user.email}
          </p>
        </div>
      </div>
      <div className="profile-settings">
        <section className="profile-edit" aria-labelledby="personal-details">
          <h2 id="personal-details">Personal details</h2>
          <AccountName name={user.name} />
        </section>
        <section
          className="profile-shortcuts"
          aria-label="Location, partner and session"
        >
          <div className="profile-area">
            <strong>Location</strong>
            <AreaPicker variant="profile" />
          </div>
          <Link className="profile-partner" href={customerHref("partner")}>
            <span className="account-symbol">
              <Building2 size={18} aria-hidden />
            </span>
            <span>
              <strong>Become a partner</strong>
              <small>List your business on SlotSwap.</small>
            </span>
          </Link>
          <div className="profile-session">
            <SignOut />
          </div>
        </section>
      </div>
    </section>
  );
}

export function CustomerAccount({
  section,
  user,
  inboxPage,
}: {
  section: CustomerSection;
  user: { id: string; email: string; name: string };
  inboxPage: number;
}) {
  switch (section) {
    case "saved":
      return <SavedBusinesses userId={user.id} />;
    case "waitlists":
      return <Waitlists userId={user.id} />;
    case "notifications":
      return <Notifications userId={user.id} inboxPage={inboxPage} />;
    case "partner":
      return (
        <Card className="customer-panel">
          <Register expanded />
        </Card>
      );
    case "profile":
      return <Profile user={user} />;
  }
}
