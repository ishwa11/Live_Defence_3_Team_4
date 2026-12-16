const { test, expect } = require("@playwright/test");

async function submitTicket(page, employeeId = "EMP-1001", impact = "High") {
  await page.goto("/");
  await page.getByRole("button", { name: "Create Ticket" }).first().click();
  await page.locator("#employee-id").fill(employeeId);
  await page.locator("#category").selectOption("laptop");
  await page.locator("#subject").fill("Laptop will not start");
  await page.locator("#description").fill("The laptop does not power on at the office desk.");
  await page.getByLabel(impact).check();
  await page.getByRole("button", { name: "Submit ticket" }).click();
}

test("valid ticket creates confirmation and persists after reload", async ({ page }) => {
  await submitTicket(page);
  await expect(page.getByRole("heading", { name: "Ticket submitted" })).toBeVisible();
  await expect(page.getByText(/Ticket reference: SDP-/)).toBeVisible();
  await expect(page.locator("#confirmation").getByText("Open", { exact: true })).toBeVisible();
  await page.reload();
  await page.getByRole("button", { name: "My Tickets" }).first().click();
  await expect(page.locator("#ticket-results").getByText("Laptop will not start")).toBeVisible();
});

test("v2.0.1 hotfix maps High impact to P1", async ({ page }) => {
  await submitTicket(page, "EMP-1004", "High");
  const confirmation = page.locator("#confirmation");
  await expect(confirmation.getByText("Priority", { exact: true })).toBeVisible();
  await expect(confirmation.getByText("P1", { exact: true })).toBeVisible();
});

test("v2.0.1 hotfix maps Medium impact to P2", async ({ page }) => {
  await submitTicket(page, "EMP-1005", "Medium");
  const confirmation = page.locator("#confirmation");
  await expect(confirmation.getByText("Priority", { exact: true })).toBeVisible();
  await expect(confirmation.getByText("P2", { exact: true })).toBeVisible();
});

test("v2.0.1 hotfix maps Low impact to P3", async ({ page }) => {
  await submitTicket(page, "EMP-1006", "Low");
  const confirmation = page.locator("#confirmation");
  await expect(confirmation.getByText("Priority", { exact: true })).toBeVisible();
  await expect(confirmation.getByText("P3", { exact: true })).toBeVisible();
});

test("category and reference filters and empty state work", async ({ page }) => {
  await submitTicket(page);
  await page.getByRole("button", { name: "View My Tickets" }).click();
  await page.locator("#category-filter").selectOption("network");
  await expect(page.getByText("No tickets match the selected filters")).toBeVisible();
  await page.locator("#clear-filters").click();
  await page.locator("#reference-filter").fill("NOT-A-REFERENCE");
  await expect(page.getByText("No tickets match the selected filters")).toBeVisible();
});

test("ticket lifecycle supports only forward transitions", async ({ page }) => {
  await page.goto("/");
  await page.getByRole("button", { name: "Create Ticket" }).first().click();
  await page.locator("#employee-id").fill("EMP-1002");
  await page.locator("#category").selectOption("network");
  await page.locator("#subject").fill("No network access");
  await page.locator("#description").fill("The office network is unavailable.");
  await page.getByLabel("Medium").check();
  await page.getByRole("button", { name: "Submit ticket" }).click();
  await page.getByRole("button", { name: "View My Tickets" }).click();
  await page.getByRole("button", { name: "Move to In Progress" }).click();
  await expect(page.locator("#ticket-results .status").getByText("In Progress", { exact: true })).toBeVisible();
  await page.getByRole("button", { name: "Move to Resolved" }).click();
  await expect(page.locator("#ticket-results .status").getByText("Resolved", { exact: true })).toBeVisible();
  await page.getByRole("button", { name: "Move to Closed" }).click();
  await expect(page.locator("#ticket-results .status").getByText("Closed", { exact: true })).toBeVisible();
  await expect(page.getByRole("button", { name: /Move to/ })).toHaveCount(0);
});
