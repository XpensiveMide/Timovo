import { test, expect } from "@playwright/test";

const baseURL = process.env.TIMOVO_BASE_URL || "http://127.0.0.1:4173";

test.describe("TIMOVO public mobile smoke checks", () => {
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

    // Confirm the account entry point is present without attempting signup or contacting Auth.
    await expect(page.locator("#authEmailPrimary")).toBeVisible();

    const widths = await page.evaluate(() => ({
      viewport: document.documentElement.clientWidth,
      document: document.documentElement.scrollWidth
    }));
    expect(widths.document).toBeLessThanOrEqual(widths.viewport + 8);
  });
});


test("loads the limited trip-share viewer and rejects an unknown token", async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 844 });
  await page.route("https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2", route =>
    route.fulfill({
      contentType: "application/javascript",
      body: "window.supabase={createClient:()=>({rpc:async()=>({data:[],error:null})})};"
    })
  );
  await page.goto(baseURL + "/trip-share.html?token=" + "a".repeat(64), {
    waitUntil: "domcontentloaded", timeout: 30000
  });
  await expect(page).toHaveTitle(/TIMOVO.*Shared trip/i);
  await expect(page.locator("#message")).toContainText(/invalid|expired|revoked/i);
  await expect(page.locator("#trip")).toBeHidden();
});
