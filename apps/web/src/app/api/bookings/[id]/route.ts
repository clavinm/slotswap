import { bookingRequest } from "@/server/booking/http";
export async function GET(
  req: Request,
  ctx: RouteContext<"/api/bookings/[id]">,
) {
  return bookingRequest(req, "read", (await ctx.params).id);
}
