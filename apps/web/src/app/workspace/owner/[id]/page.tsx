import { Statement } from "@/features/reports/statement";
import { headers } from "next/headers";
import { notFound, redirect } from "next/navigation";
import { viewer } from "@/server/auth";
import { dashboard } from "@/server/management/dashboard";
import { BusinessDesk } from "@/features/business/desk";
export default async function Page({
  params,
  searchParams,
}: {
  params: Promise<{ id: string }>;
  searchParams: Promise<{
    branch?: string;
    day?: string;
    view?: string;
    resource?: string;
    state?: string;
    from?: string;
    to?: string;
  }>;
}) {
  const user = await viewer(await headers());
  if (!user) redirect("/sign-in");
  if (user.role !== "OWNER") redirect("/workspace");
  const { id } = await params;
  const { branch, day, view, resource, state, from, to } = await searchParams;
  const data = await dashboard(user.id, id, branch, day, view, resource, state);
  if (!data) notFound();
  return (
    <BusinessDesk
      data={data}
      report={
        <Statement
          actor={user}
          businessId={id}
          from={from}
          to={to}
          keep={{ branch, day, view, resource, state }}
        />
      }
    />
  );
}
