import fs from "node:fs";
import assert from "node:assert/strict";

const html=fs.readFileSync(new URL("../index.html",import.meta.url),"utf8");
const start=html.indexOf('<script id="timovo-live-availability-script">');
const end=html.indexOf("</script>",start);
assert.ok(start>=0&&end>start,"Passenger live availability script must exist");
const script=html.slice(start,end);

assert.match(script,/customer_find_nearby_drivers/);
assert.match(script,/p_radius_m:5000/);
assert.match(script,/const isCurrent=\(\)=>active&&sequence===refreshSequence&&currentUser\?\.id===userId&&window\.timovoAccountRole==="passenger"/);
assert.match(script,/lat!==null/);
assert.match(script,/lon!==null/);
assert.match(script,/Number\(lat\)>=-90&&Number\(lat\)<=90/);
assert.match(script,/Number\(lon\)>=-180&&Number\(lon\)<=180/);
assert.match(script,/age>=0&&age<=90000/);
assert.match(script,/clearDriverMarkers\(\)/);
assert.match(script,/refreshAgain=true/);
assert.match(script,/queueMicrotask\(\(\)=>void refresh\(\)\)/);
assert.match(script,/refreshTimer=setInterval\(\(\)=>void refresh\(\),30000\)/);
assert.match(script,/Updating availability for your selected vehicle and pickup area/);
assert.match(html,/straight-line GPS estimates, not road distances or arrival times/);
assert.match(html,/No sample drivers or fake locations are shown/);
console.log("Passenger live availability freshness, session, filter and no-fake-location checks passed.");
