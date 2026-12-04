import { viewer } from "../auth";
import { z } from "zod";
import { ManagementError } from "../management/http";
import { analytics, reportRange } from "./analytics";
export async function reportResponse(req: Request, platform: boolean) {
  const headers = { "Cache-Control": "private, no-store" };
  try {
    const actor = await viewer(req.headers);
    if (!actor) throw new ManagementError(401, "Sign in to continue.");
    if (actor.role !== (platform ? "ADMIN" : "OWNER"))
      throw new ManagementError(403, "Access denied.");
    const input = new URL(req.url).searchParams;
    const fields = {
      from: z.iso.date().optional(),
      to: z.iso.date().optional(),
    };
    const parsed = z
      .strictObject(platform ? fields : { ...fields, businessId: z.uuid() })
      .safeParse(Object.fromEntries(input));
    if (!parsed.success || input.size !== Object.keys(parsed.data).length)
      throw new ManagementError(400, "Invalid report filters.");
    return Response.json(
      await analytics(
        actor,
        platform ? null : input.get("businessId"),
        reportRange(parsed.data.from, parsed.data.to),
      ),
      { headers },
    );
  } catch (e) {
    return Response.json(
      {
        error:
          e instanceof ManagementError
            ? e.message
            : "Reporting temporarily unavailable.",
      },
      { status: e instanceof ManagementError ? e.status : 503, headers },
    );
  }
}
