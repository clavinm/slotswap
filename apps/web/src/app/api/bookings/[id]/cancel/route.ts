import { bookingRequest } from "@/server/booking/http";
export async function POST(
  req: Request,
  ctx: RouteContext<"/api/bookings/[id]/cancel">,
) {
  return bookingRequest(req, "cancel", (await ctx.params).id);
}
