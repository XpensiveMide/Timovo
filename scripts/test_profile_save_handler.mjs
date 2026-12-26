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
    profileLoadedUserId: user.id,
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


// Exercise the real page-load profile restoration function with an isolated
// synthetic profile row. This covers the refresh half of save -> reload.
{
  const loadMarker = "async function loadProfile(){";
  const loadStart = html.indexOf(loadMarker);
  assert.notEqual(loadStart, -1, "profile loader exists");
  const loadEnd = html.indexOf("async function loadCommunicationPreferences(){", loadStart);
  assert.notEqual(loadEnd, -1, "profile loader has a stable end marker");
  const loadSource = html.slice(loadStart, loadEnd).replace(/\n$/, "");
  const nodes = new Map();
  const makeNode = id => {
    const n = { id, value: "", textContent: "", src: "", classList: { add(){}, remove(){} } };
    nodes.set(id, n); return n;
  };
  ["profilePanel","profileMessage","profileFullName","profilePhone","profileLoginEmail",
   "profileAvatarPreview","dashboardProfileName","dashboardProfilePhone",
   "dashboardProfileEmail","dashboardProfileAvatar","dashboardAccountRole"].forEach(makeNode);
  const restoredUser = {
    id: "synthetic-user-1", email: "synthetic@timovo.invalid",
    user_metadata: { full_name: "Old Auth Metadata Name" }
  };
  const restoredRow = {
    full_name: "Persisted Synthetic Name", phone: "+2348012345678",
    avatar_url: "https://storage.invalid/profile-photos/synthetic-user-1/avatar.webp"
  };
  const context = {
    currentUser: restoredUser,
    latestProfileLoad: 0,
    currentProfileAvatarUrl: "",
    window: { timovoAccountRole: "driver" },
    document: { getElementById(id){ return nodes.get(id) || null; } },
    db: { from(table) {
      assert.equal(table, "profiles");
      return { select(columns) {
        assert.equal(columns, "full_name,phone,avatar_url");
        return { eq(column, id) {
          assert.equal(column, "id"); assert.equal(id, restoredUser.id);
          return { async maybeSingle(){ return { data: restoredRow, error: null }; } };
        } };
      } };
    } },
    message(id, value){ const n=nodes.get(id); if(n)n.textContent=value; },
    timovoSignInIdentity(user){ return user.email; }
  };
  const load = vm.runInNewContext(loadSource + "\nloadProfile();", context);
  await load;
  assert.equal(nodes.get("profileFullName").value, restoredRow.full_name);
  assert.equal(nodes.get("profilePhone").value, restoredRow.phone);
  assert.equal(nodes.get("dashboardProfileName").textContent, restoredRow.full_name);
  assert.equal(nodes.get("dashboardProfilePhone").textContent, restoredRow.phone);
  assert.equal(nodes.get("profileAvatarPreview").src, restoredRow.avatar_url);
  assert.equal(nodes.get("dashboardProfileAvatar").src, restoredRow.avatar_url);
  assert.equal(context.currentProfileAvatarUrl, restoredRow.avatar_url);
  console.log("PASS: fresh page load restores persisted name, phone and avatar from the matching profile row");
}
{
  const loadMarker = "async function loadProfile(){";
  const loadStart = html.indexOf(loadMarker);
  const loadEnd = html.indexOf("async function loadCommunicationPreferences(){", loadStart);
  const loadSource = html.slice(loadStart, loadEnd).replace(/\n$/, "");
  const nodes = new Map();
  ["profilePanel","profileMessage","profileFullName","profilePhone","profileLoginEmail",
   "profileAvatarPreview","dashboardProfileName","dashboardProfilePhone",
   "dashboardProfileEmail","dashboardProfileAvatar","dashboardAccountRole"].forEach(id =>
     nodes.set(id, { id, value: "", textContent: "", src: "", classList: { add(){}, remove(){} } }));
  const context = {
    currentUser: null, latestProfileLoad: 0, currentProfileAvatarUrl: "",
    window: { timovoAccountRole: "driver" },
    document: { getElementById(id){ return nodes.get(id) || null; } },
    db: { from(){ throw new Error("no database read should occur without a signed-in user"); } },
    message(){ }
  };
  const load = vm.runInNewContext(loadSource + "\nloadProfile();", context);
  await load;
  assert.equal(nodes.get("dashboardProfileName").textContent, "");
  console.log("PASS: profile loader does not read or display profile data without a signed-in account");
}


