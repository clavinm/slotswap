import type { BookingStatus } from "@prisma/client";
import { z } from "zod";
import { ManagementError, mutation } from "@/server/management/http";

const stars = z.int().min(1).max(5);
const review = z.strictObject({
  rating: stars,
  body: z.string().trim().max(1200),
  aspects: z
    .strictObject({
      service: stars.optional(),
      facilities: stars.optional(),
      value: stars.optional(),
    })
    .default({}),
});

export async function POST(
  req: Request,
  ctx: RouteContext<"/api/bookings/[id]/review">,
) {
  const { id } = await ctx.params;
  return mutation(
    req,
    "booking.review/" + id,
    review,
    (actor) => {
      if (actor.role === "ADMIN")
        throw new ManagementError(403, "Use your customer account.");
    },
    async (tx, actor, data) => {
      if (!z.uuid().safeParse(id).success)
        throw new ManagementError(404, "Booking not found.");
      const [booking] = await tx.$queryRaw<{ status: BookingStatus }[]>`
        SELECT status FROM "Booking" WHERE id = ${id}::uuid AND "customerId" = ${actor.id}::uuid FOR UPDATE`;
      if (!booking) throw new ManagementError(404, "Booking not found.");
      if (booking.status !== "CONFIRMED" && booking.status !== "COMPLETED")
        throw new ManagementError(
          409,
          "Only confirmed or completed bookings can be reviewed.",
        );
      await tx.review.upsert({
        where: { bookingId: id },
        create: { bookingId: id, ...data },
        update: data,
      });
      return { message: "Review saved." };
    },
  );
}
