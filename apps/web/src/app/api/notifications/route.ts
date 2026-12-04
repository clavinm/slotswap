import { z } from "zod";
import { database } from "@slotswap/database";
import { channels, personal } from "@/server/alerts";
import {
  customerPage,
  customerPageSize,
  customerRead,
  offset,
  paged,
} from "@/server/customer-reads";
import { mutation, requireMatch } from "@/server/management/http";
const schema = z.discriminatedUnion("action", [
  z.strictObject({ action: z.literal("preferences"), channels }),
  z.strictObject({ action: z.literal("read"), id: z.uuid() }),
  z.strictObject({ action: z.literal("readAll") }),
]);

export function GET(req: Request) {
  return customerRead(
    req,
    z.strictObject({ page: customerPage }),
    async (actor, { page }) => {
      const db = database();
      const where = { userId: actor.id, inApp: true };
      const [rows, unreadCount, user] = await db.$transaction(
        [
          db.notification.findMany({
            where,
            orderBy: [{ createdAt: "desc" }, { id: "desc" }],
            skip: offset(page),
            take: customerPageSize + 1,
            select: {
              id: true,
              kind: true,
              message: true,
              href: true,
              createdAt: true,
              readAt: true,
            },
          }),
          db.notification.count({ where: { ...where, readAt: null } }),
          db.user.findUniqueOrThrow({
            where: { id: actor.id },
            select: { alertChannels: true },
          }),
        ],
        { isolationLevel: "RepeatableRead" },
      );
      return {
        ...paged(rows, page),
        unreadCount,
        channels: user.alertChannels,
      };
    },
  );
}

export function POST(req: Request) {
  return mutation(
    req,
    "notification.change",
    schema,
    personal,
    async (tx, actor, input) => {
      if (input.action === "preferences") {
        await tx.user.update({
          where: { id: actor.id },
          data: { alertChannels: input.channels },
        });
        return { message: "Notification preferences saved." };
      }
      const where = {
        userId: actor.id,
        inApp: true,
        ...(input.action === "read" ? { id: input.id } : {}),
      };
      if (input.action === "read")
        requireMatch(
          await tx.notification.findFirst({ where, select: { id: true } }),
        );
      const changed = await tx.notification.updateMany({
        where: { ...where, readAt: null },
        data: { readAt: new Date() },
      });
      if (changed.count)
        await tx.outboxEvent.create({
          data: { kind: "notification.read", payload: { userId: actor.id } },
        });
      return { message: "Marked as read.", count: changed.count };
    },
  );
}
