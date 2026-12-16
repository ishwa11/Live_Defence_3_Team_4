const { test, expect } = require("@playwright/test");

test.beforeEach(async ({ page }) => {
  await page.goto("/");
});

test("home loads with navigation and local statistics", async ({ page }) => {
  await expect(page).toHaveTitle(/ServiceDesk Pro/);
  await expect(page.getByRole("heading", { name: "Welcome to ServiceDesk Pro" })).toBeVisible();
  await expect(page.getByText("v1.0.0")).toBeVisible();
  await expect(page.getByRole("heading", { name: "Ticket statistics" })).toBeVisible();
});

test("catalogue loads six categories and navigation works", async ({ page }) => {
  await expect(page.locator("#home-catalogue .category-card")).toHaveCount(6);
  await page.getByRole("button", { name: "Service Catalogue" }).click();
  await expect(page.getByRole("heading", { name: "Service catalogue" })).toBeVisible();
  await expect(page.locator("#catalogue-list .category-card")).toHaveCount(6);
});

test("page and assets respond successfully without unexpected page errors", async ({ page }) => {
  const exceptions = [];
  page.on("pageerror", (error) => exceptions.push(error.message));
  const response = await page.goto("/");
  expect(response.status()).toBe(200);
  const stylesheet = await page.request.get("/css/style.css");
  expect(stylesheet.status()).toBe(200);
  expect(exceptions).toEqual([]);
});

test("deployed v1.0.0 release serves a working ticket form", async ({ page }) => {
  const response = await page.goto("/");
  expect(response.status()).toBe(200);
  await expect(page.getByText("v1.0.0")).toBeVisible();
  await page.getByRole("button", { name: "Create Ticket" }).first().click();
  await page.locator("#employee-id").fill("EMP-1003");
  await page.locator("#category").selectOption("email");
  await page.locator("#subject").fill("Mailbox access help");
  await page.locator("#description").fill("The demo mailbox cannot be opened.");
  await page.getByLabel("Low").check();
  await page.getByRole("button", { name: "Submit ticket" }).click();
  await expect(page.getByRole("heading", { name: "Ticket submitted" })).toBeVisible();
});
