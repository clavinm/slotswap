import Link from "next/link";
import { Store } from "lucide-react";
import { StatusBadge } from "./ui/status-badge";
import { headers } from "next/headers";
import { redirect } from "next/navigation";
import { Card } from "@/components/ui/card";
import { PortalNav } from "./portal-nav";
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
      <div className="workspace-heading">
        <div>
          <p className="context">
            {workspaces.owner.label} · {user.name}
          </p>
          <h1>{workspaces.owner.title}</h1>
        </div>
      </div>
      <div className="portal-shell">
        <PortalNav
          workspace="Business workspace"
          label="Owner navigation"
          links={[
            { text: "Your businesses", href: "#bookings" },
            { text: "Promotions and coupons", href: "/workspace/promotions" },
            { text: "My personal bookings", href: "/workspace/customer" },
          ]}
        />
        <div className="portal-body">
          <Card id="bookings" className="my-5 gap-3 p-6">
            <h2>Your businesses</h2>
            {businesses.length ? (
              <ul className="owner-venues">
                {businesses.map(({ id, name, status, _count }) => (
                  <li key={id}>
                    <Link
                      className="owner-venue"
                      href={"/workspace/owner/" + id}
                    >
                      <span className="business-icon">
                        <Store size={19} aria-hidden />
                      </span>
                      <span>
                        <strong>{name}</strong>
                        <small>
                          {_count.branches}{" "}
                          {_count.branches === 1 ? "branch" : "branches"}
                        </small>
                      </span>
                      <StatusBadge status={status} />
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
        </div>
      </div>
    </main>
  );
}
