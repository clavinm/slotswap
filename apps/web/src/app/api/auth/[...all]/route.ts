import { auth, viewer } from "@/server/auth";
import { consume } from "@/server/redis";

const writes = new Set(["sign-in/email", "sign-up/email", "sign-out"]);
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
  } catch {
    return Response.json({ error: "AUTH_UNAVAILABLE" }, { status: 503 });
  }
}
