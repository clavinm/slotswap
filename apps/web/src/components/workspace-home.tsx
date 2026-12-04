import Link from "next/link";
import { headers } from "next/headers";
import { redirect } from "next/navigation";
import { Card } from "@/components/ui/card";
import { LiveUpdates } from "@/components/live-updates";
import { Register } from "@/features/business/forms";
import { SignOut } from "@/components/sign-out";
import { viewer } from "@/server/auth";
import { ownerBusinesses } from "@/server/workspace-rows";
import { workspaces } from "@/lib/workspaces";

export async function WorkspaceHome() {
  const user = await viewer(await headers());
  if (!user) redirect("/sign-in");
  if (user.role !== "OWNER") redirect("/workspace");

  const businesses = await ownerBusinesses(user.id);
  return (
    <main
      id="main"
      tabIndex={-1}
      className="wrap workspace account-home directory-page"
    >
      <LiveUpdates scope="personal" />
      <Link href="/marketplace" className="back-to-market">
        Explore appointments
      </Link>
      <p className="context">
        {workspaces.owner.label} · {user.name}
      </p>
      <h1>{workspaces.owner.title}</h1>
      <Link className="action-link" href="/workspace/customer">
        My personal bookings
      </Link>
      <Card id="bookings" className="my-5 gap-3 p-6">
        <h2>Your businesses</h2>
        {businesses.length ? (
          <ul>
            {businesses.map(({ id, name }) => (
              <li key={id} className="desk-row">
                <Link className="action-link" href={"/workspace/owner/" + id}>
                  {name}
                </Link>
              </li>
            ))}
          </ul>
        ) : (
          <p>No businesses assigned.</p>
        )}
      </Card>
      <Register />
      <SignOut />
    </main>
  );
}
