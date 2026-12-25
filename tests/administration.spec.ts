import { chooseOption } from "./support/picker";
import {
  test,
  expect,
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
test("admin directories, suspension, category changes, commission, disputes, audit and monitoring use authorized persisted data", async ({
  page,
  browser,
  request,
}) => {
  test.setTimeout(60000);
  const customer = await browser.newContext({ baseURL: origin }),
    owner = await browser.newContext({ baseURL: origin });
  try {
    const [admin, u, o, f] = await Promise.all([
      account(page.context(), "ADMIN"),
      account(customer, "CUSTOMER"),
      account(owner, "OWNER"),
      inventory(),
    ]);
    await db.businessMembership.create({
      data: { businessId: f.business.id, userId: o.id },
    });
    const slot = await f.slot(),
      hold = await post(customer.request, "/api/bookings/reserve", {
        slotId: slot.id,
      });
    expect(hold.ok()).toBe(true);
    const bookingId = (await hold.json()).id;
    const actions = [
      { action: "user.status", id: u.id, suspend: true },
      { action: "business.status", id: f.business.id, suspend: true },
      { action: "category.save", name: "Other" },
      { action: "commission.set", bps: 10 },
      { action: "dispute.resolve", id: randomUUID(), resolution: "Reviewed" },
    ];
    expect((await request.get("/api/admin/analytics")).status()).toBe(401);
    for (const c of [customer, owner]) {
      expect((await c.request.get("/api/admin/analytics")).status()).toBe(403);
      for (const action of actions)
        expect(
          (await post(c.request, "/api/admin/manage", action)).status(),
        ).toBe(403);
    }
    expect(
      (
        await post(owner.request, "/api/disputes", {
          bookingId,
          reason: "Not my booking",
        })
      ).status(),
    ).toBe(404);
    const client = await customer.newPage();
    await client.goto("/checkout/" + bookingId);
    await client.getByText("Report a booking issue").click();
    const reason = "Fixture appointment mismatch " + bookingId;
    await client.getByLabel("What happened?").fill(reason);
    await client.getByRole("button", { name: "Submit dispute" }).click();
    await expect(client.getByText("Awaiting review")).toBeVisible();
    const platform = await page.request.get("/api/admin/analytics");
    expect(platform.status()).toBe(200);
    expect((await platform.json()).total.gmv).toBeGreaterThan(0);
    await page.goto("/workspace/admin");
    await expect(
      page.getByRole("heading", { name: "Revenue report" }),
    ).toBeVisible();
    const nav = page.getByRole("navigation", { name: "Administration" });
    await nav.getByRole("link", { name: "Disputes" }).click();
    await page.getByLabel("Search disputes").fill(reason);
    await page.getByRole("button", { name: "Search", exact: true }).click();
    const disputeRow = page
      .getByRole("listitem")
      .filter({ hasText: bookingId });
    await disputeRow
      .getByLabel("Resolution for the customer")
      .fill("Appointment details corrected");
    await disputeRow.getByRole("button", { name: "Resolve dispute" }).click();
    await expect(disputeRow).toContainText("Resolved");
    await client.reload();
    await expect(
      client.getByText("Appointment details corrected"),
    ).toBeVisible();
    await nav.getByRole("link", { name: "Categories" }).click();
    const category = "Training " + randomUUID().slice(0, 8);
    await page.getByLabel("New category name").fill(category);
    await page.getByRole("button", { name: "Add category" }).click();
    await expect(page.getByText("Category saved.")).toBeVisible();
    await page.getByLabel("Search categories").fill(category);
    await page.getByRole("button", { name: "Search", exact: true }).click();
    const row = page.getByRole("listitem").filter({ hasText: category });
    await row.getByText("Rename", { exact: true }).click();
    await row
      .getByLabel("Category name", { exact: true })
      .fill(category + " B");
    await row.getByRole("button", { name: "Rename category" }).click();
    await expect(row.locator("strong")).toHaveText(category + " B");
    await nav.getByRole("link", { name: "Businesses" }).click();
    await page.getByLabel("Search businesses").fill(f.business.name);
    await page.getByRole("button", { name: "Search", exact: true }).click();
    await page
      .getByRole("button", { name: "Manage", exact: true })
      .first()
      .click();
    await page.getByRole("button", { name: "Suspend business" }).click();
    await page
      .getByRole("dialog")
      .getByRole("button", { name: "Confirm action" })
      .click();
    await expect(
      page.getByRole("button", { name: "Reinstate business" }),
    ).toBeVisible();
    await client.goto("/marketplace/" + f.business.id);
    await expect(
      client.getByText("This page could not be found."),
    ).toBeVisible();
    await page.getByRole("button", { name: "Reinstate business" }).click();
    await expect(
      page.getByRole("button", { name: "Suspend business" }),
    ).toBeVisible();
    await nav.getByRole("link", { name: "Users" }).click();
    await page.getByLabel("Search users").fill(u.email);
    await page.getByRole("button", { name: "Search", exact: true }).click();
    await page
      .getByRole("button", { name: "Manage", exact: true })
      .first()
      .click();
    await page.getByRole("button", { name: "Suspend account" }).click();
    await page
      .getByRole("dialog")
      .getByRole("button", { name: "Confirm action" })
      .click();
    await expect(
      page.getByRole("button", { name: "Reinstate account" }),
    ).toBeVisible();
    expect(
      (await customer.request.head("/api/events?scope=personal")).status(),
    ).toBe(401);
    const signin = () =>
      auth().api.signInEmail({
        asResponse: true,
        body: { email: u.email, password: u.password },
      });
    expect((await signin()).status).toBe(403);
    await page.getByRole("button", { name: "Reinstate account" }).click();
    await expect(
      page.getByRole("button", { name: "Suspend account" }),
    ).toBeVisible();
    expect((await signin()).status).toBe(200);
    await nav.getByRole("link", { name: "Commission", exact: true }).click();
    const percent = page.getByLabel("Platform commission (%)");
    const previous = await percent.inputValue();
    await percent.fill(previous);
    await page.getByRole("button", { name: "Save commission" }).click();
    await expect(
      page.getByText("Commission saved for new reservations."),
    ).toBeVisible();
    await nav.getByRole("link", { name: "Audit log" }).click();
    await expect(
      page.getByText("admin.commission.set", { exact: true }).first(),
    ).toBeVisible();
    expect(
      await db.auditLog.count({
        where: { actorId: admin.id, action: "dispute.open" },
      }),
    ).toBe(0);
    await nav.getByRole("link", { name: "System events" }).click();
    await expect(
      page.getByText("PostgreSQL online · Redis online"),
    ).toBeVisible();
    await expect(
      page.getByRole("heading", { name: "Background worker" }),
    ).toBeVisible();
    await nav.getByRole("link", { name: "Bookings and payments" }).click();
    await page.getByLabel("Search bookings and payments").fill(u.email);
    await page.getByRole("button", { name: "Search", exact: true }).click();
    await expect(page.getByText(new RegExp(bookingId))).toBeVisible();
  } finally {
    await customer.close();
    await owner.close();
  }
});
test("owner day and week calendar, resource and status filters, report range and cancellation stay inside the business", async ({
  page,
  browser,
}) => {
  const customer = await browser.newContext({ baseURL: origin });
  try {
    const [owner, u, f, foreign] = await Promise.all([
      account(page.context(), "OWNER"),
      account(customer, "CUSTOMER"),
      inventory(),
      inventory(),
    ]);
    await db.businessMembership.create({
      data: { businessId: f.business.id, userId: owner.id },
    });
    const today = await f.slot(),
      next = await f.slot(),
      other = await foreign.slot();
    const later = new Date(+today.startsAt + 3 * 86400000);
    await db.slot.update({
      where: { id: next.id },
      data: { startsAt: later, endsAt: new Date(+later + 1800000) },
    });
    const extra = await db.resource.create({
      data: { branchId: f.branch.id, name: "Second court" },
    });
    await db.slot.create({
      data: {
        branchId: f.branch.id,
        serviceId: f.service.id,
        resourceId: extra.id,
        startsAt: later,
        endsAt: new Date(+later + 1800000),
        status: "BLOCKED",
      },
    });
    const reservations = await Promise.all(
      [next, other].map((s) =>
        post(customer.request, "/api/bookings/reserve", { slotId: s.id }),
      ),
    );
    for (const res of reservations) expect(res.ok()).toBe(true);
    const foreignId = (await reservations[1].json()).id;
    expect(
      (
        await post(
          page.request,
          "/api/businesses/" + f.business.id + "/manage",
          { action: "booking.cancel", bookingId: foreignId },
        )
      ).status(),
    ).toBe(404);
    const date = new Date(+today.startsAt + 19800000)
      .toISOString()
      .slice(0, 10);
    const base = "/api/business/analytics?businessId=";
    expect((await page.request.get(base + foreign.business.id)).status()).toBe(
      404,
    );
    expect((await customer.request.get(base + f.business.id)).status()).toBe(
      403,
    );
    expect(
      (
        await page.request.get(
          base + f.business.id + "&from=2030-03-01&to=2029-01-01",
        )
      ).status(),
    ).toBe(400);
    await page.goto("/workspace/owner/" + f.business.id + "?day=" + date);
    const calendar = page.locator("#inventory");
    await expect(calendar.locator("li.desk-row")).toHaveCount(1);
    await chooseOption(page, calendar, "Calendar view", "Seven days");
    await calendar.getByRole("button", { name: "View day" }).click();
    await expect(calendar.locator("li.desk-row")).toHaveCount(3);
    await chooseOption(page, calendar, "Calendar resource", f.resource.name);
    await chooseOption(page, calendar, "Slot state", "Held");
    await calendar.getByRole("button", { name: "View week" }).click();
    await expect(calendar.locator("li.desk-row")).toHaveCount(1);
    await calendar.getByText("Booking details").click();
    await expect(calendar).toContainText(u.name);
    await calendar
      .getByRole("button", { name: "Cancel customer booking" })
      .click();
    await page
      .getByRole("dialog")
      .getByRole("button", { name: "Confirm action" })
      .click();
    await expect(calendar.locator("li.desk-row")).toHaveCount(0);
    const range = page.locator("#revenue");
    await range.getByLabel("From", { exact: true }).fill(date);
    await range.getByLabel("Through", { exact: true }).fill(date);
    await range.getByRole("button", { name: "Apply dates" }).click();
    await expect(page).toHaveURL(new RegExp("from=" + date));
    await chooseOption(page, range, "Measure", "Occupancy (%)");
    await expect(range.locator(".recharts-surface").first()).toBeVisible();
    await range.getByText("Daily commission statement").click();
    await expect(range.getByRole("rowheader", { name: date })).toBeVisible();
    expect(
      (await db.booking.findUniqueOrThrow({ where: { id: foreignId } })).status,
    ).toBe("RESERVED");
  } finally {
    await customer.close();
  }
});
