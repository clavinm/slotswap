import { z } from "zod";
import { BookingError, cancel, getBooking, reserve } from "@slotswap/domain";
import { viewer } from "../auth";
import { consume } from "../redis";
const reservation = z.strictObject({
  slotId: z.uuid(),
  dealId: z.uuid().optional(),
  expectedPricePaise: z.int().min(0).max(2147483647).optional(),
});
export async function bookingRequest(
  req: Request,
  action: "reserve" | "read" | "cancel",
  id?: string,
) {
  const requestId = crypto.randomUUID();
  const headers = { "Cache-Control": "no-store", "X-Request-Id": requestId };
  try {
    if (
      action !== "read" &&
      req.headers.get("origin") !== process.env.BETTER_AUTH_URL
    )
      throw new BookingError(403, "INVALID_ORIGIN", "Invalid request origin.");
    const user = await viewer(req.headers);
    if (!user)
      throw new BookingError(401, "SIGN_IN_REQUIRED", "Sign in to continue.");
    if (user.role === "ADMIN")
      throw new BookingError(
        403,
        "CUSTOMER_REQUIRED",
        "Use a personal booking account.",
      );
    if (action !== "reserve" && !z.uuid().safeParse(id).success)
      throw new BookingError(404, "NOT_FOUND", "Booking not found.");
    if (action === "read")
      return Response.json(await getBooking(user.id, id!), { headers });
    const key = z.uuid().safeParse(req.headers.get("Idempotency-Key"));
    if (!key.success)
      throw new BookingError(
        400,
        "INVALID_KEY",
        "A UUID request identifier is required.",
      );
    const input = await req.json().catch(() => null);
    const quota = await consume("booking/" + user.id, { window: 60, max: 120 });
    if (!quota.allowed)
      throw new BookingError(
        429,
        "RATE_LIMITED",
        "Too many changes. Retry shortly.",
      );
    let receipt;
    if (action === "reserve") {
      const data = reservation.safeParse(input);
      if (!data.success)
        throw new BookingError(
          400,
          "INVALID_INPUT",
          "Check the slot, offer and price.",
        );
      receipt = await reserve(user.id, key.data, data.data);
    } else {
      if (!z.strictObject({}).safeParse(input).success)
        throw new BookingError(
          400,
          "INVALID_INPUT",
          "Send an empty object to cancel.",
        );
      receipt = await cancel(user.id, key.data, id!);
    }
    return Response.json(
      {
        ...receipt,
        message:
          "Booking " + receipt.status.toLowerCase().replaceAll("_", " ") + ".",
      },
      { headers },
    );
  } catch (error) {
    if (!(error instanceof BookingError)) {
      const prismaCode =
        error && typeof error === "object" && "code" in error
          ? String(error.code)
          : "";
      const unknownField =
        error instanceof Error
          ? /Unknown argument `([A-Za-z][A-Za-z0-9_]*)`/.exec(
              error.message,
            )?.[1]
          : undefined;
      console.error(
        JSON.stringify({
          event: "booking.failure",
          requestId,
          action,
          databaseCode: /^P\d{4}$/.test(prismaCode) ? prismaCode : undefined,
          unknownField,
        }),
      );
    }
    const failure =
      error instanceof BookingError
        ? error
        : new BookingError(
            503,
            "TEMPORARILY_UNAVAILABLE",
            "Booking service temporarily unavailable. Retry shortly.",
          );
    return Response.json(
      { error: failure.message, code: failure.code, requestId },
      { status: failure.status, headers },
    );
  }
}
