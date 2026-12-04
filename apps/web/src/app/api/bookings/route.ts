import { z } from "zod";
import {
  customerPage,
  customerPageSize,
  customerRead,
  paged,
} from "@/server/customer-reads";
import { customerBookings } from "@/server/workspace-rows";

const query = z.strictObject({
  history: z.enum(["upcoming", "completed", "cancelled"]).default("upcoming"),
  page: customerPage,
});

export function GET(req: Request) {
  return customerRead(req, query, async (actor, { history, page }) =>
    paged(
      await customerBookings(actor.id, history, page, customerPageSize),
      page,
    ),
  );
}
