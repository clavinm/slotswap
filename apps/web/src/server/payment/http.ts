import { z } from "zod";
import { BookingError } from "@slotswap/domain";
import { scenarios, webhookAuthorized } from "@slotswap/domain/gateway";
import {
  beginCheckout,
  redeem,
  refreshCheckout,
  verifyJuspay,
} from "@slotswap/domain/payments";
import { viewer } from "../auth";
import { consume } from "../redis";

import { checkoutMethods } from "../../features/payment/demo-methods";

const checkout = z.discriminatedUnion("action", [
  z.strictObject({
    action: z.literal("start"),
    id: z.uuid(),
    terms: z.literal(true),
    simulation: z.literal(true).optional(),
    method: z.enum(checkoutMethods),
    scenario: z.enum(scenarios).default("success"),
  }),
  z.strictObject({
    action: z.enum(["refresh", "complete"]),
    id: z.uuid(),
    simulation: z.literal(true).optional(),
  }),
]);
const headers = { "Cache-Control": "no-store" };
function fail(status: number, code: string, message: string): never {
  throw new BookingError(status, code, message);
}
function failure(e: unknown) {
  const err =
    e instanceof BookingError
      ? e
      : new BookingError(
          503,
          "RETRY",
          "Test payment service unavailable. Try again.",
        );
  return Response.json(
    { code: err.code, error: err.message },
    { status: err.status, headers },
  );
}
export async function mutation(req: Request, checkIn = false) {
  try {
    if (req.headers.get("origin") !== process.env.BETTER_AUTH_URL)
      fail(403, "ORIGIN", "Invalid request origin.");
    const user = await viewer(req.headers);
    if (!user) fail(401, "SIGN_IN", "Sign in to continue.");
    if (user.role === "ADMIN" || (checkIn && user.role !== "OWNER"))
      fail(403, "ROLE", "This account cannot make that change.");
    if (
      !(await consume("checkout/" + user.id, { window: 60, max: 80 })).allowed
    )
      fail(429, "RATE_LIMIT", "Retry shortly.");
    const input = await req.json().catch(() => null);
    if (checkIn) {
      const data = z
        .strictObject({
          businessId: z.uuid(),
          token: z.string().regex(/^[A-Za-z0-9_-]{43}$/),
        })
        .safeParse(input);
      if (!data.success)
        fail(400, "INPUT", "Enter the ticket code from the QR.");
      await redeem(user.id, data.data.businessId, data.data.token);
      return Response.json(
        { message: "Checked in. Booking completed." },
        { headers },
      );
    }
    const body = checkout.safeParse(input);
    if (!body.success)
      fail(
        400,
        "INPUT",
        "Check the payment details and accept the test checkout terms.",
      );
    const d = body.data;
    if (d.action === "start")
      return Response.json(
        await beginCheckout(user.id, d.id, d.method, d.scenario, d.simulation),
        { headers },
      );
    await refreshCheckout(user.id, d.id, d.action === "complete", d.simulation);
    return Response.json({ message: "Payment status checked." }, { headers });
  } catch (e) {
    return failure(e);
  }
}
const reference = z.string().regex(/^[a-f0-9]{20}$/);
export async function webhook(req: Request) {
  try {
    if (!webhookAuthorized(req.headers.get("authorization")))
      fail(401, "UNAUTHORIZED", "Webhook authentication required.");
    const body = await req.json().catch(() => null);
    const id = reference.safeParse(
      body?.content?.order?.order_id ??
        body?.content?.txn?.order_id ??
        body?.content?.refund?.order_id,
    );
    if (!id.success) fail(400, "ORDER", "Invalid order reference.");
    await verifyJuspay(id.data);
    return Response.json({ received: true }, { headers });
  } catch (e) {
    return failure(e);
  }
}
export async function returned(req: Request) {
  try {
    const raw =
      req.method === "POST"
        ? (await req.formData()).get("order_id")
        : new URL(req.url).searchParams.get("order_id");
    const id = reference.safeParse(raw);
    if (!id.success) fail(400, "ORDER", "Invalid order reference.");
    const booking = await verifyJuspay(id.data);
    return new Response(null, {
      status: 303,
      headers: { ...headers, Location: "/checkout/" + booking },
    });
  } catch (e) {
    return failure(e);
  }
}
