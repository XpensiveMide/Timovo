import fs from "node:fs";
import assert from "node:assert/strict";

const html = fs.readFileSync("index.html", "utf8");

const loadStart = html.indexOf("async function loadProfile()");
const loadEnd = html.indexOf("async function loadCommunicationPreferences()", loadStart);
assert.ok(loadStart >= 0 && loadEnd > loadStart, "Profile loader must exist");
const load = html.slice(loadStart, loadEnd);

assert.match(load, /select\("full_name,phone,avatar_url"\)/);
assert.match(load, /\.eq\("id",expectedUserId\)/);
assert.match(load, /profileLoadedUserId=expectedUserId/);
assert.match(load, /currentUser\?\.id===expectedUserId/);
assert.match(load, /window\.timovoAccountRole===expectedRole/);
assert.match(load, /if\(error\|\|!data\)/);
assert.match(load, /Editing is paused to protect your saved details/);
assert.match(load, /dashboardName\.textContent=fullNameValue/);
assert.match(load, /dashboardPhone\.textContent=phoneValue/);
assert.match(load, /currentProfileAvatarUrl=profile\.avatar_url/);

const uploadStart = html.indexOf('document.getElementById("profilePhoto").addEventListener');
const saveStart = html.indexOf('document.getElementById("saveProfile").addEventListener("click"', uploadStart);
assert.ok(uploadStart >= 0 && saveStart > uploadStart, "Profile photo upload and details save handlers must exist");
const upload = html.slice(uploadStart, saveStart);
assert.match(upload, /\.from\("profiles"\)\s*\.update\(\{avatar_url:data\.publicUrl/);
assert.match(upload, /\.eq\("id",uploadUserId\)\.select\("id,avatar_url"\)/);
assert.match(upload, /savedAvatar\.id!==uploadUserId/);
assert.match(upload, /currentProfileAvatarUrl=savedAvatar\.avatar_url/);
assert.match(upload, /profilePhotoUploadInProgress=true/);
assert.match(upload, /if\(!isUploadContextCurrent\(\)\)/);

const saveEnd = html.indexOf("\nasync function sendPasswordReset()", saveStart);
assert.ok(saveStart >= 0 && saveEnd > saveStart, "Profile save handler boundary must exist");
const save = html.slice(saveStart, saveEnd);
assert.match(save, /profileLoadedUserId!==profileUserId/);
assert.match(save, /db\.auth\.getUser\(\)/);
assert.match(save, /\.from\("profiles"\)\.update\(\{full_name,phone:normalizedPhone,avatar_url:avatarUrl/);
assert.match(save, /\.eq\("id",profileUserId\)\.select\("id,full_name,phone,avatar_url"\)/);
assert.match(save, /savedProfile\.id!==profileUserId/);
assert.match(save, /savedProfile\.full_name/);
assert.match(save, /savedProfile\.phone/);
assert.match(save, /Your profile picture and details have been updated/);
assert.doesNotMatch(save, /updateUser\s*\(/, "Profile saving must not trigger an Auth metadata refresh race");

console.log("Profile persistence regression checks passed: account-scoped reload, confirmed database writes, avatar persistence, and role-safe UI refresh.");
