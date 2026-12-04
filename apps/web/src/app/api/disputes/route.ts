import { z } from "zod";
import {
  mutation,
  ManagementError,
  requireMatch,
} from "@/server/management/http";
import { personal } from "@/server/alerts";
export function POST(req: Request) {
  return mutation(
    req,
    "dispute.open",
    z.strictObject({
      bookingId: z.uuid(),
      reason: z.string().trim().min(1).max(1000),
    }),
    personal,
    async (tx, actor, input) => {
      const b = await tx.booking.findFirst({
        where: { id: input.bookingId, customerId: actor.id },
        select: {
          slot: {
            select: {
              resource: {
                select: { branch: { select: { businessId: true } } },
              },
            },
          },
        },
      });
      requireMatch(b);
      const created = await tx.dispute.createManyAndReturn({
        data: [input],
        skipDuplicates: true,
        select: { id: true },
      });
      if (!created.length)
        throw new ManagementError(
          409,
          "A dispute already exists for this booking.",
        );
      await tx.auditLog.create({
        data: {
          actorId: actor.id,
          target: created[0].id,
          businessId: b.slot.resource.branch.businessId,
          action: "dispute.open",
        },
      });
      return { message: "Dispute submitted." };
    },
  );
}