// When an account changes, stale profile information is cleared immediately,
// including when the new account's profile read fails.
{
  const loadMarker = "async function loadProfile(){";
  const loadStart = html.indexOf(loadMarker);
  const loadEnd = html.indexOf("async function loadCommunicationPreferences(){", loadStart);
  const loadSource = html.slice(loadStart, loadEnd).replace(/\\n$/, "");
  const nodes = new Map();
  const makeNode = (id, value = "") => {
    const n = { id, value, textContent: value, src: "https://old-account.invalid/avatar.jpg",
      classList: { add(){}, remove(){} } };
    nodes.set(id, n); return n;
  };
  makeNode("profilePanel"); makeNode("profileFullName", "Previous Account Name");
  makeNode("profilePhone", "+2348011111111"); makeNode("profileAvatarPreview");
  makeNode("dashboardProfileName", "Previous Account Name");
  makeNode("dashboardProfilePhone", "+2348011111111");
  makeNode("dashboardProfileEmail", "old-account@example.invalid");
  makeNode("dashboardProfileAvatar"); makeNode("dashboardAccountRole", "DRIVER ACCOUNT");
  makeNode("profileMessage");
  const context = {
    currentUser: { id: "new-user", email: "new@example.invalid", user_metadata: {} },
    latestProfileLoad: 0, currentProfileAvatarUrl: "https://old-account.invalid/avatar.jpg",
    profileLoadedUserId: "old-user", window: { timovoAccountRole: "passenger" },
    document: { getElementById(id){ return nodes.get(id) || null; } },
    db: { from(){ return { select(){ return { eq(){ return { async maybeSingle(){
      return { data: null, error: { message: "synthetic read failure" } };
    } }; } }; } }; } },
    message(id, value){ const n=nodes.get(id); if(n)n.textContent=value; },
    timovoSignInIdentity(user){ return user.email; }
  };
  const load = vm.runInNewContext(loadSource + "\nloadProfile();", context);
  await load;
  assert.equal(nodes.get("dashboardProfileName").textContent, "");
  assert.equal(nodes.get("dashboardProfileEmail").textContent, "");
  assert.equal(nodes.get("profileFullName").value, "");
  assert.equal(nodes.get("profilePhone").value, "");
  assert.equal(context.currentProfileAvatarUrl, "");
  assert.doesNotMatch(nodes.get("dashboardProfileAvatar").src, /old-account/);
  assert.match(nodes.get("profileMessage").textContent, /could not be verified/i);
  console.log("PASS: previous account profile details are cleared when the next profile lookup fails");
}


