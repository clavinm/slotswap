import { z } from "zod";
import { database } from "@slotswap/database";
import {
  customerPage,
  customerRead,
  published,
  savedVenues,
} from "@/server/customer-reads";
import {
  mutation,
  requireMatch,
  ManagementError,
} from "@/server/management/http";
const schema = z.strictObject({ businessId: z.uuid(), saved: z.boolean() });

const readQuery = z.strictObject({
  page: customerPage,
  ids: z
    .string()
    .transform((value) => value.split(","))
    .pipe(z.array(z.uuid()).min(1).max(50))
    .optional(),
});

export function GET(req: Request) {
  return customerRead(req, readQuery, async (actor, { page, ids }) => {
    if (!ids) return savedVenues(actor.id, page);
    const rows = await database().favourite.findMany({
      where: { userId: actor.id, businessId: { in: ids }, business: published },
      select: { businessId: true },
    });
    return { ids: rows.map(({ businessId }) => businessId) };
  });
}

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
