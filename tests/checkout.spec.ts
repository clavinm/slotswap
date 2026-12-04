import { expect, test, type BrowserContext } from "@playwright/test";
import { randomUUID } from "node:crypto";
import { database } from "@slotswap/database";
import { auth } from "../apps/web/src/server/auth";
import { inventory } from "../packages/domain/tests/fixture";
import { requireTestServices } from "../packages/database/tests/local-target";
requireTestServices();
const db = database(),
  origin = "http://127.0.0.1:3478";
async function login(ctx: BrowserContext) {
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
        url: origin,
        name: pair.slice(0, i),
        value: pair.slice(i + 1),
        httpOnly: true,
      };
    }),
  );
  return db.user.findUniqueOrThrow({ where: { email } });
}
test.afterAll(() => db.$disconnect());
test("customer reserves, pays, reopens the QR from history and presents it at the owner desk", async ({
  page,
  browser,
  request,
}) => {
  const f = await inventory(),
    s = await f.slot();
  await login(page.context());
  await page.setViewportSize({ width: 375, height: 800 });
  await page.goto(
    "/marketplace/" +
      f.business.id +
      "?branch=" +
      f.branch.id +
      "&slot=" +
      s.id,
  );
  await page.getByRole("button", { name: "Reserve this appointment" }).click();
  await page.getByRole("link", { name: "Checkout and ticket" }).click();
  await expect(page.getByText(/Reservation expires/)).toBeVisible();
  const id = new URL(page.url()).pathname.split("/").pop()!;
  const body = {
    action: "start",
    terms: true,
    method: "Test UPI",
    scenario: "success",
    id,
  };
  expect(
    (
      await request.post("/api/payments/checkout", {
        headers: { origin },
        data: body,
      })
    ).status(),
  ).toBe(401);
  expect(
    (
      await page.request.post("/api/payments/checkout", {
        headers: { origin },
        data: { ...body, terms: false },
      })
    ).status(),
  ).toBe(400);
  expect(
    (
      await page.request.post("/api/payments/checkout", {
        headers: { origin },
        data: { ...body, amountPaise: 1 },
      })
    ).status(),
  ).toBe(400);
  expect(
    (
      await page.request.post("/api/payments/checkout", {
        headers: { origin: "https://other.example.test" },
        data: body,
      })
    ).status(),
  ).toBe(403);
  const launch = page.getByRole("button", { name: "Open test checkout" });
  await launch.click();
  const sheet = page.getByRole("dialog", { name: "Payments" });
  await expect(sheet).toContainText("No money is charged");
  await expect(
    sheet.getByRole("radio", { name: "Google Pay", exact: true }),
  ).toBeChecked();
  await sheet.getByRole("radio", { name: "PhonePe", exact: true }).check();
  await expect(
    sheet.getByRole("radio", { name: "PhonePe", exact: true }),
  ).toBeChecked();
  await sheet.getByRole("radio", { name: "Wallets", exact: true }).check();
  await expect(sheet.getByText("SlotSwap demo wallet")).toBeVisible();
  await sheet.getByRole("radio", { name: "Net banking", exact: true }).check();
  await expect(sheet.getByText(/Demo savings account/)).toBeVisible();
  await sheet.getByText("Booking offers", { exact: true }).click();
  await expect(
    sheet.getByText("No discount applies to this reservation."),
  ).toBeVisible();
  const dock = await sheet
    .getByRole("button", { name: /^Pay ₹/ })
    .boundingBox();
  expect(dock && dock.y + dock.height).toBeLessThanOrEqual(800);
  await expect(sheet.getByRole("combobox")).toHaveCount(0);
  await page.keyboard.press("Escape");
  await expect(launch).toBeFocused();
  await launch.click();
  await sheet.getByRole("radio", { name: /Card/ }).check();
  await page.getByLabel("I accept").check();
  await page.getByRole("button", { name: /^Pay ₹/ }).click();
  await expect(
    page.getByRole("heading", { name: "Booking confirmed" }),
  ).toBeVisible();
  await page.getByRole("link", { name: "Booking history" }).click();
  await page.getByRole("link", { name: "Checkout and ticket" }).click();
  await expect(
    page.getByRole("img", { name: "One-time check-in QR ticket" }),
  ).toBeVisible();
  await page.getByText("Show ticket code").click();
  const token = await page.locator("details code").innerText();
  expect(token).toMatch(/^[A-Za-z0-9_-]{43}$/);
  expect(
    await page.evaluate(
      () => document.documentElement.scrollWidth <= innerWidth,
    ),
  ).toBe(true);
  const check = await browser.newContext({ baseURL: origin });
  try {
    const manager = await login(check);
    const privatePage = await check.newPage();
    await privatePage.goto("/checkout/" + id);
    await expect(
      privatePage.getByText("This page could not be found."),
    ).toBeVisible();
    await expect(
      privatePage.getByAltText("One-time check-in QR ticket"),
    ).toHaveCount(0);
    expect((await check.request.get("/api/bookings/" + id)).status()).toBe(404);
    await db.user.update({
      where: { id: manager.id },
      data: { role: "OWNER" },
    });
    const other = await inventory();
    await db.businessMembership.create({
      data: { userId: manager.id, businessId: other.business.id },
    });
    const redeem = (businessId: string) =>
      check.request.post("/api/payments/check-in", {
        headers: { origin },
        data: { token, businessId },
      });
    expect((await redeem(other.business.id)).status()).toBe(404);
    expect((await redeem(f.business.id)).status()).toBe(404);
    await db.businessMembership.create({
      data: { userId: manager.id, businessId: f.business.id },
    });
    await db.slot.update({
      where: { id: s.id },
      data: {
        startsAt: new Date(Date.now() + 300000),
        endsAt: new Date(Date.now() + 1800000),
      },
    });
    const desk = await check.newPage();
    await desk.goto("/workspace/owner/" + f.business.id);
    await desk.getByLabel("Scanned ticket code").fill(token);
    await desk.getByRole("button", { name: "Check in ticket" }).click();
    await expect(
      desk.getByText("Checked in. Booking completed."),
    ).toBeVisible();
    expect((await redeem(f.business.id)).status()).toBe(409);
  } finally {
    await check.close();
  }
  await page.reload();
  await expect(page.getByText("completed", { exact: true })).toBeVisible();
  await expect(
    page.getByRole("img", { name: "One-time check-in QR ticket" }),
  ).toHaveCount(0);
  expect(
    (
      await request.post("/api/payments/webhook", {
        data: { status: "CHARGED" },
      })
    ).status(),
  ).toBe(401);
});

