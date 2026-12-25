import { z } from "zod";
import { BookingError, reserve } from "@slotswap/domain";
import {
  customerCart,
  editCart,
  reservationInput,
} from "@slotswap/domain/cart";
import { viewer } from "@/server/auth";
import { consume } from "@/server/redis";
import { database } from "@slotswap/database";
const version = z.int().positive();
const input = z.discriminatedUnion("action", [
  z.strictObject({
    action: z.literal("select"),
    slotId: z.uuid(),
    dealId: z.uuid().optional(),
    version: version.optional(),
  }),
  z.strictObject({
    action: z.literal("apply"),
    code: z.string().trim().min(1).max(32),
    cartId: z.uuid(),
    version,
  }),
  z.strictObject({ action: z.literal("remove"), cartId: z.uuid(), version }),
  z.strictObject({ action: z.literal("discard"), cartId: z.uuid(), version }),
  z.strictObject({ action: z.literal("quote") }),
  z.strictObject({ action: z.literal("reserve"), quoteId: z.uuid() }),
]);
async function handle(req: Request) {
  const headers = { "Cache-Control": "private, no-store", Vary: "Cookie" };
  try {
    const user = await viewer(req.headers);
    if (!user)
      throw new BookingError(401, "SIGN_IN_REQUIRED", "Sign in to continue.");
    if (user.role === "ADMIN")
      throw new BookingError(
        403,
        "CUSTOMER_REQUIRED",
        "Use a personal booking account.",
      );
    if (req.method === "GET") {
      if (new URL(req.url).searchParams.get("view") === "redemptions") {
        const rows = await database().$queryRaw<
          {
            bookingId: string;
            amount: number;
            status: string;
            createdAt: Date;
            title: string;
          }[]
        >`SELECT r."bookingId",r.amount,r.status::text,r."createdAt",line->>'title' AS title
          FROM "CouponRedemption" r JOIN "CheckoutQuote" q ON q."bookingId"=r."bookingId"
          CROSS JOIN LATERAL jsonb_array_elements(q.bill->'adjustments') line
          WHERE r."customerId"=${user.id}::uuid AND line->>'promotionId'=r."promotionId"::text
          ORDER BY r."createdAt" DESC,r.id`;
        return Response.json(
          rows.map(({ title, ...row }) => ({ ...row, promotion: { title } })),
          { headers },
        );
      }
      return Response.json(
        customerCart(await editCart(user.id, { action: "read" })),
        { headers },
      );
    }
    if (req.headers.get("origin") !== process.env.BETTER_AUTH_URL)
      throw new BookingError(403, "INVALID_ORIGIN", "Invalid origin.");
    const body = input.safeParse(await req.json().catch(() => null));
    if (!body.success)
      throw new BookingError(
        400,
        "INVALID_INPUT",
        "Check the selection and try again.",
      );
    const action = body.data;
    if (
      !(
        await consume(
          "promotion/" +
            user.id +
            "/" +
            (action.action === "apply" ? "apply" : "cart"),
          { window: 60, max: action.action === "apply" ? 12 : 120 },
        )
      ).allowed
    )
      throw new BookingError(
        429,
        "RATE_LIMITED",
        "Too many requests. Retry shortly.",
      );
    if (action.action === "reserve") {
      const key = z.uuid().safeParse(req.headers.get("Idempotency-Key"));
      if (!key.success)
        throw new BookingError(
          400,
          "INVALID_KEY",
          "Reservation identifier required.",
        );
      return Response.json(
        await reserve(
          user.id,
          key.data,
          await reservationInput(user.id, action.quoteId),
        ),
        { headers },
      );
    }
    return Response.json(customerCart(await editCart(user.id, action)), {
      headers,
    });
  } catch (e) {
    const failure =
      e instanceof BookingError
        ? e
        : new BookingError(
            503,
            "UNAVAILABLE",
            "Booking review is temporarily unavailable.",
          );
    return Response.json(
      { code: failure.code, error: failure.message },
      { status: failure.status, headers },
    );
  }
}
export const POST = handle;
export const GET = handle;
