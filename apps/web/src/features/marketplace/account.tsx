import { JoinWaitlist, LeaveWaitlist, MarkRead, Preferences } from "./alerts";
import Link from "next/link";
import { database } from "@slotswap/database";
import { Card } from "@/components/ui/card";
import { AccountName, SaveBusiness } from "./actions";
export async function CustomerAccount({
  user,
  inboxPage,
}: {
  inboxPage: number;
  user: { id: string; name: string; email: string };
}) {
  const db = database();
  const visible = { userId: user.id, inApp: true };
  const approved = { status: "APPROVED" as const, archivedAt: null };
  const timestamp = (d: Date) =>
    d.toLocaleString("en-IN", {
      timeZone: "Asia/Kolkata",
      dateStyle: "medium",
      timeStyle: "short",
    }) + " IST";
  const [
    saved,
    waitlists,
    notifications,
    unread,
    account,
    categories,
    businesses,
    resources,
  ] = await Promise.all([
    db.favourite.findMany({
      where: {
        userId: user.id,
        business: { status: "APPROVED", archivedAt: null },
      },
      select: { business: { select: { id: true, name: true } } },
      orderBy: { business: { name: "asc" } },
    }),
    db.waitlist.findMany({
      where: { userId: user.id, endsAt: { gt: new Date() } },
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
      where: { id: user.id },
      select: { alertChannels: true },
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
    <>
      <Card id="saved" className="my-5 gap-3 p-6">
        <h2>Saved businesses</h2>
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
      <Card className="my-5 gap-3 p-6">
        <h2 id="waitlists">Waitlists</h2>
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
      <Card id="notifications" className="my-5 gap-3 p-6">
        <h2>Notifications</h2>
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
            <Link href={"?inbox=" + (inboxPage - 1) + "#notifications"}>
              Newer alerts
            </Link>
          )}
          {notifications.length > 10 && (
            <Link href={"?inbox=" + (inboxPage + 1) + "#notifications"}>
              Older alerts
            </Link>
          )}
        </nav>
        <details className="desk-details">
          <summary>Notification preferences</summary>
          <Preferences enabled={account.alertChannels} />
        </details>
      </Card>
      <details id="profile" className="desk-details" open>
        <summary>Account settings</summary>
        <p>{user.email}</p>
        <AccountName name={user.name} />
      </details>
    </>
  );
}
