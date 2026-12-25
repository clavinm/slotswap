import { headers } from "next/headers";
import { redirect } from "next/navigation";
import Link from "next/link";
import { viewer } from "@/server/auth";
import { festivalSchedule } from "@/server/festival-schedule";
import { indiaDate } from "@/features/festivals/calendar";
import { FestivalEditor } from "./editor";
import "./festivals.css";

export const metadata = { title: "Festival banners" };
export default async function Page() {
  const actor = await viewer(await headers());
  if (!actor) redirect("/sign-in");
  if (actor.role !== "ADMIN") redirect("/workspace");
  return (
    <main id="main" className="wrap workspace festival-desk">
      <Link href="/workspace/admin">Platform overview</Link>
      <h1>Festival banners</h1>
      <FestivalEditor initial={await festivalSchedule()} today={indiaDate()} />
    </main>
  );
}
