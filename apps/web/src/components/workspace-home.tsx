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

export async function WorkspaceHome({ role }: { role: Workspace }) {
  const user = await viewer(await headers());
  if (!user) redirect("/sign-in");
  const personal = role === "customer" && user.role === "OWNER";
  if (!personal && user.role.toLowerCase() !== role) redirect("/workspace");
  const current = workspaces[role];
  const rows = await workspaceRows(user, personal);
  return (
    <main id="main" className="wrap workspace">
      <Link href="/">Explore</Link>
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
              : "Recent bookings"}
        </h2>
        {rows.length ? (
          <ul>
            {rows.map((row) => (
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
      </Card>
      {role === "customer" && <OpenSlots />}
      {role !== "admin" && <Register />}
      <SignOut />
    </main>
  );
}