// Signing out or switching accounts must clear settings and provider state,
// not merely hide the settings panels.
{
  const marker = "function clearAccountScopedWorkspace()";
  const start = html.indexOf(marker);
  const end = html.indexOf("\n}", start);
  assert.notEqual(start, -1, "account workspace cleanup exists");
  assert.notEqual(end, -1, "account workspace cleanup has a stable end");
  const source = html.slice(start, end + 2);
  const ids = [
    "profileAvatarPreview","dashboardProfileAvatar","dashboardProfileName","dashboardProfilePhone",
    "dashboardProfileEmail","dashboardAccountRole","profileFullName","profilePhone","profileLoginEmail",
    "profilePhoto","marketingEmail","marketingSms","marketingPush","linkedAuthMessage",
    "linkedStatusGoogle","linkedStatusFacebook","linkedStatusTiktok","linkedStatusX",
    "privacyRequestHistory","privacyRequestMessage"
  ];
  const nodes = new Map();
  const make = id => {
    const n = {
      id, value: id==="profileFullName"?"Old account":id==="profilePhone"?"+2348011111111":id==="profilePhoto"?"old.jpg":"",
      textContent: "Old account data", checked: true, disabled: true, open: true,
      src: "https://old-account.invalid/avatar.jpg", onerror: ()=>{},
      classList: { add(){}, remove(){}, contains(){return false;} },
      removeAttribute(name){ if(name==="src")this.src=""; },
      closest(){ return option; }, querySelector(){ return action; },
      replaceChildren(){}, setAttribute(){}, scrollIntoView(){}
    };
    nodes.set(id,n);return n;
  };
  const action={textContent:"Connected"};
  const option={disabled:true,querySelector(){return action;}};
  ids.forEach(make);
  for(const id of ["passengerBookingsPanel","notificationPanel","driverDashboard","profilePanel",
    "accountSettingsHub","communicationSettingsPanel","privacyControlsPanel","safetySupportPanel",
    "trustedContactsCard","passengerQuickBook","passengerQuickBookings","quickDriverRecruitment","driverApplicationEntry",
    "bookingHistory","notificationList","notificationActions","driverVehicles","driverAvailability",
    "driverOpenBookings","driverActiveTrips","driverCompletedTrips","driverVerificationDocuments",
    "driverVehicleDocuments","trustedContactsList","notificationUnread"]) make(id);
  const security={open:true};
  const navButton={classList:{remove(){this.removed=true;}}};
  const context={
    latestProfileLoad:0,profilePhotoUploadGeneration:0,latestNotificationsLoad:0,latestChatLoad:0,latestPassengerBookingsLoad:0,
    latestDriverDashboardLoad:0,latestDriverCancellationReviewLoad:0,latestDriverActiveTripsLoad:0,latestDriverOpenBookingsLoad:0,
    latestDriverVerificationDocumentRequest:0,latestDriverVehicleListRequest:0,latestDriverVehicleDocumentRequest:0,
    latestTrustedContactsLoad:0,timovoTrustedContacts:["old"],currentProfileAvatarUrl:"https://old-account.invalid/avatar.jpg",
    profileLoadedUserId:"old-user",sharedLocationBookingIds:new Set(["old"]),
    document:{
      getElementById(id){return nodes.get(id)||null;},
      querySelectorAll(selector){return selector===".timovo-settings-security"?[security]:selector===".timovo-settings-nav button"?[navButton]:[];}
    }
  };
  vm.runInNewContext(source,context);
  context.clearAccountScopedWorkspace();
  assert.equal(nodes.get("profileFullName").value,"");
  assert.equal(nodes.get("profilePhone").value,"");
  assert.equal(nodes.get("profileLoginEmail").textContent,"Not available");
  assert.equal(nodes.get("dashboardProfileEmail").textContent,"");
  assert.equal(nodes.get("dashboardProfilePhone").textContent,"Phone number not added");
  assert.equal(nodes.get("dashboardAccountRole").textContent,"ACCOUNT");
  assert.equal(nodes.get("profilePhoto").value,"");
  for(const id of ["marketingEmail","marketingSms","marketingPush"]) assert.equal(nodes.get(id).checked,false);
  for(const id of ["linkedStatusGoogle","linkedStatusFacebook","linkedStatusTiktok","linkedStatusX"]) assert.equal(nodes.get(id).textContent,"Not connected");
  assert.equal(option.disabled,false);
  assert.equal(action.textContent,"Connect");
  assert.equal(nodes.get("privacyRequestHistory").textContent,"Your submitted requests will appear here.");
  assert.equal(nodes.get("profileAvatarPreview").src,"");
  assert.ok(!nodes.get("dashboardProfileAvatar").src.includes("old-role.invalid"));
  assert.equal(security.open,false);
  assert.equal(context.currentProfileAvatarUrl,"");
  assert.equal(context.profileLoadedUserId,null);
  console.log("PASS: sign-out/account switch clears profile, preferences, provider and privacy-request presentation");
}


