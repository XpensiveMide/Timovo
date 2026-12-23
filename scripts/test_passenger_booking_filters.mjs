import fs from "node:fs";
import assert from "node:assert/strict";

const html=fs.readFileSync("index.html","utf8");
const start=html.indexOf('const filterBar=document.createElement("div")');
const end=html.indexOf("\n for(const item of data){",start);
assert.ok(start>=0&&end>start,"Passenger booking filters must be created before booking cards");
const filter=html.slice(start,end);
assert.match(filter,/id="passengerBookingFilters"/);
assert.match(filter,/setAttribute\("role","group"\)/);
for(const [label,key] of [["All","all"],["Waiting","pending"],["Active","active"],["Completed","completed"],["Cancelled","cancelled"]]){
 assert.ok(filter.includes(`label:"${label}",key:"${key}"`),`Missing ${label} booking filter`);
}
assert.match(filter,/\["accepted","arrived","in_progress"\]\.includes\(status\)/,"Active filter must include all active trip states");
assert.match(filter,/card\.hidden=!visible/,"Filtering must hide nonmatching bookings without deleting them");
assert.match(filter,/if\(!isBookingActionCurrent\(\)\)return/,"Filter changes must remain scoped to the current passenger session");
assert.match(filter,/aria-pressed/,"Filter selection must be exposed accessibly");
assert.match(filter,/applyBookingFilter\("all"\)/,"All bookings must be shown by default");
assert.match(filter,/button\.addEventListener\("click",\(\)=>applyBookingFilter\(filter\.key\)\)/,"Each filter must respond to a direct user selection");
const countStart=html.indexOf("// Show live counts so passengers can see which booking groups need attention.");
const countEnd=html.indexOf("// Fetch the latest trip locations",countStart);
assert.ok(countStart>=0&&countEnd>countStart,"Booking counts must be calculated after booking cards render");
const counts=html.slice(countStart,countEnd);
assert.match(counts,/all:bookingCards\.length/,"All count must include every booking");
for(const key of ["pending","active","completed","cancelled"]) assert.ok(counts.includes(key+":"),`Missing ${key} booking count`);
assert.match(counts,/button\.textContent=filter\.label\+" \("\+bookingCounts\[filter\.key\]\+"\)"/,"Filter labels must display live counts");
console.log("Passenger booking history filters and session isolation contract passed.");
