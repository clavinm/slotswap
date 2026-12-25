import { inventory } from "../packages/domain/tests/fixture";
import {
  test,
  expect,
  type BrowserContext,
  type APIRequestContext,
} from "@playwright/test";
import { randomUUID } from "node:crypto";
import { database } from "@slotswap/database";
import { auth } from "../apps/web/src/server/auth";
import { requireTestServices } from "../packages/database/tests/local-target";
requireTestServices();
const db = database(),
  origin = "http://127.0.0.1:3478";
async function account(
  context: BrowserContext,
  role: "ADMIN" | "OWNER" | "CUSTOMER",
) {
  const email = randomUUID() + "@example.test",
    password = randomUUID();
  const res = await auth().api.signUpEmail({
    asResponse: true,
    body: { email, password, name: "Report " + role },
  });
  expect(res.ok).toBe(true);
  await context.addCookies(
    res.headers.getSetCookie().map((raw) => {
      const pair = raw.split(";")[0],
        i = pair.indexOf("=");
      return {
        url: origin,
        name: pair.slice(0, i),
        value: pair.slice(i + 1),
        httpOnly: true,
      };
    }),
  );
  const user = await db.user.update({ where: { email }, data: { role } });
  return { ...user, password };
}
const post = (api: APIRequestContext, path: string, data: object) =>
  api.post(path, {
    data,
    headers: { origin, "Idempotency-Key": randomUUID() },
  });
test.afterAll(() => db.$disconnect());
test("promotions desk creates, activates, reports and enforces access", async ({
  page,
  browser,
  request,
}) => {
  await account(page.context(), "ADMIN");
  const customer = await browser.newContext({ baseURL: origin });
  try {
    await account(customer, "CUSTOMER");
    expect((await request.get("/api/promotions")).status()).toBe(401);
    expect(
      (await customer.request.get("/api/promotions?export=1")).status(),
    ).toBe(403);
    await page.goto("/workspace/promotions");
    await expect(
      page.getByRole("heading", { name: "Promotions and coupons" }),
    ).toBeVisible();
    await page.getByRole("link", { name: "Campaigns", exact: true }).click();
    await page.getByText("Create a campaign", { exact: true }).click();
    const name = "Local opening " + randomUUID().slice(0, 8);
    await page.getByLabel("Campaign name", { exact: true }).fill(name);
    await page.getByLabel("Customer-facing title").fill(name);
    await page
      .getByLabel("Discount value (paise or basis points)")
      .fill("5000");
    await page
      .getByLabel("Start time (ISO with timezone)")
      .fill(new Date(Date.now() - 60000).toISOString());
    await page
      .getByLabel("End time (ISO with timezone)")
      .fill(new Date(Date.now() + 86400000).toISOString());
    const creation = page.getByRole("dialog", { name: "Create a campaign" });
    await creation.getByRole("button", { name: "Create draft" }).click();
    await expect(creation.getByRole("status")).toHaveText("Saved");
    await creation.getByRole("button", { name: "Close", exact: true }).click();
    await page
      .getByRole("link", { name: name + " · DRAFT", exact: true })
      .click();
    const details = page.getByRole("dialog", { name, exact: true });
    await expect(details).toBeVisible();
    expect(new URL(page.url()).hash).toBe("");
    await details.getByRole("button", { name: "Activate campaign" }).click();
    await page
      .getByRole("dialog", { name: "Activate campaign?" })
      .getByRole("button", { name: "Confirm action" })
      .click();
    await expect(details.locator(".record-status")).toHaveText("active");
    await page.keyboard.press("Escape");
    await expect(details).toHaveCount(0);
    await expect(
      page.getByRole("link", { name: name + " · ACTIVE", exact: true }),
    ).toBeFocused();
    await expect(
      page.getByRole("link", { name: name + " · ACTIVE", exact: true }),
    ).toBeVisible();
    const report = await page.request.get("/api/promotions?export=1");
    expect(report.ok()).toBe(true);
    expect(report.headers()["content-disposition"]).toContain(
      "promotion-report.json",
    );
    const data = await report.json();
    const id = data.campaigns.find((p: { name: string }) => p.name === name).id;
    expect(data.analytics.some((row: { id: string }) => row.id === id)).toBe(
      true,
    );
    expect(
      (
        await post(customer.request, "/api/promotions", {
          action: "state",
          state: "PAUSED",
          id,
          confirm: true,
        })
      ).status(),
    ).toBe(403);
    await page
      .getByRole("link", { name: "Campaign budgets", exact: true })
      .click();
    await expect(
      page.getByRole("heading", { name, exact: true }),
    ).toBeVisible();
    await page.getByRole("link", { name: "Analytics", exact: true }).click();
    await page.getByRole("button", { name, exact: true }).click();
    const reportDialog = page.getByRole("dialog", { name, exact: true });
    await expect(
      reportDialog.getByText("Applied-cart conversion"),
    ).toBeVisible();
    await page.keyboard.press("Escape");
    await expect(reportDialog).toHaveCount(0);
    await page.setViewportSize({ width: 390, height: 844 });
    await page.getByRole("link", { name: "Access", exact: true }).click();
    await page
      .getByRole("button", { name: "Create usage group", exact: true })
      .click();
    const group = page.getByRole("dialog", { name: "Create usage group" });
    await group.getByLabel("Group name").fill(name);
    await group.getByLabel("Limit per customer").fill("2");
    await group.getByRole("button", { name: "Create usage group" }).click();
    await expect(group.getByRole("status")).toHaveText("Saved");
    await group.getByRole("button", { name: "Close", exact: true }).click();
    await page.getByRole("link", { name: "Redemptions", exact: true }).click();
    await expect(
      page.getByRole("heading", { name: "Redemption history" }),
    ).toBeVisible();
    await page.getByRole("link", { name: "Audit", exact: true }).click();
    await expect(page.locator(".audit-day").first()).toBeVisible();
    await page.getByRole("button", { name: "Account menu" }).click();
    await page.getByRole("menuitem", { name: "Log out", exact: true }).click();
    await expect(page).toHaveURL(/\/sign-in$/);
    expect(
      await (await page.request.get("/api/auth/get-session")).json(),
    ).toBeNull();
    await page.goto("/workspace/promotions");
    await expect(page).toHaveURL(/\/sign-in$/);
    await page.getByRole("button", { name: "Account menu" }).click();
    await expect(
      page.getByRole("menuitem", { name: "Sign in", exact: true }),
    ).toBeVisible();
  } finally {
    await customer.close();
  }
});

