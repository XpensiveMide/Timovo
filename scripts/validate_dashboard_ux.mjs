import fs from "node:fs";
import vm from "node:vm";
import assert from "node:assert/strict";

const html = fs.readFileSync("index.html", "utf8");
const matches = [...html.matchAll(/<script\\b[^>]*id=["']timovo-role-primary-navigation-script["'][^>]*>([\\s\\S]*?)<\\/script>/gi)];
assert.equal(matches.length, 1, "Expected exactly one role-aware primary navigation script");
new vm.Script(matches[0][1], { filename: "timovo-role-primary-navigation.js" });

const navStyle = html.match(/<style\\b[^>]*id=["']timovo-role-primary-navigation-v1["'][^>]*>([\\s\\S]*?)<\\/style>/i);
const moreStyle = html.match(/<style\\b[^>]*id=["']timovo-role-navigation-more-v1["'][^>]*>([\\s\\S]*?)<\\/style>/i);
assert.ok(navStyle, "Missing compact role-aware navigation styles");
assert.ok(moreStyle, "Missing accessible More-menu styles");
assert.match(navStyle[1], /#timovoPrimaryNav\\.is-visible\\{display:grid\\}/);
assert.match(moreStyle[1], /\\.tm-nav-more-menu\\[hidden\\]\\{display:none\\}/);

for (const id of ["passengerQuickBook", "passengerQuickBookings", "driverDashboard", "adminDashboard", "driverOpenBookings", "driverActiveTrips", "driverCompletedTrips"]) {
  assert.ok(html.includes('id="' + id + '"'), "Missing required workspace element: " + id);
}
for (const label of ["Overview", "Trips", "Drivers", "Passengers", "Safety", "Documents", "Book a ride", "My bookings", "Notifications", "Safety & support", "Earn with TIMOVO", "Communication settings", "Privacy & account controls"]) {
  assert.ok(html.includes(label), "Missing workspace destination or action: " + label);
}

for (const role of ["passenger", "driver", "admin"]) {
  assert.ok(matches[0][1].includes(role + ":{"), "Missing " + role + " navigation configuration");
}
assert.match(matches[0][1], /if\\(config\\.more\\?\\.length\\)/, "Every role with secondary destinations must receive a More menu");
assert.match(matches[0][1], /config\\.more\\.forEach/);
assert.match(matches[0][1], /Escape/);
assert.match(matches[0][1], /document\\.addEventListener\\("click"/);

for (const id of ["publicSignIn", "publicBookRide", "publicApplyDriver"]) {
  assert.ok(html.includes('id="' + id + '"'), "Missing public entry action: " + id);
}
assert.ok(html.includes('id="publicApplyDriver">Apply as a driver</button>'), "Public driver action must clearly say Apply as a driver.");
const publicEntryStyle = html.match(/<style id="timovo-three-action-public-home">([\\s\\S]*?)<\\/style>/);
assert.ok(publicEntryStyle, "Missing focused three-action public entry layout");
for (const selector of ["#publicSmartBookingPanel", "#driveSection", ".timovo-promise-strip", ".timovo-public-actions>p"]) {
  assert.ok(publicEntryStyle[1].includes(selector), "Public homepage must keep this secondary section hidden: " + selector);
}
assert.ok(html.includes('sessionStorage.setItem("timovo_driver_application_intent","1")'), "Public driver CTA must preserve application intent through signup.");
assert.ok(html.includes('resumeDriverApplication=role==="passenger"&&sessionStorage.getItem("timovo_driver_application_intent")==="1"'), "Driver application intent must resume after passenger account creation.");
assert.ok(html.includes('<details class="timovo-quick-access">'), "Quick Access must remain collapsed by default.");
console.log("TIMOVO role-aware navigation and public-entry UX checks passed.");