// A delayed profile read must not apply after the same user changes account role.
{
  const marker = "async function loadProfile(){";
  const endMarker = "async function loadCommunicationPreferences(){";
  const start = html.indexOf(marker);
  const end = html.indexOf(endMarker, start);
  assert.notEqual(start, -1, "loadProfile function exists");
  assert.notEqual(end, -1, "loadProfile has a stable end marker");
  const source = html.slice(start, end);
  let resolveProfile;
  const pending = new Promise(resolve => { resolveProfile = resolve; });
  const ids = ["profilePanel","profileFullName","profilePhone","profileAvatarPreview",
    "dashboardProfileName","dashboardProfilePhone","dashboardProfileEmail",
    "dashboardProfileAvatar","dashboardAccountRole","profileLoginEmail","profileMessage"];
  const nodes = new Map(ids.map(id => [id, {
    id, value:"", textContent:"", src:"", classList:{add(){},remove(){},contains(){return false;}},
    removeAttribute(name){if(name==="src")this.src="";}, onerror:null
  }]));
  const context = {
    latestProfileLoad:0,currentUser:{id:"same-user",email:"same@timovo.invalid",user_metadata:{}},
    window:{timovoAccountRole:"passenger"},
    profileLoadedUserId:null,currentProfileAvatarUrl:"",
    document:{getElementById(id){return nodes.get(id)||null;}},
    db:{from(table){assert.equal(table,"profiles");return {select(){return {eq(id,userId){assert.equal(id,"id");assert.equal(userId,"same-user");return {maybeSingle(){return pending;}};}};}};}},
    message(id,value){const node=nodes.get(id);if(node)node.textContent=value;}
  };
  const load = vm.runInNewContext("(" + source + ")", context);
  const inFlight = load();
  context.window.timovoAccountRole="driver";
  resolveProfile({data:{full_name:"Must Not Apply",phone:"+2348012345678",avatar_url:"https://old-role.invalid/photo.jpg"},error:null});
  await inFlight;
  assert.equal(nodes.get("profileFullName").value,"");
  assert.equal(nodes.get("profilePhone").value,"");
  assert.equal(nodes.get("dashboardProfileName").textContent,"");
  assert.ok(!nodes.get("dashboardProfileAvatar").src.includes("old-role.invalid"));
  assert.equal(context.profileLoadedUserId,null);
  assert.equal(context.currentProfileAvatarUrl,"");
  console.log("PASS: delayed profile read is discarded when the account role changes");
}


