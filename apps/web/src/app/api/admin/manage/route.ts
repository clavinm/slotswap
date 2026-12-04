import { Prisma } from "@prisma/client";
import { z } from "zod";
import {
  mutation,
  requireMatch,
  ManagementError,
} from "@/server/management/http";
import { authorizeReviewer } from "@/server/management/onboarding";
const id = z.uuid(),
  name = z.string().trim().min(1).max(120);
const command = z.discriminatedUnion("action", [
  z.strictObject({
    action: z.literal("commission.set"),
    bps: z.int().min(0).max(10000),
  }),
  z.strictObject({
    action: z.literal("category.save"),
    id: id.optional(),
    name,
  }),
  z.strictObject({
    action: z.literal("business.status"),
    id,
    suspend: z.boolean(),
  }),
  z.strictObject({
    action: z.literal("user.status"),
    id,
    suspend: z.boolean(),
  }),
  z.strictObject({
    action: z.literal("dispute.resolve"),
    id,
    resolution: z.string().trim().min(1).max(1000),
  }),
]);
export function POST(req: Request) {
  return mutation(
    req,
    "admin.manage",
    command,
    authorizeReviewer,
    async (tx, actor, input) => {
      let target: string, message: string, businessId: string | undefined;
      switch (input.action) {
        case "commission.set":
          await tx.platformSettings.upsert({
            where: { id: 1 },
            update: { commissionBps: input.bps },
            create: { id: 1, commissionBps: input.bps },
          });
          target = String(input.bps) + " bps";
          message = "Commission saved for new reservations.";
          break;
        case "category.save": {
          if (input.id)
            requireMatch(
              await tx.category.findUnique({ where: { id: input.id } }),
            );
          try {
            const category = input.id
              ? await tx.category.update({
                  where: { id: input.id },
                  data: { name: input.name },
                })
              : await tx.category.create({ data: { name: input.name } });
            target = category.id;
          } catch (e) {
            if (
              e instanceof Prisma.PrismaClientKnownRequestError &&
              e.code === "P2002"
            )
              throw new ManagementError(
                409,
                "A category with that name already exists.",
              );
            throw e;
          }
          await tx.outboxEvent.create({
            data: { kind: "catalog.updated", payload: {} },
          });
          message = "Category saved.";
          break;
        }
        case "business.status": {
          const changed = await tx.business.updateMany({
            where: {
              id: input.id,
              archivedAt: null,
              status: input.suspend ? "APPROVED" : "SUSPENDED",
            },
            data: { status: input.suspend ? "SUSPENDED" : "APPROVED" },
          });
          if (!changed.count)
            throw new ManagementError(
              409,
              "This business cannot make that transition.",
            );
          businessId = target = input.id;
          await tx.outboxEvent.create({
            data: { kind: "catalog.updated", payload: { businessId } },
          });
          message = input.suspend
            ? "Business suspended."
            : "Business reinstated.";
          break;
        }
        case "user.status": {
          requireMatch(
            (
              await tx.user.updateMany({
                where: { id: input.id, role: { not: "ADMIN" } },
                data: { suspended: input.suspend },
              })
            ).count,
          );
          if (input.suspend)
            await tx.session.deleteMany({ where: { userId: input.id } });
          target = input.id;
          message = input.suspend
            ? "Account suspended."
            : "Account reinstated.";
          break;
        }
        case "dispute.resolve": {
          const changed = await tx.dispute.updateMany({
            where: { id: input.id, resolvedAt: null },
            data: { resolution: input.resolution, resolvedAt: new Date() },
          });
          if (!changed.count)
            throw new ManagementError(
              409,
              "This dispute is unavailable or already resolved.",
            );
          target = input.id;
          message = "Dispute resolved.";
          break;
        }
      }
      const action =
        "admin." +
        input.action +
        (input.action === "business.status" || input.action === "user.status"
          ? input.suspend
            ? ".suspend"
            : ".reinstate"
          : "");
      await tx.auditLog.create({
        data: { actorId: actor.id, businessId, target, action },
      });
      return { message };
    },
  );
}
