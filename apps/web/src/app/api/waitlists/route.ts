import { z } from "zod";
import { database } from "@slotswap/database";
import { channels, personal } from "@/server/alerts";
import {
  customerPage,
  customerPageSize,
  customerRead,
  offset,
  paged,
  published,
  slotAlertMatches,
} from "@/server/customer-reads";
import {
  ManagementError,
  mutation,
  requireMatch,
} from "@/server/management/http";

const criteria = {
  categoryId: z.uuid(),
  businessId: z.uuid().optional(),
  resourceId: z.uuid().optional(),
  locality: z.string().trim().min(1).max(120),
  startsAt: z.iso.datetime(),
  endsAt: z.iso.datetime(),
  maxPricePaise: z.int().nonnegative().max(2147483647),
  channels: channels.refine((v) => v.length > 0),
};
const schema = z.discriminatedUnion("action", [
  z.strictObject({ action: z.literal("join"), ...criteria }),
  z.strictObject({ action: z.literal("edit"), id: z.uuid(), ...criteria }),
  z.strictObject({ action: z.literal("leave"), id: z.uuid() }),
]);
const readQuery = z.strictObject({
  view: z.enum(["alerts", "matches", "venues"]).default("alerts"),
  page: customerPage,
  categoryId: z.uuid().optional(),
  locality: criteria.locality.optional(),
  q: z.string().trim().max(100).optional(),
});

export function GET(req: Request) {
  return customerRead(req, readQuery, async (actor, query) => {
    const { view, page, categoryId, locality, q } = query;
    if (view === "matches") return slotAlertMatches(actor.id, page);
    const db = database();
    if (view === "venues") {
      if (!categoryId || !locality)
        throw new ManagementError(400, "Choose a category and locality first.");
      const venues = await db.business.findMany({
        where: {
          ...published,
          ...(q ? { name: { contains: q, mode: "insensitive" } } : {}),
          branches: {
            some: {
              locality: { equals: locality, mode: "insensitive" },
              services: { some: { categoryId, archivedAt: null } },
            },
          },
        },
        orderBy: [{ name: "asc" }, { id: "asc" }],
        skip: offset(page),
        take: customerPageSize + 1,
        select: { id: true, name: true },
      });
      return paged(venues, page);
    }
    const rows = await db.waitlist.findMany({
      where: { userId: actor.id, endsAt: { gt: new Date() } },
      orderBy: [{ startsAt: "asc" }, { id: "asc" }],
      skip: offset(page),
      take: customerPageSize + 1,
      select: {
        id: true,
        categoryId: true,
        category: { select: { name: true } },
        businessId: true,
        business: { select: { name: true } },
        resourceId: true,
        resource: { select: { name: true } },
        locality: true,
        startsAt: true,
        endsAt: true,
        maxPricePaise: true,
        channels: true,
      },
    });
    return paged(rows, page);
  });
}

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
      const startsAt = new Date(input.startsAt),
        endsAt = new Date(input.endsAt);
      if (endsAt <= startsAt || endsAt <= new Date())
        throw new ManagementError(
          400,
          "Choose an end time after the start and in the future.",
        );
      requireMatch(
        await tx.category.findUnique({
          where: { id: input.categoryId },
          select: { id: true },
        }),
      );
      const business = { id: input.businessId, ...published };
      if (input.businessId)
        requireMatch(
          await tx.business.findFirst({
            where: business,
            select: { id: true },
          }),
        );
      if (input.resourceId)
        requireMatch(
          await tx.resource.findFirst({
            where: {
              id: input.resourceId,
              archivedAt: null,
              branch: { business },
            },
            select: { id: true },
          }),
        );
      const data = {
        categoryId: input.categoryId,
        businessId: input.businessId ?? null,
        resourceId: input.resourceId ?? null,
        locality: input.locality,
        maxPricePaise: input.maxPricePaise,
        channels: input.channels,
        userId: actor.id,
        startsAt,
        endsAt,
      };
      const editing = input.action === "edit";
      let id: string;
      if (editing) {
        id = input.id;
        requireMatch(
          (
            await tx.waitlist.updateMany({
              where: { id, userId: actor.id },
              data,
            })
          ).count,
        );
      } else {
        id = (await tx.waitlist.create({ data, select: { id: true } })).id;
      }
      await tx.outboxEvent.create({
        data: { kind: "waitlist.joined", payload: { waitlistId: id } },
      });
      return {
        id,
        message: editing ? "Waitlist updated." : "Waitlist created.",
      };
    },
  );
}
