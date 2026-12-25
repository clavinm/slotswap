import { calendarIssue } from "@/features/festivals/calendar";
import { calendarFrom, festivalChange } from "@/server/festival-schedule";
import { ManagementError, mutation } from "@/server/management/http";

export async function POST(req: Request) {
  return mutation(
    req,
    "festivals.configure",
    festivalChange,
    (actor) => {
      if (actor.role !== "ADMIN")
        throw new ManagementError(403, "Administrator access required.");
    },
    async (tx, actor, { revision, id, fields }) => {
      const row = await tx.festivalSchedule.findUniqueOrThrow({
        where: { id: 1 },
      });
      const overrides = {
        ...(row.overrides as Record<string, typeof fields>),
        [id]: fields,
      };
      const issue = calendarIssue(calendarFrom(overrides));
      if (issue) throw new ManagementError(400, issue);
      const saved = await tx.festivalSchedule.updateMany({
        where: { id: 1, revision },
        data: { overrides, revision: { increment: 1 } },
      });
      if (!saved.count)
        throw new ManagementError(
          409,
          "The schedule has changed. Reload the page to see the latest dates.",
        );
      await tx.auditLog.create({
        data: {
          actorId: actor.id,
          action: "festivals.configure",
          target: JSON.stringify({ id, fields }),
        },
      });
      return { message: "Festival schedule saved.", count: revision + 1 };
    },
  );
}
