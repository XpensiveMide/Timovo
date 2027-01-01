import fs from "node:fs";
import assert from "node:assert/strict";
const html=fs.readFileSync(new URL("../index.html",import.meta.url),"utf8");
const start=html.indexOf('supplyTitle.textContent = "Driver supply & operating coverage"');
const end=html.indexOf('if (!drivers.length)',start);
assert.ok(start>0 && end>start,"driver supply panel must be rendered inside the admin driver dashboard");
const panel=html.slice(start,end);
for(const term of [
 'readinessByDriver.get(driver.id)',
 'r.application && r.identity && r.licence && r.ridingPermit && r.vehicle && r.arrangement',
 'r.location && !r.vehicleArrangementConflict',
 '["Applicants", drivers.length]',
 '["Approved", drivers.filter',
 '["Pending review", drivers.filter',
 '["Ready for dispatch", readyDrivers.length]',
 '["Online now", drivers.filter',
 'nationalLocations || []',
 'location.is_active',
 'localReady + " ready · " + localApplicants.length',
 'Do not activate rides or parcel dispatch solely because a town appears'
]) assert.ok(panel.includes(term),"missing driver supply requirement: "+term);
console.log("TIMOVO driver supply and city coverage regression checks passed.");
