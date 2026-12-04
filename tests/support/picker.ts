import { type Locator, type Page } from "@playwright/test";

export async function chooseOption(
  page: Page,
  scope: Page | Locator,
  label: string,
  option: string,
) {
  await scope
    .getByRole("combobox", { name: label, exact: true })
    .and(page.locator("button"))
    .click();
  await page.getByRole("option", { name: option, exact: true }).click();
}