test("reopening a Juspay order navigates directly to its hosted sandbox session", async ({
  page,
}) => {
  const f = await inventory(),
    slot = await f.slot();
  await login(page.context());
  const reserve = await page.request.post("/api/bookings/reserve", {
    headers: { origin, "Idempotency-Key": randomUUID() },
    data: { slotId: slot.id },
  });
  expect(reserve.ok()).toBe(true);
  const b = await reserve.json();
  const reference = randomUUID().replaceAll("-", "").slice(0, 20);
  const checkoutUrl = "https://sandbox.juspay.in/checkout/" + reference;
  await db.$transaction([
    db.booking.update({
      where: { id: b.id },
      data: { status: "PAYMENT_PENDING" },
    }),
    db.payment.create({
      data: {
        bookingId: b.id,
        provider: "juspay-sandbox",
        reference,
        amountPaise: b.pricePaise,
        status: "PENDING",
        checkoutUrl,
      },
    }),
  ]);
  await page.route(checkoutUrl, (r) =>
    r.fulfill({
      status: 200,
      contentType: "text/plain",
      body: "Hosted session fixture",
    }),
  );
  await page.goto("/checkout/" + b.id);
  await expect(
    page.getByRole("button", { name: "Open test checkout" }),
  ).toHaveCount(0);
  await page.getByLabel("I accept").check();
  await page
    .getByRole("button", { name: "Continue to Juspay sandbox" })
    .click();
  await expect(page).toHaveURL(checkoutUrl);
});
