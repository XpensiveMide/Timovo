import fs from "node:fs";
import vm from "node:vm";

const html = fs.readFileSync("index.html", "utf8");
const scriptMatches = [...html.matchAll(/<script\\b[^>]*id=["']timovo-simple-dashboard-navigation["'][^>]*>([\\s\\S]*?)<\\/script>/gi)];
if (scriptMatches.length !== 1) throw new Error("Expected exactly one compact dashboard navigation script");
new vm.Script(scriptMatches[0][1], { filename: "timovo-simple-dashboard-navigation.js" });

for (const id of ["passengerQuickBook", "passengerQuickBookings", "driverDashboard", "adminDashboard", "driverOpenBookings", "driverActiveTrips", "driverCompletedTrips"]) {
  if (!html.includes('id="' + id + '"')) throw new Error("Missing required dashboard element: " + id);
}
for (const label of ["Overview", "Trips", "Drivers", "Passengers", "Safety", "Documents", "More tools"]) {
  if (!html.includes(label)) throw new Error("Missing concise admin navigation label: " + label);
}
if (!html.includes('id="timovo-simple-dashboards"')) throw new Error("Missing compact dashboard styles");
if (!html.includes('id="timovo-simple-dashboard-navigation"')) throw new Error("Missing quick dashboard navigation");
console.log("TIMOVO dashboard UX checks passed; no database or production files changed.");
