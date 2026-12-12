import { test, expect } from "@playwright/test";

const baseURL = process.env.TIMOVO_PREVIEW_URL || "https://feature-live-driver-discover.timovo.pages.dev";

test.describe("TIMOVO public preview smoke checks", () => {
  test("loads the public landing page and primary journey entry points on mobile", async ({ page }) => {
    await page.setViewportSize({ width: 390, height: 844 });
    await page.goto(baseURL, { waitUntil: "domcontentloaded", timeout: 30000 });
    await expect(page).toHaveTitle(/TIMOVO/i);
    await expect(page.locator("#publicOpenTimovoAi")).toBeVisible();
    await expect(page.locator("#authHeading")).toContainText("Move with TIMOVO");

    // Public AI assistant should open and close without creating an account or booking.
    await page.locator("#publicOpenTimovoAi").click();
    await expect(page.locator("#timovoAiExperience")).toBeVisible();
    await expect(page.locator("#timovoAiTitle")).toContainText("TIMOVO AI");
    await page.locator("#closeTimovoAi").click();
    await expect(page.locator("#timovoAiExperience")).toBeHidden();

    // Driver recruitment information remains reachable from the public landing page.
    await page.locator("#driveSection > .drive-opportunities-summary").click();
    await expect(page.locator("#driverRecruitment")).toBeVisible();

    // Preview must refuse registration before any credentials are entered.
    await page.locator("#authEmailPrimary").click();
    await expect(page.locator("#authMessage")).toContainText("Development preview only");

    const widths = await page.evaluate(() => ({
      viewport: document.documentElement.clientWidth,
      document: document.documentElement.scrollWidth
    }));
    expect(widths.document).toBeLessThanOrEqual(widths.viewport + 8);
  });
});
