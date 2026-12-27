import fs from "node:fs";
import assert from "node:assert/strict";

const html=fs.readFileSync(new URL("../index.html",import.meta.url),"utf8");
const start=html.indexOf('<div id="timovoNetworkStatus"');
const end=html.indexOf("</script>",start);
assert.ok(start>=0&&end>start,"Global network status banner must exist");
const banner=html.slice(start,end);
assert.match(banner,/role="status"/);
assert.match(banner,/aria-live="polite"/);
assert.match(banner,/window\.addEventListener\("offline"/);
assert.match(banner,/window\.addEventListener\("online"/);
assert.match(banner,/Do not assume an action succeeded/);
assert.match(banner,/wait for a confirmed status before retrying a booking or payment/);
assert.match(html,/booking_request_idempotency/);
assert.match(html,/customer_get_booking_request_status/);
assert.match(html,/Live booking and driver-offer updates connected/);
assert.match(html,/Live notifications connected while TIMOVO is open/);
console.log("Offline messaging, safe retry and realtime reconnection contracts passed.");
