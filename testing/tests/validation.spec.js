const { test, expect } = require("@playwright/test");

test("invalid form input shows accessible errors", async ({ page }) => {
  await page.goto("/");
  await page.getByRole("button", { name: "Create Ticket" }).first().click();
  await page.getByRole("button", { name: "Submit ticket" }).click();
  await expect(page.getByText("Enter a valid employee ID")).toBeVisible();
  await expect(page.getByText("Select a supported category")).toBeVisible();
  await expect(page.getByText("Enter a subject")).toBeVisible();
  await expect(page.getByText("Enter a description")).toBeVisible();
  await expect(page.getByText("Select Low, Medium or High impact")).toBeVisible();
});