// Exercise the real profile-photo upload handler and then the real page-load
// loader against the same synthetic profile row. This verifies that the photo
// is committed to the canonical profiles row, not just previewed in memory.
{
  const uploadMarker = 'document.getElementById("profilePhoto").addEventListener("change",async event=>{';
  const uploadStart = html.indexOf(uploadMarker);
  const uploadEnd = html.indexOf('\ndocument.getElementById("saveProfile").addEventListener("click",async()=>{', uploadStart);
  assert.notEqual(uploadStart, -1, "profile-photo upload listener exists");
  assert.notEqual(uploadEnd, -1, "profile-photo upload listener has a stable end");
  const uploadSource = "async event=>{" + html.slice(uploadStart + uploadMarker.length, uploadEnd).replace(/\n\}\);\s*$/, "") + "}";
  const user = { id: "synthetic-user-1", email: "synthetic@timovo.invalid", user_metadata: {} };
  const profileRow = { id: user.id, full_name: "Persisted Synthetic Name", phone: "+2348012345678", avatar_url: "" };
  const nodes = new Map();
  const makeNode = (id, values = {}) => {
    const n = { id, value: "", textContent: "", src: "", disabled: false,
      classList: { add(){}, remove(){}, contains(){return false;} }, ...values };
    nodes.set(id, n); return n;
  };
  const status = makeNode("profileMessage");
  const saveButton = makeNode("saveProfile");
  const preview = makeNode("profileAvatarPreview");
  const dashboardAvatar = makeNode("dashboardProfileAvatar");
  const photoInput = makeNode("profilePhoto");
  photoInput.files = [{ type: "image/jpeg", size: 1024 }];
  let uploadedPath = "";
  const db = {
    auth: { async getUser(){ return { data: { user }, error: null }; } },
    storage: { from(bucket) {
      assert.equal(bucket, "profile-photos");
      return {
        async upload(path, file, options) {
          uploadedPath = path;
          assert.ok(path.startsWith(user.id + "/"));
          assert.equal(file.type, "image/jpeg");
          assert.equal(options.contentType, "image/jpeg");
          return { error: null };
        },
        getPublicUrl(path) {
          return { data: { publicUrl: "https://xgtqeoeuxlvqwyqyolki.supabase.co/storage/v1/object/public/profile-photos/" + path } };
        },
        async remove(){ return { error: null }; }
      };
    } },
    from(table) {
      assert.equal(table, "profiles");
      return {
        update(payload) {
          return { eq(column, id) {
            assert.equal(column, "id"); assert.equal(id, user.id);
            return { select(columns) {
              assert.equal(columns, "id,avatar_url");
              return { async maybeSingle() {
                profileRow.avatar_url = payload.avatar_url;
                return { data: { id: profileRow.id, avatar_url: profileRow.avatar_url }, error: null };
              } };
            } };
          } };
        },
        select(columns) {
          assert.equal(columns, "full_name,phone,avatar_url");
          return { eq(column, id) {
            assert.equal(column, "id"); assert.equal(id, user.id);
            return { async maybeSingle(){ return { data: { ...profileRow }, error: null }; } };
          } };
        }
      };
    }
  };
  const context = {
    IS_DEPLOY_PREVIEW: false, currentUser: user,
    latestProfileLoad: 0, profileLoadedUserId: null,
    window: { timovoAccountRole: "driver" }, db, document: {
      getElementById(id){ return nodes.get(id) || null; }
    },
    profilePhotoUploadInProgress: false, profilePhotoUploadGeneration: 0,
    currentProfileAvatarUrl: "", profileLoadedUserId: user.id,
    crypto: { randomUUID(){ return "synthetic-photo-id"; } },
    timovoPrepareProfilePhoto: async file => file,
    message(id, value){ const n=nodes.get(id); if(n)n.textContent=value; },
    Date
  };
  const upload = vm.runInNewContext("(" + uploadSource + ")", context);
  await upload({ target: photoInput });
  assert.ok(uploadedPath, "a synthetic object was uploaded");
  assert.equal(profileRow.avatar_url, "https://xgtqeoeuxlvqwyqyolki.supabase.co/storage/v1/object/public/profile-photos/" + uploadedPath);
  assert.equal(context.currentProfileAvatarUrl, profileRow.avatar_url);
  assert.equal(preview.src, profileRow.avatar_url);
  assert.equal(dashboardAvatar.src, profileRow.avatar_url);
  assert.match(status.textContent, /profile photo is saved/i);
  assert.equal(context.profilePhotoUploadInProgress, false);

  const loadMarker = "async function loadProfile(){";
  const loadStart = html.indexOf(loadMarker);
  const loadEnd = html.indexOf("async function loadCommunicationPreferences(){", loadStart);
  assert.notEqual(loadStart, -1); assert.notEqual(loadEnd, -1);
  const loadSource = html.slice(loadStart, loadEnd);
  for (const id of ["profilePanel","profileFullName","profilePhone","profileLoginEmail",
    "profileAvatarPreview","dashboardProfileName","dashboardProfilePhone",
    "dashboardProfileEmail","dashboardProfileAvatar","dashboardAccountRole"]) {
    if (!nodes.has(id)) makeNode(id);
  }
  // Use a new VM context to model a genuine page refresh: only the saved
  // synthetic database row survives, not the previous page's in-memory state.
  const reloadContext = {
    currentUser: user, latestProfileLoad: 0, profileLoadedUserId: null,
    currentProfileAvatarUrl: "", window: { timovoAccountRole: "driver" },
    db, document: { getElementById(id){ return nodes.get(id) || null; } },
    message(id, value){ const n=nodes.get(id); if(n)n.textContent=value; },
    timovoSignInIdentity(profileUser){ return profileUser.email; }
  };
  const load = vm.runInNewContext("(" + loadSource + ")", reloadContext);
  await load();
  assert.equal(nodes.get("profileAvatarPreview").src, profileRow.avatar_url, status.textContent);
  assert.equal(nodes.get("dashboardProfileAvatar").src, profileRow.avatar_url);
  assert.equal(nodes.get("profileFullName").value, profileRow.full_name);
  assert.equal(nodes.get("dashboardProfileName").textContent, profileRow.full_name);
  console.log("PASS: real photo-upload handler saves the avatar to the synthetic profile row and a fresh profile load restores it");
}
