import { resultClick } from "@slotswap/domain/search/attribution";
import { viewer } from "@/server/auth";
import { z } from "zod";
import { metric } from "@/server/search/activity";
import { permitted } from "@/server/search/limits";
export async function POST(req: Request) {
  const event = new URL(req.url).searchParams.get("type");
  if (!event || !["suggestionSelected", "resultOpened"].includes(event))
    return Response.json({ error: "Unknown search event." }, { status: 400 });
  if (!(await permitted(req, "events", 60)))
    return new Response(null, { status: 429 });
  const params = new URL(req.url).searchParams;
  if (event === "resultOpened" && params.has("searchId")) {
    const ids = z
      .tuple([z.uuid(), z.uuid()])
      .safeParse([params.get("searchId"), params.get("slot")]);
    if (!ids.success)
      return Response.json(
        { error: "Invalid search reference." },
        { status: 400 },
      );
    const actor = await viewer(req.headers);
    if (actor) await resultClick(actor.id, ids.data[0], ids.data[1]);
  }
  await metric(event);
  return new Response(null, { status: 204 });
}
