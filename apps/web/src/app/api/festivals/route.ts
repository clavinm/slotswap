import { festivalSchedule } from "@/server/festival-schedule";

export async function GET() {
  const { events } = await festivalSchedule();
  return Response.json(
    { events: events.filter((event) => event.enabled) },
    {
      headers: { "Cache-Control": "public, max-age=60, s-maxage=60" },
    },
  );
}
