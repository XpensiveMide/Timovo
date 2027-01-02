import fs from "node:fs";
import assert from "node:assert/strict";
const html=fs.readFileSync(new URL("../index.html",import.meta.url),"utf8");
const permitMigration=fs.readFileSync(new URL("../supabase/migrations/20261231270000_require_ekiti_motorcycle_riding_permit.sql",import.meta.url),"utf8");
assert.ok(permitMigration.includes("document_type in ('identity','drivers_license','ekiti_riding_permit')"));
assert.ok(permitMigration.includes("document_type = 'ekiti_riding_permit'"));
assert.ok(permitMigration.includes("if position(v_old_prod in v_definition) > 0"));
assert.ok(permitMigration.includes("if position(v_old_fixture in v_definition) > 0"));
assert.match(permitMigration,/-- The live schema may already use a different, equally valid availability/);
assert.doesNotMatch(permitMigration,/Driver availability error-message anchor changed; refusing to patch/);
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
