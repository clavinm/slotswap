import { test, expect } from "@playwright/test";
import { createElement } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import Loading from "../apps/web/src/app/loading";

test("keyboard discovery, filtering and dialog focus restoration", async ({
  page,
}) => {
  await page.goto("/");
  await page.keyboard.press("Tab");
  await expect(page.getByText("Skip to content")).toBeFocused();
  await page.keyboard.press("Enter");
  await expect(page.getByRole("main")).toBeFocused();
  await page.getByRole("link", { name: "Explore categories" }).click();
  const search = page.getByRole("searchbox", { name: "Filter categories" });
  await search.fill("hair");
  const salon = page.getByRole("button", { name: /Salons/ });
  await expect(salon).toBeVisible();
  await expect(page.getByRole("button", { name: /Sports courts/ })).toHaveCount(
    0,
  );
  await search.press("Tab");
  await expect(salon).toBeFocused();
  await page.keyboard.press("Enter");
  const dialog = page.getByRole("dialog", { name: "Salons" });
  await expect(dialog).toBeVisible();
  await page.keyboard.press("Tab");
  await expect(dialog.getByRole("button", { name: "Close" })).toBeFocused();
  await page.keyboard.press("Escape");
  await expect(dialog).toHaveCount(0);
  await expect(salon).toBeFocused();
  await search.fill("no such category");
  await page.getByRole("button", { name: "Clear search" }).click();
  await expect(search).toHaveValue("");
  await expect(
    page.getByRole("button", { name: /Sports courts/ }),
  ).toBeVisible();
});

test("theme follows system and persists user selection across routes and reload", async ({
  page,
}) => {
  await page.emulateMedia({ colorScheme: "dark" });
  await page.goto("/");
  const html = page.locator("html");
  await expect(html).toHaveClass(/dark/);
  await page.getByRole("button", { name: "Account menu" }).click();
  await page
    .getByRole("menuitem", { name: "Toggle light or dark theme" })
    .click();
  await expect(html).toHaveClass(/light/);
  await page.getByRole("button", { name: "Account menu" }).click();
  await page.getByRole("menuitem", { name: "Workspaces" }).click();
  await page.reload();
  await expect(html).toHaveClass(/light/);
  await page.getByRole("button", { name: "Account menu" }).click();
  await page
    .getByRole("menuitem", { name: "Toggle light or dark theme" })
    .click();
  await expect(html).toHaveClass(/dark/);
});

for (const width of [360, 768, 1440]) {
  test("navigation and layout at " + width + "px", async ({ page }) => {
    await page.setViewportSize({ width, height: 850 });
    await page.goto("/");
    const errors: string[] = [];
    page.on("pageerror", (e) => errors.push(e.message));
    await expect(page.getByRole("heading", { level: 1 })).toBeVisible();
    await expect
      .poll(() =>
        page
          .locator(".feature img")
          .evaluate((el) => (el as HTMLImageElement).naturalWidth),
      )
      .toBeGreaterThan(0);
    const nav = page.getByRole("navigation", {
      name: width < 701 ? "Mobile" : "Primary",
      exact: true,
    });
    const overflow = () =>
      page.evaluate(() => document.documentElement.scrollWidth > innerWidth);
    expect(await overflow()).toBe(false);
    await page.getByRole("button", { name: "Account menu" }).click();
    await page.getByRole("menuitem", { name: "Workspaces" }).click();
    await expect(page.getByRole("heading", { name: "Sign in" })).toBeVisible();
    expect(await overflow()).toBe(false);
    await nav.getByText("Explore").click();
    await expect(page).toHaveURL(/\/marketplace$/);
    expect(errors).toEqual([]);
  });
}

test("loading boundary exposes a status and skeletons", async ({ page }) => {
  // Render the route fallback with the same global styles as the production page.
  await page.goto("/");
  await page.getByRole("main").evaluate(
    (main, markup) => {
      main.outerHTML = markup;
    },
    renderToStaticMarkup(createElement(Loading)),
  );
  await expect(
    page.getByRole("status", { name: "Loading page" }),
  ).toBeVisible();
  await expect(page.locator('[data-slot="skeleton"]')).toHaveCount(2);
});

test("an unknown workspace returns 404", async ({ request }) => {
  const response = await request.get("/workspace/unlisted");
  expect(response.status()).toBe(404);
});

test("location search supports keyboard access and persists a selected street across discovery", async ({
  page,
}) => {
  await page.route("https://photon.komoot.io/api/**", (route) =>
    route.fulfill({
      json: {
        features: [
          {
            properties: {
              name: "Ocean View Road",
              city: "Udupi",
              country: "India",
              type: "street",
            },
            geometry: { coordinates: [74.74, 13.34] },
          },
        ],
      },
    }),
  );
  await page.goto("/");
  const picker = page
    .locator(".hero-search")
    .getByRole("button", { name: /Select location/ });
  await picker.focus();
  await picker.press("Enter");
  const sheet = page.getByRole("dialog", { name: "Select a location" });
  await expect(sheet).toBeVisible();
  await page.keyboard.press("Escape");
  await expect(picker).toBeFocused();
  await picker.press("Enter");
  await sheet.getByRole("searchbox").fill("Ocean View Road");
  await sheet.getByRole("button", { name: /Ocean View Road/ }).click();
  await expect(picker).toHaveText("Ocean View Road");
  await expect(page.locator("header .area-trigger")).toHaveText(
    "Ocean View Road",
  );
  await page.getByRole("button", { name: "Search deals" }).click();
  await expect(page).toHaveURL(/lat=13.34/);
  await page.goto("/marketplace");
  await expect(page.locator("header .area-trigger")).toHaveText(
    "Ocean View Road",
  );
  await page.locator("header .area-trigger").click();
  await expect(
    sheet.getByRole("heading", { name: "Recent locations" }),
  ).toBeVisible();
  await sheet.getByRole("button", { name: "Clear selected location" }).click();
  await expect(page.locator("header .area-trigger")).toHaveText(
    "Choose location",
  );
});
