import fs from "node:fs";
import assert from "node:assert/strict";

const html=fs.readFileSync("index.html","utf8");
assert.match(html,/id="savedPlacesPanel"/);
assert.match(html,/settingsIds=\["profilePanel","privacyControlsPanel","communicationSettingsPanel","savedPlacesPanel"\]/);
assert.match(html,/id="savedPlaceForm"/);
assert.match(html,/openAccountSection\('savedPlacesPanel'\)/);
assert.match(html,/async function loadSavedPlaces\(/);
assert.match(html,/async function saveSavedPlace\(/);
assert.match(html,/async function deleteSavedPlace\(/);
assert.match(html,/function applySavedPlace\(/);
assert.match(html,/from\("passenger_saved_places"\)/);
assert.match(html,/window\.timovoAccountRole!=="passenger"/);
assert.match(html,/Review the booking details before requesting a ride/);
assert.doesNotMatch(html,/More features are on the way/);
console.log("Passenger saved places integration contract passed.");
