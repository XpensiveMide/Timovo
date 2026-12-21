#!/usr/bin/env node
// Execute the real profile-save click handler from index.html against synthetic
// DOM/Auth/REST objects. No browser, hosted Supabase, or customer account is used.
import assert from "node:assert/strict";
import fs from "node:fs";
import vm from "node:vm";

const html = fs.readFileSync(new URL("../index.html", import.meta.url), "utf8");
const marker = 'document.getElementById("saveProfile").addEventListener("click",async()=>{';
const endMarker = '\n});\n\nasync function sendPasswordReset()';
const start = html.indexOf(marker);
assert.notEqual(start, -1, "profile-save listener exists");
const bodyStart = start + marker.length;
const end = html.indexOf(endMarker, bodyStart);
assert.notEqual(end, -1, "profile-save listener has a stable end marker");
const handlerSource = "async()=>{" + html.slice(bodyStart, end) + "}";

function makeHarness(overrides = {}) {
  const user = { id: "synthetic-user-1", email: "synthetic@timovo.invalid" };
  const nodes = new Map();
  const node = (id, value = "") => {
    const n = { id, value, textContent: "", disabled: false, src: "",
      classList: { add(){}, remove(){}, contains(){return false;} },
      scrollIntoView(){}, onerror: null };
    nodes.set(id, n); return n;
  };
  node("profileMessage"); node("saveProfile"); node("profileFullName", "Synthetic Driver");
  node("profilePhone", "08012345678"); node("dashboardProfileAvatar");
  node("dashboardProfileName"); node("dashboardProfilePhone"); node("dashboardProfileEmail");
  node("profileAvatarPreview"); node("profilePanel"); node("profileOverview");
  node("authMessage");
  let updateCalls = 0, authMetadataCalls = 0;
  let resolveWrite;
  const writePromise = overrides.pendingWrite ? new Promise(resolve => { resolveWrite = resolve; }) : null;
  const savedProfile = overrides.savedProfile ?? {
    id: user.id, full_name: "Synthetic Driver", phone: "+2348012345678", avatar_url: ""
  };
  const db = {
    auth: {
      async getUser(){ return overrides.authResult ?? { data: { user }, error: null }; },
      async updateUser(){ authMetadataCalls++; return { data: {}, error: null }; }
    },
    from(table) {
      assert.equal(table, "profiles");
      return {
        update(payload) {
          updateCalls++;
          assert.equal(payload.full_name, "Synthetic Driver");
          assert.equal(payload.phone, "+2348012345678");
          return { eq(id, userId) {
            assert.equal(id, "id"); assert.equal(userId, user.id);
            return { select(){ return { async maybeSingle(){
              if (writePromise) return writePromise;
              return overrides.writeResult ?? { data: savedProfile, error: null };
            } }; } };
          } };
        }
      };
    }
  };
  const context = {
    IS_DEPLOY_PREVIEW: !!overrides.preview,
    currentUser: user,
    window: { timovoAccountRole: "driver", matchMedia(){return {matches:true};} },
    db, document: {
      getElementById(id){ return nodes.get(id) || null; },
      querySelectorAll(){ return []; }
    },
    profilePhotoUploadInProgress: false,
    currentProfileAvatarUrl: "",
    message(id, value){ const n=nodes.get(id); if(n)n.textContent=value; },
    timovoSignInIdentity(){ return "synthetic@timovo.invalid"; },
    Date,
  };
  const handler = vm.runInNewContext("(" + handlerSource + ")", context);
  return { handler, context, nodes, user, get updateCalls(){return updateCalls;},
    get authMetadataCalls(){return authMetadataCalls;}, resolveWrite };
}

{
  const h = makeHarness();
  await h.handler();
  assert.equal(h.updateCalls, 1);
  assert.equal(h.authMetadataCalls, 0, "saving must not emit an Auth USER_UPDATED metadata write");
  assert.equal(h.nodes.get("dashboardProfileName").textContent, "Synthetic Driver");
  assert.match(h.nodes.get("authMessage").textContent, /updated/);
  assert.equal(h.nodes.get("saveProfile").disabled, false);
  console.log("PASS: real save handler persists and updates dashboard without Auth metadata refresh");
}
{
  const h = makeHarness({ preview: true });
  await h.handler();
  assert.equal(h.updateCalls, 0, "preview must never write profile data");
  assert.match(h.nodes.get("profileMessage").textContent, /preview only/i);
  console.log("PASS: preview guard blocks profile writes");
}
{
  const h = makeHarness({ authResult: { data: { user: { id: "different-user" } }, error: null } });
  await h.handler();
  assert.equal(h.updateCalls, 0, "mismatched Auth identity must not write");
  assert.match(h.nodes.get("profileMessage").textContent, /sign-in could not be confirmed/i);
  console.log("PASS: mismatched Auth identity is rejected");
}
{
  const h = makeHarness({ savedProfile: { id: "another-user", full_name: "Synthetic Driver", phone: "+2348012345678", avatar_url: "" } });
  await h.handler();
  assert.match(h.nodes.get("profileMessage").textContent, /could not confirm the saved profile/i);
  assert.equal(h.nodes.get("dashboardProfileName").textContent, "");
  console.log("PASS: a returned row for the wrong user cannot produce success");
}
{
  const h = makeHarness({ writeResult: { data: null, error: { message: "synthetic database failure" } } });
  await h.handler();
  assert.match(h.nodes.get("profileMessage").textContent, /could not be saved/i);
  assert.equal(h.nodes.get("dashboardProfileName").textContent, "");
  console.log("PASS: database errors do not produce a success state");
}
{
  const h = makeHarness({ pendingWrite: true });
  const pending = h.handler();
  h.context.currentUser = { id: "different-user" };
  h.resolveWrite({ data: { id: h.user.id, full_name: "Synthetic Driver", phone: "+2348012345678", avatar_url: "" }, error: null });
  await pending;
  assert.equal(h.nodes.get("dashboardProfileName").textContent, "", "stale account response must not update the dashboard");
  console.log("PASS: account switch during save prevents stale dashboard updates");
}
{
  const h = makeHarness();
  h.context.profilePhotoUploadInProgress = true;
  await h.handler();
  assert.equal(h.updateCalls, 0);
  assert.match(h.nodes.get("profileMessage").textContent, /wait for your profile photo/i);
  console.log("PASS: profile save is blocked while photo upload is in progress");
}
