import { expect, test } from "@playwright/test";
import { randomUUID } from "node:crypto";
import { database } from "@slotswap/database";
import { requireTestServices } from "../packages/database/tests/local-target";
requireTestServices();
const origin = "http://127.0.0.1:3478";
const headers = { origin };
const db = database();
test.afterAll(async () => {
  await db.$disconnect();
});
test("registration, logout, password rejection, login and server-side expiration", async ({
  page,
}) => {
  const email = randomUUID() + "@example.test",
    password = randomUUID();
  await page.goto("/workspace/customer");
  await expect(page).toHaveURL(/sign-in$/);
  await page.getByText("Create a customer account").click();
  await page.getByLabel("Name", { exact: true }).fill("Fictional Customer");
  await page.getByLabel("Email", { exact: true }).fill(email);
  await page.getByLabel("Password").fill(password);
  await page
    .getByRole("button", { name: "Create account", exact: true })
    .click();
  await expect(
    page.getByRole("heading", { name: "My bookings" }),
  ).toBeVisible();
  const user = await db.user.findUniqueOrThrow({ where: { email } });
  expect(user.role).toBe("CUSTOMER");
  await page.goto("/workspace/admin");
  await expect(page).toHaveURL(/workspace\/customer$/);
  await page
    .getByRole("navigation", { name: "Account sections" })
    .getByRole("link", { name: "Profile" })
    .click();
  await page.getByRole("button", { name: "Sign out" }).click();
  await expect(page).toHaveURL(/sign-in$/);
  expect(await db.session.count({ where: { userId: user.id } })).toBe(0);
  await page.getByLabel("Email", { exact: true }).fill(email);
  await page.getByLabel("Password").fill(randomUUID());
  await page.getByRole("button", { name: "Sign in", exact: true }).click();
  await expect(page.getByRole("alert")).toBeVisible();
  await page.getByLabel("Password").fill(password);
  await page.getByRole("button", { name: "Sign in", exact: true }).click();
  await expect(page).toHaveURL(/workspace\/customer$/);
  await db.session.updateMany({
    where: { userId: user.id },
    data: { expiresAt: new Date(Date.now() - 60000) },
  });
  await page.reload();
  await expect(page).toHaveURL(/sign-in$/);
});
test("private business reads require a session, owner role and matching membership", async ({
  page,
}) => {
  const userEmail = randomUUID() + "@example.test",
    password = randomUUID();
  const biz = await db.business.findMany({
    where: { branches: { some: {} }, status: "APPROVED" },
    take: 2,
    orderBy: { id: "asc" },
  });
  expect(biz).toHaveLength(2);
  const path = (id: string) => "/api/businesses/" + id + "/workspace";
  expect((await page.request.get(path(biz[0].id))).status()).toBe(401);
  const signup = await page.request.post("/api/auth/sign-up/email", {
    headers,
    data: { email: userEmail, password, name: "Test owner" },
  });
  expect(signup.ok()).toBe(true);
  expect((await page.request.get(path(biz[0].id))).status()).toBe(403);
  const owner = await db.user.update({
    where: { email: userEmail },
    data: { role: "OWNER", memberships: { create: { businessId: biz[0].id } } },
  });
  await page.goto("/workspace/owner");
  await expect(page.getByText(biz[0].name, { exact: true })).toBeVisible();
  const allowed = await page.request.get(path(biz[0].id));
  expect(allowed.ok()).toBe(true);
  expect((await allowed.json()).branches.length).toBeGreaterThan(0);
  expect((await page.request.get(path(biz[1].id))).status()).toBe(404);
  await db.user.update({ where: { id: owner.id }, data: { role: "ADMIN" } });
  await page.goto("/workspace/admin");
  await expect(
    page.getByRole("heading", { name: "Platform overview" }),
  ).toBeVisible();
});
test("production rejects seeded accounts and disallows sign-up from a foreign origin", async ({
  request,
}) => {
  const result = await request.post("/api/auth/sign-in/email", {
    headers,
    data: {
      email: "admin@demo.slotswap.test",
      password: process.env.DEMO_PASSWORD,
    },
  });
  expect(result.status()).toBe(403);
  const denied = await request.post("/api/auth/sign-up/email", {
    headers: { origin: "https://example.test" },
    data: {
      email: randomUUID() + "@example.test",
      name: "Fixture",
      password: randomUUID(),
    },
  });
  expect(denied.status()).toBe(403);
  const health = await request.get("/api/health");
  expect(await health.json()).toEqual({ postgres: true, redis: true });
});
