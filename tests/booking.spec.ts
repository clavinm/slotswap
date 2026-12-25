import { test, expect } from "@playwright/test";
import { randomUUID } from "node:crypto";
import { database } from "@slotswap/database";
import { auth } from "../apps/web/src/server/auth";
import { requireTestServices } from "../packages/database/tests/local-target";
import { inventory } from "../packages/domain/tests/fixture";
import { login } from "./support/login";
requireTestServices();
const origin = "http://127.0.0.1:3478";
const db = database();
test.afterAll(() => db.$disconnect());
test("a customer reserves and cancels from the workspace and only they can read the receipt", async ({
  page,
  request,
}) => {
  const email = randomUUID() + "@example.test";
  const signup = await auth().api.signUpEmail({
    asResponse: true,
    body: { email, password: randomUUID(), name: "Reservation fixture" },
  });
  expect(signup.ok).toBe(true);
  await page.context().addCookies(
    signup.headers.getSetCookie().map((header) => {
      const first = header.split(";")[0],
        split = first.indexOf("=");
      return {
        url: origin,
        name: first.slice(0, split),
        value: first.slice(split + 1),
        httpOnly: true,
      };
    }),
  );
  await page.goto("/workspace/customer");
  await page.getByRole("link", { name: "Find a slot" }).click();
  await page
    .getByRole("link", { name: /View slot at/ })
    .first()
    .click();
  await page.getByRole("button", { name: "Reserve this appointment" }).click();
  await expect(
    page.getByRole("heading", { name: "Reservation checkout" }),
  ).toBeVisible();
  await page.getByRole("link", { name: "Booking history" }).click();
  await expect(page.getByText(/Hold ends/)).toBeVisible();
  const held = await db.booking.findFirstOrThrow({
    where: { customer: { email }, status: "RESERVED" },
  });
  const url = "/api/bookings/" + held.id;
  expect((await request.get(url)).status()).toBe(401);
  expect((await (await page.request.get(url)).json()).status).toBe("RESERVED");
  const write = {
    method: "POST",
    headers: { origin, "Idempotency-Key": randomUUID() },
    data: {},
  };
  expect(
    (
      await page.request.fetch(url + "/cancel", {
        ...write,
        headers: { ...write.headers, origin: "https://example.test" },
      })
    ).status(),
  ).toBe(403);
  expect(
    (
      await page.request.fetch(url + "/cancel", {
        ...write,
        data: { status: "CONFIRMED" },
      })
    ).status(),
  ).toBe(400);
  await page.reload();
  await page.getByRole("button", { name: "Cancel reservation" }).click();
  await page
    .getByRole("dialog")
    .getByRole("button", { name: "Confirm action" })
    .click();
  await page
    .getByRole("navigation", { name: "Booking history filters" })
    .getByRole("link", { name: "Cancelled" })
    .click();
  await expect(
    page.locator(".booking-status").filter({ hasText: /^Cancelled$/ }),
  ).toBeVisible();
  expect((await (await page.request.get(url)).json()).status).toBe("CANCELLED");
  expect(
    (await db.slot.findUniqueOrThrow({ where: { id: held.slotId } })).status,
  ).toBe("AVAILABLE");
  const other = await auth().api.signUpEmail({
    asResponse: true,
    body: {
      email: randomUUID() + "@example.test",
      password: randomUUID(),
      name: "Other customer",
    },
  });
  const cookie = other.headers
    .getSetCookie()
    .map((h) => h.split(";")[0])
    .join("; ");
  expect((await request.get(url, { headers: { cookie } })).status()).toBe(404);
  expect(
    (
      await request.fetch(url + "/cancel", {
        ...write,
        headers: { ...write.headers, cookie },
      })
    ).status(),
  ).toBe(404);
});

test("upcoming bookings stay compact and older account links open their own view", async ({
  page,
}) => {
  await page.setViewportSize({ width: 390, height: 800 });
  const user = await login(page.context());
  const fixture = await inventory();
  const visits = [];
  for (let i = 0; i < 5; i++) visits.push(await fixture.slot());
  for (const slot of visits.toReversed()) {
    await db.booking.create({
      data: {
        customerId: user.id,
        slotId: slot.id,
        status: "CONFIRMED",
        pricePaise: 25000,
        commissionBps: 1000,
        commissionPaise: 2500,
      },
    });
  }
  await page.goto("/workspace/customer");
  const items = page
    .getByRole("region", { name: "Booking list" })
    .getByRole("listitem");
  await expect(items).toHaveCount(4);
  await expect(items.first().locator("time")).toHaveAttribute(
    "datetime",
    visits[0].startsAt.toISOString(),
  );
  await expect(
    items.first().getByRole("link", { name: "View ticket" }),
  ).toBeInViewport({ ratio: 1 });
  const pages = page.getByRole("navigation", { name: "Booking history pages" });
  await pages.getByRole("link", { name: "Next" }).click();
  await expect(items).toHaveCount(1);
  await expect(items.first().locator("time")).toHaveAttribute(
    "datetime",
    visits[4].startsAt.toISOString(),
  );
  await pages.getByRole("link", { name: "Previous" }).click();
  await expect(items).toHaveCount(4);
  await page
    .getByRole("navigation", { name: "Account sections" })
    .getByRole("link", { name: "Saved" })
    .click();
  await expect(
    page.getByRole("heading", { name: "Saved businesses" }),
  ).toBeVisible();
  await expect(items).toHaveCount(0);
  await page.goto("/workspace/customer#profile");
  await expect(page).toHaveURL(/section=profile$/);
  await expect(
    page.getByRole("heading", { name: "Account settings" }),
  ).toBeVisible();
});
