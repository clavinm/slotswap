import Link from "next/link";
import { database } from "@slotswap/database";
import { Card } from "@/components/ui/card";
import { AccountName, SaveBusiness } from "./actions";
export async function CustomerAccount({
  user,
}: {
  user: { id: string; name: string; email: string };
}) {
  const db = database();
  const [saved, waitlists, notifications] = await Promise.all([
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
        category: { select: { name: true } },
      },
    }),
    db.notification.findMany({
      where: { userId: user.id },
      orderBy: { createdAt: "desc" },
      take: 10,
      select: { id: true, message: true },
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
                <Link className="underline" href={"/marketplace/" + b.id}>
                  {b.name}
                </Link>
                <SaveBusiness id={b.id} saved />
              </li>
            ))}
          </ul>
        ) : (
          <p>
            No saved businesses yet.{" "}
            <Link className="underline" href="/marketplace">
              Explore appointments
            </Link>
          </p>
        )}
      </Card>
      <Card className="my-5 gap-3 p-6">
        <h2>Waitlists</h2>
        {waitlists.length ? (
          <ul>
            {waitlists.map((w) => (
              <li key={w.id}>
                {w.category.name} · {w.locality} ·{" "}
                {w.startsAt.toLocaleDateString("en-IN", {
                  timeZone: "Asia/Kolkata",
                })}
              </li>
            ))}
          </ul>
        ) : (
          <p>No active waitlists.</p>
        )}
        <h2>Notifications</h2>
        {notifications.length ? (
          <ul>
            {notifications.map((n) => (
              <li key={n.id}>{n.message}</li>
            ))}
          </ul>
        ) : (
          <p>No notifications yet.</p>
        )}
      </Card>
      <details className="desk-details">
        <summary>Account settings</summary>
        <p>{user.email}</p>
        <AccountName name={user.name} />
      </details>
    </>
  );
}
