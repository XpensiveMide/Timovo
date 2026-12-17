import fs from "node:fs";
import vm from "node:vm";

const html = fs.readFileSync("index.html", "utf8");

const styleBlocks = [...html.matchAll(/<style\\b[^>]*>([\\s\\S]*?)<\\/style>/gi)].map((match) => match[1]);
if (styleBlocks.length === 0) throw new Error("No stylesheet blocks found.");
for (const [index, css] of styleBlocks.entries()) {
  const openingComments = (css.match(/\\/\\*/g) || []).length;
  const closingComments = (css.match(/\\*\\//g) || []).length;
  if (openingComments !== closingComments) {
    throw new Error("Unbalanced CSS comments in style block " + (index + 1));
  }
}
for (const damagedCss of ["minmax(0, 243, 106", "readable on phones{font-size", "compact{display:none}"]) {
  if (html.includes(damagedCss)) throw new Error("Damaged dashboard CSS remains: " + damagedCss);
}
const scriptMatches = [...html.matchAll(/<script\b[^>]*id=["']timovo-simple-dashboard-navigation["'][^>]*>([\s\S]*?)<\/script>/gi)];
if (scriptMatches.length !== 1) throw new Error("Expected exactly one compact dashboard navigation script");
new vm.Script(scriptMatches[0][1], { filename: "timovo-simple-dashboard-navigation.js" });

for (const id of ["passengerBookingsPanel", "notificationPanel", "safetySupportPanel", "driverDashboard", "adminDashboard", "driverOpenBookings", "driverActiveTrips", "driverCompletedTrips"]) {
  if (!html.includes('id="' + id + '"')) throw new Error("Missing required dashboard element: " + id);
}
for (const label of ["Overview", "Trips", "Drivers", "Passengers", "Safety", "Documents", "More tools"]) {
  if (!html.includes('["' + label + '"') && !(label === "More tools" && html.includes('summary.textContent="More tools"'))) {
    throw new Error("Missing concise dashboard navigation label: " + label);
  }
}
for (const label of ["Book a ride", "My bookings", "Notifications", "Safety & support"]) {
  if (!html.includes('["' + label + '"')) throw new Error("Missing passenger primary action: " + label);
}
for (const label of ["Availability", "Trip requests", "Active trips", "Completed trips"]) {
  if (!html.includes('["' + label + '"')) throw new Error("Missing driver primary action: " + label);
}
if (!html.includes('className="timovo-role-more-tools"') || !html.includes('className="timovo-role-more-grid"')) {
  throw new Error("Secondary dashboard actions must be grouped in a collapsed More tools section.");
}
for (const obsolete of ["ctControlTowerNav", "ct-menu-toggle", "ct-more-tools", "timovo-account-coming", "driver-visual-banner", "driver-photo-sticker", "driver-visual-copy", "Apply to become a TIMOVO driver"]) {
  if (html.includes(obsolete)) throw new Error("Obsolete hidden or duplicated content remains: " + obsolete);
}
if (!html.includes("async function loadAdminPassengerSupport()")) throw new Error("Admin passenger activity loader is missing.");
if (!html.includes("async function loadDriverDashboard()")) throw new Error("Driver dashboard loader is missing.");
if (!html.includes("function openPublicBooking()")) throw new Error("Public booking entry point is missing.");
for (const id of ["publicBookRide", "publicSmartBookingPanel", "driveSection"]) {
  if (!html.includes('id="' + id + '"')) throw new Error("Missing public landing action: " + id);
}
if (html.includes('["Earn with TIMOVO"') || html.includes('["Communication settings"') || html.includes('["Privacy & account controls"')) {
  throw new Error("Passenger secondary actions duplicate the dedicated recruitment or account settings controls.");
}
if (!html.includes('["Book a ride","Choose a service and enter your journey","booking"]')) throw new Error("Passenger booking must remain the primary dashboard action.");
if (!html.includes("function renderTimovoRoleQuickAccess(role)")) throw new Error("Role-aware quick access renderer is missing.");
console.log("TIMOVO dashboard cleanup checks passed; core actions remain available and secondary tools are collapsed.");
