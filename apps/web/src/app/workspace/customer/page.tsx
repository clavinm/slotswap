import { WorkspaceHome } from "@/components/workspace-home";
import { z } from "zod";
export const metadata = { title: "My bookings" };
export default async function Page({
  searchParams,
}: PageProps<"/workspace/customer">) {
  const q = await searchParams;
  const history = z
    .enum(["recent", "upcoming", "completed", "past", "cancelled"])
    .catch("recent")
    .parse(q.history);
  const page = z.coerce
    .number()
    .int()
    .min(1)
    .max(1000000)
    .catch(1)
    .parse(q.page);
  return (
    <WorkspaceHome
      role="customer"
      section={z
        .enum(["saved", "partner", "profile", "notifications"])
        .optional()
        .catch(undefined)
        .parse(q.section)}
      history={history}
      page={page}
      inboxPage={z.coerce
        .number()
        .int()
        .min(1)
        .max(1000000)
        .catch(1)
        .parse(q.inbox)}
    />
  );
}
