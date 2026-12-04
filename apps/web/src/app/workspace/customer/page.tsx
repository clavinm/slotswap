import { z } from "zod";
import { CustomerWorkspace } from "@/components/customer-workspace";
import { customerSections } from "@/lib/customer-sections";

export const metadata = { title: "My bookings" };

export default async function Page({
  searchParams,
}: PageProps<"/workspace/customer">) {
  const q = await searchParams;
  const selection = z
    .enum(["upcoming", "recent", "completed", "past", "cancelled"])
    .catch("upcoming")
    .parse(q.history);
  const positivePage = z.coerce.number().int().min(1).max(1000000).catch(1);

  return (
    <CustomerWorkspace
      section={z
        .enum(customerSections)
        .optional()
        .catch(undefined)
        .parse(q.section)}
      history={selection}
      page={positivePage.parse(q.page)}
      inboxPage={positivePage.parse(q.inbox)}
    />
  );
}
