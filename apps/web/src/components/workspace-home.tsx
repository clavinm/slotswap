import Link from "next/link";
import { headers } from "next/headers";
import { redirect } from "next/navigation";
import { Card } from "@/components/ui/card";
import { workspaces, type Workspace } from "@/lib/workspaces";
import { SignOut } from "@/components/sign-out";
import { viewer } from "@/server/auth";
import { workspaceRows } from "@/server/workspace-rows";

export async function WorkspaceHome({ role }: { role: Workspace }) {
  const user = await viewer(await headers());
  if (!user) redirect("/sign-in");
  if (user.role.toLowerCase() !== role) redirect("/workspace");
  const current = workspaces[role];
  const rows = await workspaceRows(user);
  return (
    <main id="main" className="wrap workspace">
      <Link href="/">Explore</Link>
      <p className="context">
        {current.label} · {user.name}
      </p>
      <h1>{current.title}</h1>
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
              <li key={row.id}>{row.text}</li>
            ))}
          </ul>
        ) : (
          <p>{role === "owner" ? "No businesses assigned." : current.empty}</p>
        )}
      </Card>
      <SignOut />
    </main>
  );
}
