import fs from "node:fs";
import assert from "node:assert/strict";

const html = fs.readFileSync("index.html", "utf8");

assert.match(html, /vehicle_type,journey_type,destination_city/);
assert.match(html, /if\(item\.status==="cancelled"\|\|item\.status==="completed"\)\{\s*const rebook=document\.createElement\("button"\)/);
assert.match(html, /rebook\.textContent="Book this route again"/);
assert.match(html, /function prefillPreviousBooking\(item\)/);
assert.match(html, /pickup\.value=String\(item\.pickup\|\|""\)/);
assert.match(html, /destination\.value=String\(item\.destination\|\|""\)/);
assert.match(html, /state\.dispatchEvent\(new Event\("change"\)\)/);
assert.match(html, /scheduled\.value=""/);
assert.match(html, /selectedPickupCoordinates=null/);
assert.match(html, /selectedDestinationCoordinates=null/);
assert.match(html, /Check the pickup town, destination, vehicle and current availability/);
assert.doesNotMatch(
  html.slice(html.indexOf("function prefillCancelledBooking"), html.indexOf("let latestPassengerBookingsLoad")),
  /bookingForm\.requestSubmit|\.submit\(\)/
);

console.log("Passenger previous-trip route recovery checks passed.");
