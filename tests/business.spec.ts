import { chooseOption } from "./support/picker";
import {
  test,
  expect,
  type APIRequestContext,
  type BrowserContext,
  type Page,
} from "@playwright/test";
import { auth } from "../apps/web/src/server/auth";
import { randomUUID } from "node:crypto";
import { database } from "@slotswap/database";
import { requireTestServices } from "../packages/database/tests/local-target";
requireTestServices();
const db = database();
const origin = "http://127.0.0.1:3478";
async function account(context: BrowserContext, admin = false) {
  // Issue real sessions to dedicated test fixtures without using public signup quotas.
  const email = randomUUID() + "@example.test";
  const response = await auth().api.signUpEmail({
    asResponse: true,
    body: { email, name: "Phase three fixture", password: randomUUID() },
  });
  expect(response.ok).toBe(true);
  const cookies = response.headers.getSetCookie().map((header) => {
    const pair = header.split(";")[0],
      split = pair.indexOf("=");
    return {
      url: origin,
      name: pair.slice(0, split),
      value: pair.slice(split + 1),
      httpOnly: true,
    };
  });
  await context.addCookies(cookies);
  if (admin)
    await db.user.update({ where: { email }, data: { role: "ADMIN" } });
}
function write(
  api: APIRequestContext,
  url: string,
  data: object,
  key: string = randomUUID(),
) {
  return api.post(url, { headers: { origin, "Idempotency-Key": key }, data });
}
async function success(api: APIRequestContext, url: string, data: object) {
  const res = await write(api, url, data);
  expect(res.status()).toBe(200);
  return (await res.json()) as { id: string; count: number };
}
const future = new Date(Date.now() + 10 * 86400000).toISOString().slice(0, 10);
const weekday = new Date(future + "T12:00:00Z").getUTCDay();
const branchFields = {
  action: "branch.save",
  name: "Harbour",
  locality: "Kadri",
  latitude: 12.87,
  longitude: 74.84,
};
async function branchForm(page: Page, name: string) {
  const details = page
    .locator("details")
    .filter({ has: page.locator("summary", { hasText: /^Add branch$/ }) });
  if (!(await details.getByLabel("Branch name").isVisible()))
    await details.locator("summary").click();
  await details.getByLabel("Branch name").fill(name);
  await details.getByLabel("Locality").fill("Kadri");
  await details.getByLabel("Latitude").fill("12.87");
  await details.getByLabel("Longitude").fill("74.84");
  await details.getByRole("button", { name: "Create branch" }).click();
  await expect(
    page
      .getByRole("navigation", { name: "Choose branch" })
      .getByRole("link", { name, exact: true }),
  ).toHaveAttribute("aria-current", "page");
}
test.afterAll(async () => {
  await db.$disconnect();
});
test("owner and admin complete the branch calendar workflow in the browser", async ({
  page,
  browser,
}) => {
  await account(page.context());
  const admin = await browser.newContext({ baseURL: origin });
  try {
    await account(admin, true);
    const name = "Court " + randomUUID().slice(0, 8);
    await page.goto("/workspace/customer?section=partner");
    await page.getByLabel("Business name").fill(name);
    await page.getByRole("button", { name: "Submit for review" }).click();
    await expect(
      page.getByRole("heading", { name: "Registration pending" }),
    ).toBeVisible();
    const review = await admin.newPage();
    await review.goto("/workspace/admin");
    await review
      .getByRole("listitem")
      .filter({ hasText: name })
      .getByRole("button", { name: "Approve" })
      .click();
    await expect(
      review.getByRole("listitem").filter({ hasText: name }),
    ).toHaveCount(0);
    await page.reload();
    await branchForm(page, "East branch");
    await branchForm(page, "West branch");
    await page.getByText("Add service", { exact: true }).click();
    const service = page
      .locator("details")
      .filter({ has: page.locator("summary", { hasText: /^Add service$/ }) });
    await service.getByLabel("Service name").fill("Court hour");
    await chooseOption(page, service, "Category", "Sports courts");
    await service.getByLabel("Price (₹)", { exact: true }).fill("299.50");
    await service.getByRole("button", { name: "Save service" }).click();
    await expect(
      page.locator("summary", { hasText: "Court hour" }),
    ).toBeVisible();
    await page.getByText("Add resource", { exact: true }).click();
    const resource = page
      .locator("details")
      .filter({ has: page.locator("summary", { hasText: /^Add resource$/ }) });
    await resource.getByLabel("Resource name").fill("Court A");
    await resource.getByRole("button", { name: "Save resource" }).click();
    await expect(page.locator("summary", { hasText: "Court A" })).toBeVisible();
    await page.getByText("Add opening hours", { exact: true }).click();
    await chooseOption(
      page,
      page,
      "Weekday",
      [
        "Sunday",
        "Monday",
        "Tuesday",
        "Wednesday",
        "Thursday",
        "Friday",
        "Saturday",
      ][weekday],
    );
    await page.getByLabel("Opens at").fill("09:00");
    await page.getByLabel("Closes at").fill("11:00");
    await page.getByRole("button", { name: "Save hours" }).click();
    await expect(page.getByText(/09:00–11:00/)).toBeVisible();
    await page.getByLabel("Calendar date").fill(future);
    await page.getByRole("button", { name: "View day" }).click();
    await expect(page).toHaveURL(new RegExp("day=" + future));
    await page.getByText("Add holiday", { exact: true }).click();
    await page.getByLabel("Holiday date").fill(future);
    await page.getByRole("button", { name: "Close for holiday" }).click();
    await expect(page.getByText("Holiday added.")).toBeVisible();
    await page.getByRole("button", { name: "Generate slots" }).click();
    await expect(page.getByText("0 slots generated.")).toBeVisible();
    await page
      .locator(".desk-row")
      .filter({ hasText: future })
      .getByRole("button", { name: "Remove" })
      .click();
    await expect(page.getByText("No holiday closures.")).toBeVisible();
    await page.getByRole("button", { name: "Generate slots" }).click();
    await expect(page.getByRole("button", { name: "Block slot" })).toHaveCount(
      2,
    );
    await page.getByRole("button", { name: "Block slot" }).first().click();
    await expect(page.getByRole("button", { name: "Reopen slot" })).toHaveCount(
      1,
    );
    await page.getByRole("button", { name: "Generate slots" }).click();
    await expect(page.getByText("0 slots generated.")).toBeVisible();
    await page.reload();
    await expect(page.getByRole("button", { name: "Reopen slot" })).toHaveCount(
      1,
    );
    await page.setViewportSize({ width: 360, height: 800 });
    expect(
      await page.evaluate(
        () => document.documentElement.scrollWidth <= innerWidth,
      ),
    ).toBe(true);
  } finally {
    await admin.close();
  }
});

