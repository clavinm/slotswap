import { z } from "zod";
import { readVenue } from "@/server/marketplace/venue";

const headers = { "Cache-Control": "no-store" };
const query = z.strictObject({
  branch: z.uuid().optional(),
  slot: z.uuid().optional(),
});

export async function GET(
  request: Request,
  { params }: RouteContext<"/api/marketplace/venues/[id]">,
) {
  const { id } = await params;
  const search = new URL(request.url).searchParams;
  const parsed = query.safeParse(Object.fromEntries(search));
  if (
    !z.uuid().safeParse(id).success ||
    !parsed.success ||
    search.size !== Object.keys(parsed.data).length
  ) {
    return Response.json(
      { error: "Check the venue link." },
      { status: 400, headers },
    );
  }
  try {
    const venue = await readVenue(id, parsed.data.branch, parsed.data.slot);
    if (!venue)
      return Response.json(
        { error: "Venue unavailable." },
        { status: 404, headers },
      );
    return Response.json(venue, { headers });
  } catch {
    return Response.json(
      { error: "Venue temporarily unavailable." },
      { status: 503, headers },
    );
  }
}
