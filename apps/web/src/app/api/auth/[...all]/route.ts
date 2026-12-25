import { APIError } from "better-auth/api";
import { auth, viewer } from "@/server/auth";
import { consume } from "@/server/redis";
import {
  phoneNumberInput,
  phoneProvider,
  sendPhoneCode,
} from "@/server/phone-auth";
import { firebaseProject } from "@/server/firebase-phone";
import { z } from "zod";

const writes = new Set([
  "sign-in/email",
  "sign-up/email",
  "sign-out",
  "phone-number/send-otp",
  "phone-number/verify",
]);
const sendInput = z.strictObject({ phoneNumber: phoneNumberInput });
const verifyInput = sendInput.extend({ code: z.string().regex(/^\d{6}$/) });
const firebaseInput = sendInput.extend({
  code: z
    .string()
    .max(4096)
    .regex(/^[\w-]+\.[\w-]+\.[\w-]+$/),
});
type Context = { params: Promise<{ all: string[] }> };
export async function GET(req: Request, { params }: Context) {
  if ((await params).all.join("/") !== "get-session")
    return new Response(null, { status: 404 });
  try {
    const user = await viewer(req.headers);
    return Response.json(
      user
        ? {
            user: {
              id: user.id,
              name: user.name,
              email: user.email,
              phoneNumber: user.phoneNumber ?? null,
              role: user.role,
            },
          }
        : null,
      { headers: { "Cache-Control": "private, no-store" } },
    );
  } catch {
    return Response.json({ error: "AUTH_UNAVAILABLE" }, { status: 503 });
  }
}
export async function POST(req: Request, { params }: Context) {
  const path = (await params).all.join("/");
  if (!writes.has(path)) return new Response(null, { status: 404 });
  if (req.headers.get("origin") !== process.env.BETTER_AUTH_URL)
    return Response.json({ error: "INVALID_ORIGIN" }, { status: 403 });
  try {
    // Bound unauthenticated work even on a local server with no trusted IP header.
    const quota = await consume("public/" + path, { max: 120, window: 60 });
    if (!quota.allowed)
      return Response.json(
        { error: "RATE_LIMITED" },
        { status: 429, headers: { "Retry-After": String(quota.retryAfter) } },
      );
    if (path === "phone-number/send-otp" || path === "phone-number/verify") {
      const body: unknown = await req
        .clone()
        .json()
        .catch(() => null);
      const sending = path === "phone-number/send-otp";
      const parsed = (
        sending ? sendInput : z.union([verifyInput, firebaseInput])
      ).safeParse(body);
      if (!parsed.success)
        return Response.json({ error: "INVALID_OTP_INPUT" }, { status: 400 });
      const provider = phoneProvider(parsed.data.phoneNumber);
      if (
        !sending &&
        !(provider === "firebase" ? firebaseInput : verifyInput).safeParse(body)
          .success
      )
        return Response.json({ error: "INVALID_OTP_INPUT" }, { status: 400 });
      if (sending) {
        if (provider === "firebase") {
          return Response.json(
            { ok: true, provider, projectId: firebaseProject() },
            { headers: { "Cache-Control": "no-store" } },
          );
        }
        const retryAfter = await sendPhoneCode(parsed.data.phoneNumber);
        return retryAfter === null
          ? Response.json(
              { ok: true },
              { headers: { "Cache-Control": "no-store" } },
            )
          : Response.json(
              { error: "RATE_LIMITED" },
              { status: 429, headers: { "Retry-After": String(retryAfter) } },
            );
      }
    }
    const result = await auth().handler(req);
    // Only the HTTP-only cookie carries the session credential to the browser.
    const headers = new Headers({ "Cache-Control": "no-store" });
    for (const cookie of result.headers.getSetCookie())
      headers.append("Set-Cookie", cookie);
    const retryAfter =
      result.headers.get("Retry-After") ?? result.headers.get("X-Retry-After");
    if (retryAfter) headers.set("Retry-After", retryAfter);
    return Response.json(
      result.ok ? { ok: true } : { error: "AUTH_REQUEST_FAILED" },
      { status: result.status, headers },
    );
  } catch (error) {
    if (
      error instanceof APIError &&
      error.body?.code === "SMS_NOT_CONFIGURED"
    ) {
      return Response.json({ error: "SMS_NOT_CONFIGURED" }, { status: 503 });
    }
    return Response.json({ error: "AUTH_UNAVAILABLE" }, { status: 503 });
  }
}
