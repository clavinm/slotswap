import { viewer } from "@/server/auth";
import { ownedBusiness } from "@/server/businesses";
import { z } from "zod";
export async function GET(
  req: Request,
  { params }: { params: Promise<{ id: string }> },
) {
  const user = await viewer(req.headers);
  if (!user)
    return Response.json({ error: "SIGN_IN_REQUIRED" }, { status: 401 });
  if (user.role !== "OWNER")
    return Response.json({ error: "FORBIDDEN" }, { status: 403 });
  const { id } = await params;
  const business = z.uuid().safeParse(id).success
    ? await ownedBusiness(id, user.id)
    : null;
  if (!business)
    return Response.json({ error: "BUSINESS_NOT_FOUND" }, { status: 404 });
  return Response.json(business, {
    headers: { "Cache-Control": "private, no-store" },
  });
}
