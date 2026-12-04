import { z } from "zod";
import { channels, personal } from "@/server/alerts";
import {
  ManagementError,
  mutation,
  requireMatch,
} from "@/server/management/http";
const schema = z.discriminatedUnion("action", [
  z.strictObject({
    action: z.literal("join"),
    categoryId: z.uuid(),
    businessId: z.uuid().optional(),
    resourceId: z.uuid().optional(),
    locality: z.string().trim().min(1).max(120),
    startsAt: z.iso.datetime(),
    endsAt: z.iso.datetime(),
    maxPricePaise: z.int().nonnegative().max(2147483647),
    channels: channels.refine((v) => v.length > 0),
  }),
  z.strictObject({ action: z.literal("leave"), id: z.uuid() }),
]);
export function POST(req: Request) {
  return mutation(
    req,
    "waitlist.change",
    schema,
    personal,
    async (tx, actor, input) => {
      if (input.action === "leave") {
        requireMatch(
          (
            await tx.waitlist.deleteMany({
              where: { id: input.id, userId: actor.id },
            })
          ).count,
        );
        return { message: "Waitlist removed." };
      }
      const fields = input;
      const startsAt = new Date(fields.startsAt),
        endsAt = new Date(fields.endsAt);
      if (endsAt <= startsAt || endsAt <= new Date())
        throw new ManagementError(
          400,
          "Choose an end time after the start and in the future.",
        );
      requireMatch(
        await tx.category.findUnique({
          where: { id: fields.categoryId },
          select: { id: true },
        }),
      );
      const business = {
        id: fields.businessId,
        status: "APPROVED" as const,
        archivedAt: null,
      };
      if (fields.businessId)
        requireMatch(
          await tx.business.findFirst({
            where: business,
            select: { id: true },
          }),
        );
      if (fields.resourceId)
        requireMatch(
          await tx.resource.findFirst({
            where: {
              id: fields.resourceId,
              archivedAt: null,
              branch: { business },
            },
            select: { id: true },
          }),
        );
      const waitlist = await tx.waitlist.create({
        data: {
          categoryId: fields.categoryId,
          businessId: fields.businessId,
          resourceId: fields.resourceId,
          locality: fields.locality,
          maxPricePaise: fields.maxPricePaise,
          channels: fields.channels,
          userId: actor.id,
          startsAt,
          endsAt,
        },
        select: { id: true },
      });
      await tx.outboxEvent.create({
        data: { kind: "waitlist.joined", payload: { waitlistId: waitlist.id } },
      });
      return { id: waitlist.id, message: "Waitlist created." };
    },
  );
}
