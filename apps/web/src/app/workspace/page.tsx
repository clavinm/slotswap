import { headers } from "next/headers";
import { redirect } from "next/navigation";
import { viewer } from "@/server/auth";
export default async function Workspace() {
  const user = await viewer(await headers());
  redirect(user ? "/workspace/" + user.role.toLowerCase() : "/sign-in");
}
