import { z } from "zod";
import { channels, personal } from "@/server/alerts";
import { mutation, requireMatch } from "@/server/management/http";
const schema = z.discriminatedUnion("action", [
  z.strictObject({ action: z.literal("preferences"), channels }),
  z.strictObject({ action: z.literal("read"), id: z.uuid() }),
]);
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
      const where = { userId: actor.id, id: input.id, inApp: true };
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
      return { message: "Marked as read." };
    },
  );
}
