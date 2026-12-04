import { test, expect } from "@playwright/test";
import { randomUUID } from "node:crypto";
import { database } from "@slotswap/database";
import { auth } from "../apps/web/src/server/auth";
import { requireTestServices } from "../packages/database/tests/local-target";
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
  await page.getByRole("button", { name: "Reserve slot" }).first().click();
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
  await expect(page.getByText(/ · cancelled · /)).toBeVisible();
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
