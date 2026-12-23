import fs from "node:fs";
import assert from "node:assert/strict";

const html = fs.readFileSync("index.html", "utf8");
const panel = html.match(/<section id="savedPlacesPanel"[\s\S]*?<\/section>/)?.[0] || "";
assert.ok(panel, "Saved places panel must exist");
for (const id of ["savedPlaceForm","savedPlaceLabel","savedPlaceAddress","savedPlaceState","savedPlaceCity","savedPlacesStatus","savedPlacesList"]) {
  assert.ok(panel.includes(`id="${id}"`), `Missing saved-place control: ${id}`);
}
assert.match(html,/openAccountSection\('savedPlacesPanel'\)/);
assert.match(html,/const settingsIds=\["profilePanel","privacyControlsPanel","communicationSettingsPanel","savedPlacesPanel"\]/);
assert.match(html,/if\(id==="savedPlacesPanel"\)void loadSavedPlaces\(\)/);
assert.match(html,/async function loadSavedPlaces\(/);
assert.match(html,/async function saveSavedPlace\(/);
assert.match(html,/async function deleteSavedPlace\(/);
assert.match(html,/function editSavedPlace\(/,"Passengers must be able to edit saved places");
assert.match(html,/function cancelSavedPlaceEdit\(/,"Passengers must be able to cancel saved-place editing");
assert.match(html,/textContent="Update place"/,"Edit mode must be clearly indicated");
assert.match(html,/\.update\(place\)\.eq\("id",editingId\)\.eq\("user_id",userId\)/,"Saved-place updates must be scoped to the owner and exact place");
assert.match(html,/management\.append\(edit,remove\)/,"Each saved place must expose edit and remove actions");
assert.match(html,/function applySavedPlace\(/);
assert.match(html,/from\("passenger_saved_places"\)/);
assert.match(html,/\.eq\("user_id",userId\)/);
assert.match(html,/window\.timovoAccountRole!=="passenger"/);
assert.match(html,/savedPlacesRequest/);
const apply = html.match(/function applySavedPlace\([\s\S]*?\n\}/)?.[0] || "";
assert.ok(apply, "Saved place application handler must exist");
assert.doesNotMatch(apply,/requestSubmit\(|\.submit\(/,"Applying a saved place must never submit a booking automatically");
assert.match(apply,/Review the booking details before requesting a ride/);
assert.doesNotMatch(html,/Payments · Saved places ·/,"Saved places should not be listed as an unavailable future feature");
console.log("Passenger saved places UI and account-isolation contract passed.");