test("coupon HTTP flow preserves the accepted bill and the historical coupon title", async ({
  page,
  browser,
}) => {
  const f = await inventory(),
    user = await account(page.context(), "CUSTOMER"),
    ctx = await browser.newContext({ baseURL: origin });
  try {
    await account(ctx, "ADMIN");
    const code = randomUUID().slice(0, 8).toUpperCase();
    const config = {
      name: code,
      title: "Court evening",
      businessId: f.business.id,
      funding: "MERCHANT",
      value: 5000,
      startsAt: new Date(Date.now() - 60000).toISOString(),
      endsAt: new Date(Date.now() + 86400000).toISOString(),
    };
    const draft = await post(ctx.request, "/api/promotions", {
      action: "create",
      config,
      code,
    });
    expect(draft.ok()).toBe(true);
    const { id } = await draft.json();
    expect(
      (
        await post(ctx.request, "/api/promotions", {
          action: "state",
          id,
          state: "ACTIVE",
          confirm: true,
        })
      ).ok(),
    ).toBe(true);
    const slot = await f.slot();
    const current = await (
      await post(page.request, "/api/cart", {
        action: "select",
        slotId: slot.id,
      })
    ).json();
    const quoted = await (
      await post(page.request, "/api/cart", {
        action: "apply",
        version: current.version,
        cartId: current.id,
        code: code.toLowerCase(),
      })
    ).json();
    expect(quoted.bill.total).toBe(14995);
    expect(quoted.bill).not.toHaveProperty("merchantSettlement");
    const held = await (
      await post(page.request, "/api/cart", {
        action: "reserve",
        quoteId: quoted.quoteId,
      })
    ).json();
    expect(held.pricePaise).toBe(14995);
    const old = await db.promotion.findUniqueOrThrow({ where: { id } });
    expect(
      (
        await post(ctx.request, "/api/promotions", {
          action: "edit",
          id,
          version: old.version,
          config: { ...config, title: "Updated campaign" },
          confirm: true,
        })
      ).ok(),
    ).toBe(true);
    const history = await page.request.get("/api/cart?view=redemptions");
    expect(history.ok()).toBe(true);
    expect(await history.json()).toEqual([
      expect.objectContaining({
        bookingId: held.id,
        amount: 5000,
        promotion: { title: "Court evening" },
      }),
    ]);
    expect(
      (await db.booking.findUniqueOrThrow({ where: { id: held.id } }))
        .customerId,
    ).toBe(user.id);
    await page.goto("/checkout/" + held.id);
    await page.getByRole("button", { name: "Open test checkout" }).click();
    const dialog = page.getByRole("dialog", { name: "Payments" });
    await expect(dialog.getByText(code, { exact: true })).toBeVisible();
    await expect(
      dialog.getByRole("button", { name: /Pay ₹149.95/ }),
    ).toBeVisible();
  } finally {
    await ctx.close();
  }
});
