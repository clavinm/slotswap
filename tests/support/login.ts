import { expect, type BrowserContext } from "@playwright/test";
import { randomUUID } from "node:crypto";
import { database } from "@slotswap/database";
import { auth } from "../../apps/web/src/server/auth";
import { requireTestServices } from "../../packages/database/tests/local-target";
export async function login(ctx: BrowserContext) {
  requireTestServices();
  const email = randomUUID() + "@example.test";
  const res = await auth().api.signUpEmail({
    asResponse: true,
    body: { email, name: "Ticket holder", password: randomUUID() },
  });
  expect(res.ok).toBe(true);
  await ctx.addCookies(
    res.headers.getSetCookie().map((h) => {
      const pair = h.split(";")[0],
        i = pair.indexOf("=");
      return {
        url: "http://127.0.0.1:3478",
        name: pair.slice(0, i),
        value: pair.slice(i + 1),
        httpOnly: true,
      };
    }),
  );
  return database().user.findUniqueOrThrow({ where: { email } });
}
