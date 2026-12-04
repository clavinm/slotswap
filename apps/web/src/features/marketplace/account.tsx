import Link from "next/link";
import { database } from "@slotswap/database";
import { Card } from "@/components/ui/card";
import { SignOut } from "@/components/sign-out";
import { Register } from "@/features/business/forms";
import { customerHref, type CustomerSection } from "@/lib/customer-sections";
import { JoinWaitlist, LeaveWaitlist, MarkRead, Preferences } from "./alerts";
import { AccountName, SaveBusiness } from "./actions";

function timestamp(d: Date) {
  return (
    d.toLocaleString("en-IN", {
      timeZone: "Asia/Kolkata",
      dateStyle: "medium",
      timeStyle: "short",
    }) + " IST"
  );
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
    <Card id="waitlists" className="customer-panel">
      <JoinWaitlist
        categories={categories}
        businesses={businesses}
        resources={resources.map((r) => ({
          id: r.id,
          name: [r.branch.business.name, r.branch.name, r.name].join(" · "),
          businessId: r.branch.businessId,
        }))}
      />
      {waitlists.length ? (
        <ul>
          {waitlists.map((w) => (
            <li key={w.id}>
              {w.category.name} · {w.locality} · {timestamp(w.startsAt)} –{" "}
              {timestamp(w.endsAt)} · up to ₹{w.maxPricePaise / 100}
              {w.business && " · " + w.business.name}
              {w.resource && " · " + w.resource.name}
              <LeaveWaitlist id={w.id} />
            </li>
          ))}
        </ul>
      ) : (
        <p>No active waitlists.</p>
      )}
    </Card>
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
  return (
    <Card id="notifications" className="customer-panel">
      <p>{unread} unread</p>
      {notifications.length ? (
        <ul>
          {notifications.slice(0, 10).map((n) => (
            <li className="desk-row" key={n.id}>
              <div>
                {n.href ? (
                  <Link className="action-link" href={n.href}>
                    {n.message}
                  </Link>
                ) : (
                  n.message
                )}
                <p>
                  <time dateTime={n.createdAt.toISOString()}>
                    {timestamp(n.createdAt)}
                  </time>{" "}
                  · {n.readAt ? "Read" : "Unread"}
                </p>
              </div>
              {!n.readAt && <MarkRead id={n.id} />}
            </li>
          ))}
        </ul>
      ) : (
        <p>No notifications yet.</p>
      )}
      <nav className="market-pager" aria-label="Notification pages">
        {inboxPage > 1 && (
          <Link
            href={customerHref("notifications") + "&inbox=" + (inboxPage - 1)}
          >
            Newer alerts
          </Link>
        )}
        {notifications.length > 10 && (
          <Link
            href={customerHref("notifications") + "&inbox=" + (inboxPage + 1)}
          >
            Older alerts
          </Link>
        )}
      </nav>
      <details className="desk-details">
        <summary>Notification preferences</summary>
        <Preferences enabled={account.alertChannels} />
      </details>
    </Card>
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
      return (
        <Card id="profile" className="customer-panel">
          <p>{user.email}</p>
          <AccountName name={user.name} />
          <div className="profile-actions">
            <Link href={customerHref("partner")} className="action-link">
              Become a partner
            </Link>
            <SignOut />
          </div>
        </Card>
      );
  }
}
