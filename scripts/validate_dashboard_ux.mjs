import fs from "node:fs";
import vm from "node:vm";

const html = fs.readFileSync("index.html", "utf8");
const scriptMatches = [...html.matchAll(/<script\b[^>]*id=["']timovo-simple-dashboard-navigation["'][^>]*>([\s\S]*?)<\/script>/gi)];
if (scriptMatches.length !== 1) throw new Error("Expected exactly one compact dashboard navigation script");
new vm.Script(scriptMatches[0][1], { filename: "timovo-simple-dashboard-navigation.js" });

for (const id of ["passengerQuickBook", "passengerQuickBookings", "driverDashboard", "adminDashboard", "driverOpenBookings", "driverActiveTrips", "driverCompletedTrips"]) {
  if (!html.includes('id="' + id + '"')) throw new Error("Missing required dashboard element: " + id);
}
for (const label of ["Overview", "Trips", "Drivers", "Passengers", "Safety", "Documents", "More tools"]) {
  if (!html.includes(label)) throw new Error("Missing concise admin navigation label: " + label);
}
for (const label of ["Book a ride", "My bookings", "Notifications", "Safety & support", "Earn with TIMOVO", "Communication settings", "Privacy & account controls"]) {
  if (!html.includes("<strong>" + label + "</strong>")) throw new Error("Missing passenger quick action: " + label);
}
if (!html.includes('<details class="timovo-account-settings">') || !html.includes("<summary>Account settings</summary>")) {
  throw new Error("Passenger account settings must be grouped below core ride actions.");
}
if (!html.includes("#accountSettingsHub .timovo-account-settings-grid{grid-template-columns:1fr}")) {
  throw new Error("Passenger account settings must stack on narrow mobile screens.");
}
if (!html.includes("outline:3px solid #c79a45")) {
  throw new Error("Dashboard disclosure controls need visible keyboard focus.");
}
if (/timovo-account-tile:nth-child\\(6\\)[\\s\\S]{0,120}display:none/i.test(html)) {
  throw new Error("Passenger communication/privacy controls must not be hidden by position.");
}
for (const id of ["driverAvailability", "driverOpenBookings", "driverActiveTrips", "driverCompletedTrips"]) {
  if (!html.includes('id="' + id + '"')) throw new Error("Missing driver quick-action destination: " + id);
}
if (!html.includes('moreTools.appendChild(button)')) throw new Error("Admin secondary tools are not grouped under More tools.");
if (!html.includes("#accountSettingsHub #passengerQuickBook{")) throw new Error("Passenger booking must be the primary dashboard action.");
if (!html.includes('id="timovo-simple-dashboards"')) throw new Error("Missing compact dashboard styles");
if (!html.includes('id="timovo-simple-dashboard-navigation"')) throw new Error("Missing quick dashboard navigation");
console.log("TIMOVO dashboard UX checks passed; no database or production files changed.");
