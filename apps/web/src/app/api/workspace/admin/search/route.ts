import { z } from "zod";
import { Prisma } from "@prisma/client";
import {
  allowedModels,
  settingsSchema,
} from "@slotswap/domain/search/settings";
import { ManagementError, mutation } from "@/server/management/http";
export async function POST(req: Request) {
  const schema = z.discriminatedUnion("action", [
    z.object({ action: z.literal("rebuild") }),
    z.object({ action: z.literal("configure"), settings: settingsSchema }),
  ]);
  return mutation(
    req,
    "search.manage",
    schema,
    (actor) => {
      if (actor.role !== "ADMIN")
        throw new ManagementError(403, "Administrator access required.");
    },
    async (tx, actor, input) => {
      if (input.action === "rebuild") {
        if (!process.env.OPENSEARCH_URL)
          throw new ManagementError(409, "Configure OpenSearch first.");
        await tx.$executeRaw`UPDATE "SearchControl" SET "rebuildRequested"=true WHERE id=1`;
      } else {
        for (const kind of ["intent", "voice"] as const) {
          const model = input.settings.models[kind];
          if (model && !allowedModels(kind).includes(model))
            throw new ManagementError(
              400,
              "Choose a model enabled for this deployment.",
            );
        }
        await tx.$executeRaw(
          Prisma.sql`UPDATE "SearchControl" SET settings=${JSON.stringify(input.settings)}::jsonb WHERE id=1`,
        );
      }
      await tx.auditLog.create({
        data: {
          actorId: actor.id,
          action: "search." + input.action,
          target:
            input.action === "configure"
              ? JSON.stringify(input.settings)
              : "catalogue",
        },
      });
      return {
        message:
          input.action === "configure"
            ? "Search configuration saved."
            : "Rebuild requested. The search worker will pick it up.",
      };
    },
  );
}
