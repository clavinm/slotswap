import { viewer } from "../auth";
import { consume } from "../redis";
import { createHash } from "node:crypto";
export function identity(req: Request) {
  const trusted = process.env.SEARCH_TRUSTED_IP_HEADER;
  return createHash("sha256")
    .update(trusted ? req.headers.get(trusted) || "anonymous" : "anonymous")
    .digest("hex");
}
export async function permitted(req: Request, scope: string, max: number) {
  if (req.headers.get("sec-fetch-site") === "cross-site") return false;
  const origin = req.headers.get("origin");
  if (
    origin &&
    origin !== new URL(process.env.BETTER_AUTH_URL || req.url).origin &&
    origin !== new URL(req.url).origin
  )
    return false;
  try {
    const actor =
      req.headers.has("cookie") || req.headers.has("authorization")
        ? await viewer(req.headers)
        : null;
    const subject = actor ? "account:" + actor.id : "ingress:" + identity(req);
    return (
      await consume("search:" + scope + ":" + subject, {
        max,
        window: 60,
      })
    ).allowed;
  } catch {
    return false;
  }
}
