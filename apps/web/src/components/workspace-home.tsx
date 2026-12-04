import { Photo } from "@/features/marketplace/photos";
import { LiveUpdates } from "@/components/live-updates";
import { CustomerAccount } from "@/features/marketplace/account";
import { OpenSlots } from "@/features/booking/open-slots";
import { BookingAction } from "@/features/booking/action";
import Link from "next/link";
import { headers } from "next/headers";
import { redirect } from "next/navigation";
import { Card } from "@/components/ui/card";
import { workspaces, type Workspace } from "@/lib/workspaces";
import { Register } from "@/features/business/forms";
import { SignOut } from "@/components/sign-out";
import { viewer } from "@/server/auth";
import { workspaceRows } from "@/server/workspace-rows";

export async function WorkspaceHome({
  role,
  history = "recent",
  page = 1,
  inboxPage = 1,
  section,
}: {
  role: Exclude<Workspace, "admin">;
  history?: "recent" | "upcoming" | "completed" | "past" | "cancelled";
  page?: number;
  inboxPage?: number;
  section?: "saved" | "partner" | "profile" | "notifications";
}) {
  const user = await viewer(await headers());
  if (!user) {
    const target = section ? "/workspace/customer#" + section : undefined;
    redirect(
      target ? "/sign-in?returnTo=" + encodeURIComponent(target) : "/sign-in",
    );
  }
  const personal = role === "customer" && user.role === "OWNER";
  if (!personal && user.role.toLowerCase() !== role) redirect("/workspace");
  const current = workspaces[role];
  const rows = await workspaceRows(user, personal, history, page);
  return (
    <main
      id="main"
      tabIndex={-1}
      className={
        "wrap workspace account-home " +
        (role === "owner" ? "directory-page" : "customer-page")
      }
    >
      <LiveUpdates scope={role === "customer" ? "feed" : "personal"} />
      <Link href="/marketplace" className="back-to-market">
        Explore appointments
      </Link>
      <p className="context">
        {current.label} · {user.name}
      </p>
      <h1>{current.title}</h1>
      {user.role === "OWNER" && (
        <Link
          className="action-link"
          href={personal ? "/workspace/owner" : "/workspace/customer"}
        >
          {personal ? "Your businesses" : "My personal bookings"}
        </Link>
      )}
      {role === "customer" && (
        <nav aria-label="Account sections" className="account-sections">
          {[
            ["Bookings", "#bookings"],
            ["Saved", "#saved"],
            ["Waitlists", "#waitlists"],
            ["Notifications", "#notifications"],
            ["Profile", "#profile"],
          ].map(([l, h]) => (
            <a key={h} href={h}>
              {l}
            </a>
          ))}
        </nav>
      )}
      <Card id="bookings" className="my-5 gap-3 p-6">
        <h2>
          {role === "owner"
            ? "Your businesses"
            : {
                recent: "Recent bookings",
                completed: "Completed bookings",
                upcoming: "Upcoming appointments",
                past: "Past appointments",
                cancelled: "Cancelled bookings",
              }[history]}
        </h2>
        {role === "customer" && (
          <nav className="branch-tabs" aria-label="Booking history filters">
            {(
              ["recent", "upcoming", "completed", "past", "cancelled"] as const
            ).map((h) => (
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
              <li key={row.id} className="desk-row account-row">
                {role === "owner" ? (
                  <Link
                    className="action-link"
                    href={"/workspace/owner/" + row.id}
                  >
                    {row.text}
                  </Link>
                ) : (
                  <>
                    <div className="booking-thumb">
                      {row.card && (
                        <Photo
                          category={row.card.category}
                          identity={row.card.name}
                          src={row.card.photo}
                          sizes="80px"
                        />
                      )}
                    </div>
                    <div className="booking-record">
                      <strong>{row.card?.name}</strong>
                      <p>{row.text}</p>
                      <small>Reference {row.id.slice(0, 8)}</small>
                    </div>
                  </>
                )}
                {role === "customer" && (
                  <Link className="action-link" href={"/checkout/" + row.id}>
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
              </li>
            ))}
          </ul>
        ) : (
          <p>
            {role === "owner" ? "No businesses assigned." : current.empty}
            {role === "customer" && (
              <>
                {" "}
                <Link href="/marketplace" className="back-to-market">
                  Explore appointments
                </Link>
              </>
            )}
          </p>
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
      <Register />
      <SignOut />
    </main>
  );
}
