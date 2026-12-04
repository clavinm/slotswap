import { headers } from "next/headers";
import { redirect } from "next/navigation";
import Link from "next/link";
import { viewer } from "@/server/auth";
import { Administration, type AdminFilters } from "@/features/reports/admin";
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
      <p className="context">Platform admin · {actor.name}</p>
      <h1>Platform overview</h1>
      <Administration actor={actor} filters={filters} />
      <SignOut />
    </main>
  );
}
