import { z } from "zod";
import { command } from "@/features/business/contracts";
import { mutation } from "@/server/management/http";
import { authorizeOwner, manage } from "@/server/management/manage";
export async function POST(
  req: Request,
  { params }: { params: Promise<{ id: string }> },
) {
  const { id } = await params;
  if (!z.uuid().safeParse(id).success)
    return Response.json({ error: "Invalid business." }, { status: 400 });
  return mutation(
    req,
    "manage/" + id,
    command,
    (actor, tx) => authorizeOwner(tx, actor, id),
    (tx, actor, input) => manage(tx, actor, id, input),
  );
}
