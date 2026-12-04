import { z } from "zod";
import { readAvailability } from "@/server/marketplace/venue";

const headers = { "Cache-Control": "no-store" };
const query = z.strictObject({
  branch: z.uuid(),
  date: z.iso.date(),
  resource: z.uuid().optional(),
  service: z.uuid().optional(),
  slot: z.uuid().optional(),
  page: z.coerce.number().int().min(1).max(100).default(1),
});

export async function GET(
  request: Request,
  { params }: RouteContext<"/api/marketplace/venues/[id]/availability">,
) {
  const { id } = await params;
  const search = new URL(request.url).searchParams;
  const parsed = query.safeParse(Object.fromEntries(search));
  if (
    !z.uuid().safeParse(id).success ||
    !parsed.success ||
    search.size !== new Set(search.keys()).size
  ) {
    return Response.json(
      { error: "Check the date and availability filters." },
      { status: 400, headers },
    );
  }
  try {
    const result = await readAvailability(id, parsed.data);
    if (result.status === "missing")
      return Response.json(
        { error: "Venue unavailable." },
        { status: 404, headers },
      );
    if (result.status === "date")
      return Response.json(
        {
          error: "Choose a date in the booking window.",
          today: result.today,
          lastDate: result.lastDate,
        },
        { status: 400, headers },
      );
    return Response.json(result.data, { headers });
  } catch {
    return Response.json(
      { error: "Availability temporarily unavailable." },
      { status: 503, headers },
    );
  }
}
