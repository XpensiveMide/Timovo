import fs from "node:fs";
import assert from "node:assert/strict";

const html=fs.readFileSync(new URL("../index.html",import.meta.url),"utf8");
const panel=html.match(/<section id="communicationSettingsPanel"[\\s\\S]*?<\\/section>/)?.[0]||"";
assert.ok(panel,"Passenger communication settings panel must exist");
for(const id of ["marketingEmail","marketingSms","marketingPush","saveCommunicationPreferences","communicationPreferencesMessage"]){
 assert.ok(panel.includes('id="'+id+'"'),"Missing communication preference control: "+id);
}
assert.match(panel,/All options start off/);
assert.match(panel,/Essential service and security notices are managed separately/);
const loadStart=html.indexOf("async function loadCommunicationPreferences(){");
const loadEnd=html.indexOf("async function downloadMyData(){",loadStart);
assert.ok(loadStart>=0&&loadEnd>loadStart,"Communication preference loader must exist");
const load=html.slice(loadStart,loadEnd);
assert.match(load,/select\\("marketing_email,marketing_sms,marketing_push"\\)/);
assert.match(load,/\\.eq\\("user_id",preferenceUserId\\)/);
assert.match(load,/marketingEmail/);
assert.match(load,/marketingSms/);
assert.match(load,/marketingPush/);
assert.match(load,/All are off unless you selected them/);
const saveStart=html.indexOf("async function saveCommunicationPreferences(){");
const saveEnd=html.indexOf("async function timovoPrepareProfilePhoto",saveStart);
assert.ok(saveStart>=0&&saveEnd>saveStart,"Communication preference save handler must exist");
const save=html.slice(saveStart,saveEnd);
assert.match(save,/IS_DEPLOY_PREVIEW/);
assert.match(save,/db\\.auth\\.getUser\\(\\)/);
assert.match(save,/authResult\\.data\\?\\.user\\?\\.id!==preferenceUserId/);
assert.match(save,/db\\.rpc\\("timovo_save_communication_preferences"/);
assert.match(save,/p_marketing_email:preferences\\.marketing_email/);
assert.match(save,/p_marketing_sms:preferences\\.marketing_sms/);
assert.match(save,/p_marketing_push:preferences\\.marketing_push/);
assert.match(save,/marketing consent has been withdrawn/);
assert.match(save,/promotional channel choices and consent are saved/);
assert.match(save,/if\\(!isPreferenceContextCurrent\\(\\)\\)return/);
console.log("Passenger communication preference consent, account scoping and withdrawal contract passed.");
