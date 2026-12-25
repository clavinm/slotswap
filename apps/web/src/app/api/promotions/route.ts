import { viewer } from "@/server/auth";
import { BookingError } from "@slotswap/domain";
import { campaignDesk, manage } from "@slotswap/domain/campaigns";
import { Prisma } from "@prisma/client";
async function handle(req: Request) {
  const headers = { "Cache-Control": "private, no-store", Vary: "Cookie" };
  try {
    const actor = await viewer(req.headers);
    if (!actor)
      throw new BookingError(401, "SIGN_IN_REQUIRED", "Sign in to continue.");
    if (req.method === "GET") {
      const data = await campaignDesk(actor.id);
      return Response.json(data, {
        headers: {
          ...headers,
          ...(new URL(req.url).searchParams.has("export")
            ? {
                "Content-Disposition":
                  'attachment; filename="promotion-report.json"',
              }
            : {}),
        },
      });
    }
    if (req.headers.get("origin") !== process.env.BETTER_AUTH_URL)
      throw new BookingError(403, "INVALID_ORIGIN", "Invalid request origin.");
    return Response.json(
      await manage(actor.id, await req.json().catch(() => null)),
      { headers },
    );
  } catch (e) {
    const issue =
      e instanceof BookingError
        ? e
        : e instanceof Prisma.PrismaClientKnownRequestError &&
            ["P2002", "P2003"].includes(e.code)
          ? new BookingError(
              409,
              "CONFLICT",
              "That code already exists or the selected record is unavailable.",
            )
          : new BookingError(
              503,
              "UNAVAILABLE",
              "Campaign management is temporarily unavailable.",
            );
    return Response.json(
      { error: issue.message, code: issue.code },
      { status: issue.status, headers },
    );
  }
}
export const GET = handle;
export const POST = handle;
