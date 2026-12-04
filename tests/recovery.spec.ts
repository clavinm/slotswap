import {
  expect,
  test,
  type BrowserContext,
  type APIRequestContext,
} from "@playwright/test";
import { randomUUID } from "node:crypto";
import { database } from "@slotswap/database";
import { auth } from "../apps/web/src/server/auth";
import { inventory } from "../packages/domain/tests/fixture";
import { requireTestServices } from "../packages/database/tests/local-target";
requireTestServices();
const db = database(),
  origin = "http://127.0.0.1:3478";
async function login(ctx: BrowserContext) {
  const email = randomUUID() + "@example.test",
    response = await auth().api.signUpEmail({
      asResponse: true,
      body: { name: "Recovery fixture", email, password: randomUUID() },
    });
  expect(response.ok).toBe(true);
  await ctx.addCookies(
    response.headers.getSetCookie().map((header) => {
      const pair = header.split(";")[0],
        i = pair.indexOf("=");
      return {
        url: origin,
        name: pair.slice(0, i),
        value: pair.slice(i + 1),
        httpOnly: true,
      };
    }),
  );
  return db.user.findUniqueOrThrow({ where: { email } });
}
const write = (
  api: APIRequestContext,
  path: string,
  body: object,
  key = randomUUID(),
) =>
  api.post(path, { data: body, headers: { origin, "Idempotency-Key": key } });
test.afterAll(() => db.$disconnect());
test("owner configures, previews, publishes and withdraws; the customer sees the same quote and cancellation republishes once", async ({
  page,
  browser,
  request,
}) => {
  const f = await inventory(),
    other = await inventory(),
    slot = await f.slot(),
    owner = await login(page.context());
  await db.user.update({ where: { id: owner.id }, data: { role: "OWNER" } });
  await db.businessMembership.create({
    data: { businessId: f.business.id, userId: owner.id },
  });
  const manage = "/api/businesses/" + f.business.id + "/manage";
  const preview = {
    action: "price.preview",
    original: 19995,
    remaining: 10080,
    fixed: null,
  };
  expect((await write(request, manage, preview)).status()).toBe(401);
  expect(
    (
      await write(
        page.request,
        "/api/businesses/" + other.business.id + "/manage",
        preview,
      )
    ).status(),
  ).toBe(404);
  expect(
    (
      await write(page.request, manage, {
        action: "deal.publish",
        slotId: (await other.slot()).id,
        fixed: null,
        cutoffBefore: 0,
      })
    ).status(),
  ).toBe(404);
  const day = new Intl.DateTimeFormat("en-CA", {
    timeZone: f.branch.timezone,
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  }).format(slot.startsAt);
  await page.goto("/workspace/owner/" + f.business.id + "?day=" + day);
  const panel = page.locator("#recovery");
  await panel
    .getByText("Recovery settings and pricing rules", { exact: true })
    .click();
  await panel
    .getByLabel("Publish eligible cancelled appointments automatically")
    .check();
  await panel.getByLabel("Maximum recovery window").fill("20000");
  await panel.getByLabel("Within this many minutes").first().fill("15000");
  await panel.getByLabel("Discount (%)", { exact: true }).first().fill("25");
  await panel.getByRole("button", { name: "Save recovery settings" }).click();
  await expect(panel.getByText("Recovery settings saved.")).toBeVisible();
  await panel.getByText("Pricing simulator", { exact: true }).click();
  await panel.getByLabel("Regular listing price").fill("199.95");
  await panel.getByLabel("Minutes until appointment").fill("10080");
  await panel.getByRole("button", { name: "Calculate price" }).click();
  await expect(
    panel.getByText("Estimated price ₹149.96 · Savings ₹49.99"),
  ).toBeVisible();
  await panel
    .getByText("Manage offers for the selected calendar day", { exact: true })
    .click();
  await panel.getByLabel("Fixed offer price").fill("125");
  await panel.getByRole("button", { name: "Publish offer" }).click();
  const withdraw = panel.getByRole("button", { name: "Withdraw offer" });
  await expect(withdraw).toBeVisible();
  const results = async (q = "") =>
    (
      await (
        await request.get(
          "/api/marketplace?q=" + encodeURIComponent(f.business.name) + q,
        )
      ).json()
    ).items;
  expect((await results())[0]).toMatchObject({ price: 12500, original: 19995 });
  await withdraw.click();
  await page
    .getByRole("dialog")
    .getByRole("button", { name: "Confirm action" })
    .click();
  await expect(
    panel.getByRole("button", { name: "Publish offer" }),
  ).toBeVisible();
  expect((await results())[0].dealId).toBeNull();
  await panel.getByLabel("Fixed offer price").fill("");
  await panel.getByRole("button", { name: "Publish offer" }).click();
  await expect(withdraw).toBeVisible();
  const [offer] = await results("&min=149.96&max=149.96");
  expect(offer).toMatchObject({ price: 14996, original: 19995, discount: 25 });
  expect(await results("&collection=recovered")).toEqual([]);
  expect(offer.nextPriceAt).toBeTruthy();
  const client = await browser.newContext({ baseURL: origin });
  try {
    await login(client);
    expect((await write(client.request, manage, preview)).status()).toBe(403);
    const held = await write(client.request, "/api/bookings/reserve", {
      slotId: slot.id,
      dealId: offer.dealId,
      expectedPricePaise: offer.price,
    });
    expect(held.status()).toBe(200);
    const b = await held.json();
    expect(
      (
        await write(page.request, manage, {
          action: "deal.withdraw",
          dealId: offer.dealId,
        })
      ).status(),
    ).toBe(409);
    const paid = await write(client.request, "/api/payments/checkout", {
      id: b.id,
      action: "start",
      method: "Test card",
      terms: true,
    });
    expect(paid.status()).toBe(200);
    expect(
      (await db.payment.findFirstOrThrow({ where: { bookingId: b.id } }))
        .amountPaise,
    ).toBe(14996);
    const path = "/api/bookings/" + b.id + "/cancel";
    const calls = await Promise.all([
      write(client.request, path, {}),
      write(client.request, path, {}),
    ]);
    expect(calls.map((r) => r.status())).toEqual([200, 200]);
    const [replacement] = await results();
    expect(replacement.price).toBe(14996);
    expect(replacement.dealId).not.toBe(offer.dealId);
    const recovered = await results("&collection=recovered");
    expect(recovered).toEqual([replacement]);
    expect(recovered[0]).not.toHaveProperty("sourceBookingId");
    expect(recovered[0]).not.toHaveProperty("customerId");
    expect(await db.deal.count({ where: { sourceBookingId: b.id } })).toBe(1);
    expect(
      (
        await write(client.request, "/api/payments/checkout", {
          action: "refresh",
          id: b.id,
        })
      ).status(),
    ).toBe(200);
    expect(
      await db.refund.count({
        where: { payment: { bookingId: b.id }, status: "SUCCEEDED" },
      }),
    ).toBe(1);
  } finally {
    await client.close();
  }
});