test("scoped writes, idempotent generation, UTC windows and protected inventory", async ({
  page,
  browser,
}) => {
  const request = page.request;
  await account(page.context());
  const admin = await browser.newContext({ baseURL: origin });
  try {
    await account(admin, true);
    const key = randomUUID();
    const registration = { name: "Studio " + randomUUID().slice(0, 8) };
    const register = await write(request, "/api/businesses", registration, key);
    const { id } = await register.json();
    expect(
      (
        await (
          await write(request, "/api/businesses", registration, key)
        ).json()
      ).id,
    ).toBe(id);
    expect(
      (
        await write(request, "/api/businesses", { name: "Other" }, key)
      ).status(),
    ).toBe(409);
    const path = "/api/businesses/" + id + "/manage",
      review = "/api/admin/businesses/" + id + "/review";
    expect((await write(request, path, branchFields)).status()).toBe(409);
    expect(
      (await write(request, review, { status: "APPROVED" })).status(),
    ).toBe(403);
    await success(admin.request, review, { status: "APPROVED" });
    const branchKey = randomUUID();
    const saved = await write(request, path, branchFields, branchKey);
    expect(saved.status()).toBe(200);
    const { id: branchId } = await saved.json();
    const { id: second } = await success(request, path, {
      ...branchFields,
      name: "Second",
    });
    const category = await db.category.findUniqueOrThrow({
      where: { name: "Sports courts" },
    });
    const service = {
      action: "service.save",
      branchId,
      name: "Session",
      categoryId: category.id,
      pricePaise: 40000,
      durationMinutes: 40,
      active: true,
    };
    const { id: serviceId } = await success(request, path, service);
    const resource = {
      action: "resource.save",
      branchId,
      name: "Court",
      categoryId: category.id,
      pricePaise: 29500,
      capacity: 4,
      imageUrls: ["https://example.test/court.webp"],
      active: true,
    };
    const { id: resourceId } = await success(request, path, resource);
    const generate = {
      action: "slots.generate",
      branchId,
      serviceId,
      resourceId,
      date: future,
    };
    expect((await success(request, path, generate)).count).toBe(0);
    const hours = {
      action: "hours.add",
      branchId,
      weekday,
      openMinute: 540,
      closeMinute: 650,
    };
    await success(request, path, hours);
    expect(
      (
        await write(request, path, {
          ...hours,
          openMinute: 570,
          closeMinute: 620,
        })
      ).status(),
    ).toBe(409);
    const results = await Promise.all([
      success(request, path, generate),
      success(request, path, generate),
    ]);
    expect(results.map((r) => r.count).sort()).toEqual([0, 2]);
    const slots = await db.slot.findMany({
      where: { resourceId },
      orderBy: { startsAt: "asc" },
    });
    expect(slots.map((s) => s.startsAt.toISOString())).toEqual([
      future + "T03:30:00.000Z",
      future + "T04:10:00.000Z",
    ]);
    const { id: shortService } = await success(request, path, {
      ...service,
      name: "Short",
      durationMinutes: 30,
    });
    expect(
      (await success(request, path, { ...generate, serviceId: shortService }))
        .count,
    ).toBe(0);
    expect(
      (
        await write(request, path, {
          ...resource,
          id: resourceId,
          branchId: second,
        })
      ).status(),
    ).toBe(404);
    const outsider = await db.businessBranch.findFirstOrThrow({
      where: {
        businessId: { not: id },
        resources: { some: { slots: { some: {} } } },
      },
      include: {
        resources: {
          where: { slots: { some: {} } },
          include: { slots: { take: 1 } },
        },
      },
    });
    const other = outsider.resources[0],
      otherSlot = other.slots[0];
    expect(
      (
        await write(request, path, {
          ...branchFields,
          id: outsider.id,
          name: "Foreign edit",
        })
      ).status(),
    ).toBe(404);
    expect(
      (
        await write(request, path, {
          ...resource,
          id: other.id,
          name: "Foreign resource",
        })
      ).status(),
    ).toBe(404);
    expect(
      (
        await write(request, path, {
          action: "slot.block",
          branchId,
          id: otherSlot.id,
          blocked: true,
        })
      ).status(),
    ).toBe(404);
    expect(
      (
        await write(
          request,
          "/api/businesses/" + outsider.businessId + "/manage",
          { ...branchFields, id: outsider.id },
        )
      ).status(),
    ).toBe(404);
    expect(
      (
        await db.businessBranch.findUniqueOrThrow({
          where: { id: outsider.id },
        })
      ).name,
    ).toBe(outsider.name);
    expect(
      (await db.resource.findUniqueOrThrow({ where: { id: other.id } })).name,
    ).toBe(other.name);
    expect(
      (await db.slot.findUniqueOrThrow({ where: { id: otherSlot.id } })).status,
    ).toBe(otherSlot.status);
    await db.slot.update({
      where: { id: slots[0].id },
      data: { status: "HELD" },
    });
    const holiday = {
      action: "holiday.set",
      branchId,
      date: future,
      closed: true,
    };
    expect((await write(request, path, holiday)).status()).toBe(409);
    expect(await db.businessHoliday.count({ where: { branchId } })).toBe(0);
    await db.slot.update({
      where: { id: slots[0].id },
      data: { status: "AVAILABLE" },
    });
    await success(request, path, holiday);
    expect(
      await db.slot.count({ where: { resourceId, status: "BLOCKED" } }),
    ).toBe(2);
    const unblock = {
      action: "slot.block",
      branchId,
      id: slots[0].id,
      blocked: false,
    };
    expect((await write(request, path, unblock)).status()).toBe(409);
    await success(request, path, { ...holiday, closed: false });
    expect((await success(request, path, generate)).count).toBe(2);
    const fresh = await db.slot.findFirstOrThrow({
      where: { resourceId, retiredAt: null },
      orderBy: { startsAt: "asc" },
    });
    await success(request, path, { ...unblock, id: fresh.id, blocked: true });
    await success(request, path, { ...unblock, id: fresh.id });
    await success(request, path, {
      ...service,
      id: serviceId,
      durationMinutes: 30,
    });
    expect((await success(request, path, generate)).count).toBe(3);
    await success(request, path, {
      ...resource,
      id: resourceId,
      active: false,
    });
    expect((await write(request, path, generate)).status()).toBe(404);
    const reject = await success(request, "/api/businesses", {
      name: "Review fixture",
    });
    await success(
      admin.request,
      "/api/admin/businesses/" + reject.id + "/review",
      { status: "REJECTED" },
    );
    expect(
      (
        await write(
          request,
          "/api/businesses/" + reject.id + "/manage",
          branchFields,
        )
      ).status(),
    ).toBe(409);
    expect(
      await db.auditLog.count({
        where: { businessId: id, action: "branch.save" },
      }),
    ).toBe(2);
    await db.businessMembership.deleteMany({ where: { businessId: id } });
    expect((await write(request, path, branchFields, branchKey)).status()).toBe(
      404,
    );
    await page.goto("/workspace/customer");
    await expect(
      page.getByRole("heading", { name: "My bookings" }),
    ).toBeVisible();
  } finally {
    await admin.close();
  }
});
