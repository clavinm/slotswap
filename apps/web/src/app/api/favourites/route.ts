import { z } from "zod";
import {
  mutation,
  requireMatch,
  ManagementError,
} from "@/server/management/http";
const schema = z.strictObject({ businessId: z.uuid(), saved: z.boolean() });
export function POST(req: Request) {
  return mutation(
    req,
    "customer.favourite",
    schema,
    (actor) => {
      if (actor.role === "ADMIN")
        throw new ManagementError(403, "Use your customer account.");
    },
    async (tx, actor, { businessId, saved }) => {
      const where = { userId: actor.id, businessId };
      if (saved) {
        requireMatch(
          await tx.business.findFirst({
            where: { id: businessId, status: "APPROVED", archivedAt: null },
            select: { id: true },
          }),
        );
        await tx.favourite.createMany({ data: [where], skipDuplicates: true });
      } else await tx.favourite.deleteMany({ where });
      return {
        message: saved
          ? "Business saved."
          : "Business removed from saved businesses.",
      };
    },
  );
}
