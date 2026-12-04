import { database } from "@slotswap/database";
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
  return customerRead(req, query, async (actor, { history, page }) => {
    const result = paged(
      await customerBookings(actor.id, history, page, customerPageSize),
      page,
    );
    if (!result.items.length) return result;
    const events = await database().bookingStatusHistory.findMany({
      where: {
        bookingId: { in: result.items.map((item) => item.id) },
        booking: { customerId: actor.id },
      },
      orderBy: [{ at: "asc" }, { id: "asc" }],
      select: { bookingId: true, status: true, at: true },
    });
    return {
      ...result,
      items: result.items.map((item) => ({
        ...item,
        timeline: events
          .filter((event) => event.bookingId === item.id)
          .map(({ status, at }) => ({ status, at })),
      })),
    };
  });
}
