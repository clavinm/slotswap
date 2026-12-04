import { LiveUpdates } from "@/components/live-updates";
import { WorkerMonitor } from "@/features/business/worker-monitor";
import { CustomerAccount } from "@/features/marketplace/account";
import { OpenSlots } from "@/features/booking/open-slots";
import { BookingAction } from "@/features/booking/action";
import Link from "next/link";
import { headers } from "next/headers";
import { redirect } from "next/navigation";
import { Card } from "@/components/ui/card";
import { workspaces, type Workspace } from "@/lib/workspaces";
import { Register, Review } from "@/features/business/forms";
import { SignOut } from "@/components/sign-out";
import { viewer } from "@/server/auth";
import { workspaceRows } from "@/server/workspace-rows";

export async function WorkspaceHome({
  role,
  history = "recent",
  page = 1,
  inboxPage = 1,
}: {
  role: Workspace;
  history?: "recent" | "upcoming" | "past" | "cancelled";
  page?: number;
  inboxPage?: number;
}) {
  const user = await viewer(await headers());
  if (!user) redirect("/sign-in");
  const personal = role === "customer" && user.role === "OWNER";
  if (!personal && user.role.toLowerCase() !== role) redirect("/workspace");
  const current = workspaces[role];
  const rows = await workspaceRows(user, personal, history, page);
  return (
    <main id="main" className="wrap workspace">
      {role !== "admin" && (
        <LiveUpdates scope={role === "customer" ? "feed" : "personal"} />
      )}
      <Link href="/marketplace">Explore appointments</Link>
      <p className="context">
        {current.label} · {user.name}
      </p>
      <h1>{current.title}</h1>
      {user.role === "OWNER" && (
        <Link
          className="underline"
          href={personal ? "/workspace/owner" : "/workspace/customer"}
        >
          {personal ? "Your businesses" : "My personal bookings"}
        </Link>
      )}
      <Card className="my-5 gap-3 p-6">
        <h2>
          {role === "owner"
            ? "Your businesses"
            : role === "admin"
              ? "Pending registrations"
              : {
                  recent: "Recent bookings",
                  upcoming: "Upcoming appointments",
                  past: "Past appointments",
                  cancelled: "Cancelled bookings",
                }[history]}
        </h2>
        {role === "customer" && (
          <nav className="branch-tabs" aria-label="Booking history filters">
            {(["recent", "upcoming", "past", "cancelled"] as const).map((h) => (
              <Link
                key={h}
                aria-current={history === h ? "page" : undefined}
                href={"/workspace/customer?history=" + h}
              >
                {h[0].toUpperCase() + h.slice(1)}
              </Link>
            ))}
          </nav>
        )}
        {rows.length ? (
          <ul>
            {(role === "customer" ? rows.slice(0, 20) : rows).map((row) => (
              <li key={row.id} className="desk-row">
                {role === "owner" ? (
                  <Link
                    className="underline"
                    href={"/workspace/owner/" + row.id}
                  >
                    {row.text}
                  </Link>
                ) : (
                  row.text
                )}
                {role === "customer" && (
                  <Link className="underline" href={"/checkout/" + row.id}>
                    Checkout and ticket
                  </Link>
                )}
                {role === "customer" && row.canCancel && (
                  <BookingAction
                    endpoint={"/api/bookings/" + row.id + "/cancel"}
                    body={{}}
                    label="Cancel reservation"
                  />
                )}
                {role === "admin" && <Review id={row.id} />}
              </li>
            ))}
          </ul>
        ) : (
          <p>{role === "owner" ? "No businesses assigned." : current.empty}</p>
        )}
        {role === "customer" && (page > 1 || rows.length > 20) && (
          <nav className="market-pager" aria-label="Booking history pages">
            {page > 1 && (
              <Link
                href={
                  "/workspace/customer?history=" +
                  history +
                  "&page=" +
                  (page - 1)
                }
              >
                Previous
              </Link>
            )}
            {rows.length > 20 && (
              <Link
                href={
                  "/workspace/customer?history=" +
                  history +
                  "&page=" +
                  (page + 1)
                }
              >
                Next
              </Link>
            )}
          </nav>
        )}
      </Card>
      {role === "customer" && (
        <>
          <OpenSlots />
          <CustomerAccount inboxPage={inboxPage} user={user} />
        </>
      )}
      {role === "admin" && <WorkerMonitor />}
      {role !== "admin" && <Register />}
      <SignOut />
    </main>
  );
}
