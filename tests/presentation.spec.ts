import { chooseOption } from "./support/picker";
import { test, expect, type Page } from "@playwright/test";
import { database } from "@slotswap/database";
import { inventory } from "../packages/domain/tests/fixture";
import { login } from "./support/login";

async function fits(page: Page) {
  expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBe(
    page.viewportSize()!.width,
  );
}

for (const width of [320, 768, 1440]) {
  for (const theme of ["light", "dark"] as const) {
    test(`discovery, payment and owner operations at ${width}px in ${theme} mode`, async ({
      page,
    }) => {
      await page.setViewportSize({ width, height: 850 });
      await page.emulateMedia({
        colorScheme: theme,
        reducedMotion: theme === "dark" ? "reduce" : "no-preference",
      });
      const [business, user] = await Promise.all([
        inventory(),
        login(page.context()),
      ]);
      await database().user.update({
        where: { id: user.id },
        data: { role: "OWNER" },
      });
      await database().businessMembership.create({
        data: { userId: user.id, businessId: business.business.id },
      });
      const slot = await business.slot();
      await page.goto("/");
      await expect(page.locator("html")).toHaveClass(new RegExp(theme));
      await fits(page);
      const nav = page.getByRole("navigation", {
        name: width < 701 ? "Mobile" : "Primary",
        exact: true,
      });
      await nav.getByRole("link", { name: "Explore" }).click();
      await expect(
        page.getByRole("heading", { name: "Explore appointments" }),
      ).toBeVisible();
      const skip = page.getByRole("link", { name: "Skip to content" });
      await skip.focus();
      await skip.press("Enter");
      await expect(page.getByRole("main")).toBeFocused();
      const search = page.getByRole("combobox", {
        name: "Search appointments",
      });
      await search.fill(business.business.name);
      await search.press("Enter");
      const card = page.locator('[data-slot-id="' + slot.id + '"]');
      await expect(card).toBeVisible();
      const viewSlot = card.getByRole("link", { name: /View slot/ });
      await expect(viewSlot).toHaveCSS("text-decoration-line", "none");
      await viewSlot.focus();
      await expect(viewSlot).toHaveCSS("outline-style", "solid");
      await fits(page);
      await viewSlot.click();
      await fits(page);
      await page
        .getByRole("button", { name: "Reserve this appointment" })
        .click();
      await expect(page).toHaveURL(/checkout\/[0-9a-f-]+$/);
      await page.getByRole("link", { name: "Booking history" }).click();
      const ticket = page.getByRole("link", { name: "Continue payment" });
      await expect(ticket).toBeInViewport({ ratio: 1 });
      await fits(page);
      await expect(ticket).toHaveCSS("text-decoration-line", "none");
      await ticket.click();
      const steps = page.getByRole("list", { name: "Booking progress" });
      await expect(steps.locator('[aria-current="step"]')).toContainText(
        "Payment",
      );
      await fits(page);
      const launch = page.getByRole("button", { name: "Open test checkout" });
      await launch.focus();
      await page.keyboard.press("Enter");
      const sheet = page.getByRole("dialog", { name: "Payments" });
      await expect(sheet).toBeVisible();
      await expect(sheet).toHaveCSS("color-scheme", theme);
      await expect(
        sheet.getByRole("radio", { name: "Google Pay", exact: true }),
      ).toBeChecked();
      await page.keyboard.press("Escape");
      await expect(launch).toBeFocused();
      await launch.press("Enter");
      await sheet.getByRole("radio", { name: "Wallets", exact: true }).check();
      await expect(sheet.getByText("SlotSwap demo wallet")).toBeVisible();
      await sheet.getByLabel("I accept").check();
      const pay = sheet.getByRole("button", { name: /^Pay ₹/ });
      await expect(pay).toBeInViewport({ ratio: 1 });
      await fits(page);
      await pay.click();
      await expect(
        page.getByRole("heading", { name: "Booking confirmed" }),
      ).toBeVisible();
      await expect(steps.locator('[aria-current="step"]')).toContainText(
        "Ticket",
      );
      await expect(page.locator(".confirmation-mark svg")).toHaveCSS(
        "animation-name",
        theme === "dark" ? "none" : "confirm-stroke",
      );
      await fits(page);
      await page.getByRole("button", { name: "Account menu" }).click();
      await page.getByRole("menuitem", { name: "Workspaces" }).click();
      await page
        .getByRole("link", { name: new RegExp(business.business.name) })
        .click();
      const report = page.locator("#revenue");
      await chooseOption(page, report, "Measure", "Occupancy (%)");
      await expect(report.locator(".recharts-surface").first()).toBeVisible();
      const axisLabel = report
        .getByRole("application")
        .getByText("100%", { exact: true });
      await expect(axisLabel).toBeVisible();
      await report.getByText("Daily commission statement").click();
      await expect(
        report.getByRole("columnheader", { name: "Earnings" }),
      ).toBeVisible();
      await fits(page);
      const calendar = page.locator("#inventory");
      const day = new Intl.DateTimeFormat("en-CA", {
        timeZone: "Asia/Kolkata",
        year: "numeric",
        month: "2-digit",
        day: "2-digit",
      }).format(slot.startsAt);
      await calendar.getByLabel("Calendar date").fill(day);
      await chooseOption(page, calendar, "Calendar view", "Seven days");
      await calendar.getByRole("button", { name: "View day" }).click();
      await calendar.getByText("Booking details").click();
      await expect(calendar).toContainText(user.name);
      await fits(page);
    });
  }
}
