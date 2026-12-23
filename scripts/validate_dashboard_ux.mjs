import fs from "node:fs";
import vm from "node:vm";

const html = fs.readFileSync("index.html", "utf8");
function requireMatch(pattern, message) {
  if (!pattern.test(html)) throw new Error(message);
}
function requireText(value, message = "Missing expected dashboard content: " + value) {
  if (!html.includes(value)) throw new Error(message);
}

// Validate the progressive-disclosure script that is actually shipped by TIMOVO.
const scripts = [...html.matchAll(/<script\\b[^>]*id=["']timovo-all-role-progressive-disclosure["'][^>]*>([\\s\\S]*?)<\\/script>/gi)];
if (scripts.length !== 1) throw new Error("Expected exactly one role-based progressive-disclosure script");
new vm.Script(scripts[0][1], { filename: "timovo-all-role-progressive-disclosure.js" });

for (const id of [
  "accountSettingsHub", "roleDashboardWorkspace", "passengerQuickBook",
  "passengerQuickBookings", "passengerBookingsPanel", "driverDashboard",
  "driverAvailability", "driverOpenBookings", "driverActiveTrips",
  "driverCompletedTrips", "adminDashboard", "ctControlTowerNav"
]) requireText('id="' + id + '"', "Missing dashboard destination: " + id);

// Quick Access stays collapsed until the user deliberately opens it.
requireMatch(/<details class="timovo-quick-access">\\s*<summary/, "Quick Access must be a disclosure control");
if (/<details class="timovo-quick-access"[^>]*\\bopen(?:\\s|>)/i.test(html)) {
  throw new Error("Quick Access must be collapsed by default");
}
requireText("openPassengerBooking()", "Passenger primary booking action is missing");
requireText("Saved Places", "Passenger Saved Places entry is missing");

// Passenger benefits and fare transparency remain part of the role workspace.
for (const value of [
  "THE TIMOVO PASSENGER PROMISE", "Fair, clear fares", "Verified journeys",
  "Travel with confidence", "Help when it matters", "promotions will never reduce a driver"
]) requireText(value);

// Driver and admin secondary tools are progressively disclosed, not removed.
for (const value of [
  "wrapDriverTools", "timovo-driver-disclosure", "Driver profile & onboarding",
  "Performance & weekly goals", "Completed trips & history", "Driver AI co-pilot",
  "enhanceAdminNavigation", "ctControlTowerNav", "data-target-id", "More tools"
]) requireText(value);

// Journey details and optional actions use native disclosure controls.
for (const value of [
  "wrapPassengerBooking", "timovo-booking-disclosure",
  "Your journey details", "Schedule this journey", "Check fare & nearby drivers",
  "Before you travel"
]) requireText(value);

// Compact mobile presentation and keyboard focus are explicitly styled.
requireMatch(/@media\\(max-width:\\s*560px\\)/, "Missing compact mobile dashboard rules");
requireMatch(/:focus-visible/, "Dashboard controls need visible keyboard focus");
requireText('id="timovo-premium-design-system-v1"', "Missing unified TIMOVO design system");

console.log("TIMOVO current dashboard UX checks passed.");
