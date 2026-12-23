import fs from "node:fs";
import vm from "node:vm";

const html = fs.readFileSync("index.html", "utf8");
function requireText(value, message = "Missing expected dashboard content: " + value) {
  if (!html.includes(value)) throw new Error(message);
}

// Extract and syntax-check the exact progressive-disclosure script shipped by TIMOVO.
const openTag = '<script id="timovo-all-role-progressive-disclosure">';
const start = html.indexOf(openTag);
if (start < 0) throw new Error("Missing role-based progressive-disclosure script");
const bodyStart = start + openTag.length;
const end = html.indexOf("</script>", bodyStart);
if (end < 0) throw new Error("Progressive-disclosure script is not closed");
if (html.indexOf(openTag, bodyStart) >= 0) throw new Error("Duplicate progressive-disclosure script");
new vm.Script(html.slice(bodyStart, end), { filename: "timovo-all-role-progressive-disclosure.js" });

for (const id of [
  "accountSettingsHub", "roleDashboardWorkspace", "passengerQuickBook",
  "passengerQuickBookings", "passengerBookingsPanel", "driverDashboard",
  "driverAvailability", "driverOpenBookings", "driverActiveTrips",
  "driverCompletedTrips", "adminDashboard", "ctControlTowerNav"
]) requireText('id="' + id + '"', "Missing dashboard destination: " + id);

// Quick Access stays collapsed until the user deliberately opens it.
requireText('<details class="timovo-quick-access">', "Quick Access must be a disclosure control");
const quickAccessStart = html.indexOf('<details class="timovo-quick-access">');
const quickAccessSummary = html.indexOf("<summary", quickAccessStart);
const quickAccessBody = html.indexOf(">", quickAccessSummary);
if (html.slice(quickAccessStart, quickAccessBody).includes(" open")) {
  throw new Error("Quick Access must be collapsed by default");
}
requireText("openPassengerBooking", "Passenger primary booking action is missing");
requireText("Saved places", "Passenger Saved Places entry is missing");

// Passenger benefits and fare transparency remain part of the role workspace.
for (const value of [
  "THE TIMOVO PASSENGER PROMISE", "Fair, clear fares", "Verified journeys",
  "Travel with confidence", "Help when it matters", "promotions will never reduce a driver"
]) requireText(value);

// Driver and admin secondary tools are progressively disclosed, not removed.
for (const value of [
  "wrapDriverTools", "timovo-driver-disclosure", "Driver profile & onboarding",
  "Performance & weekly goals", "Completed trips & history", "Driver AI co-pilot",
  "enhanceAdminNavigation", "ctControlTowerNav", "data-target-id", "AI Operations", "Support Inbox"
]) requireText(value);

// Journey details and optional actions use native disclosure controls.
for (const value of [
  "wrapPassengerBooking", "timovo-booking-disclosure",
  "Your journey details", "Schedule this journey", "Check fare & nearby drivers",
  "Before you travel"
]) requireText(value);

// Compact mobile presentation and keyboard focus are explicitly styled.
requireText("@media(max-width:560px)", "Missing compact mobile dashboard rules");
requireText(":focus-visible", "Dashboard controls need visible keyboard focus");
requireText('id="timovo-premium-design-system-v1"', "Missing unified TIMOVO design system");

console.log("TIMOVO current dashboard UX checks passed.");
