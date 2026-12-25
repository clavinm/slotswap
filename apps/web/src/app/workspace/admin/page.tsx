import { headers } from "next/headers";
import { redirect } from "next/navigation";
import Link from "next/link";
import { viewer } from "@/server/auth";
import {
  Administration,
  adminTitle,
  type AdminFilters,
} from "@/features/reports/admin";
import { SignOut } from "@/components/sign-out";
export const metadata = { title: "Platform overview" };
export default async function Page({
  searchParams,
}: {
  searchParams: Promise<AdminFilters>;
}) {
  const actor = await viewer(await headers());
  if (!actor) redirect("/sign-in");
  if (actor.role !== "ADMIN") redirect("/workspace");
  const input = await searchParams;
  const filters = Object.fromEntries(
    Object.entries(input).filter(([, v]) => typeof v === "string"),
  );
  return (
    <main id="main" tabIndex={-1} className="wrap workspace admin-desk">
      <Link href="/marketplace">Explore appointments</Link>
      <div className="workspace-heading">
        <div>
          <p className="context">Platform admin · {actor.name}</p>
          <h1>{adminTitle(filters.section)}</h1>
        </div>
        <Link className="action-link" href="/workspace/promotions">
          Promotions and coupons
        </Link>
      </div>
      <Link className="action-link" href="/workspace/admin/search">
        Search intelligence
      </Link>
      <Link className="action-link" href="/workspace/admin/festivals">
        Festival banners
      </Link>
      <Administration actor={actor} filters={filters} />
      <SignOut />
    </main>
  );
}
