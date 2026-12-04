import { database } from "@slotswap/database";

export async function GET() {
  const headers = { "Cache-Control": "no-store" };
  try {
    const items = await database().category.findMany({
      orderBy: { name: "asc" },
      select: { id: true, name: true },
    });
    return Response.json({ items }, { headers });
  } catch {
    return Response.json(
      { error: "Marketplace categories temporarily unavailable." },
      { status: 503, headers },
    );
  }
}
