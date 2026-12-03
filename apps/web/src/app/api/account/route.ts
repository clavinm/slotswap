import { z } from "zod";
import { mutation } from "@/server/management/http";
export function POST(req: Request) {
  return mutation(
    req,
    "account.name",
    z.strictObject({ name: z.string().trim().min(1).max(100) }),
    () => {},
    async (tx, actor, { name }) => {
      await tx.user.update({ where: { id: actor.id }, data: { name } });
      return { message: "Account name updated." };
    },
  );
}
