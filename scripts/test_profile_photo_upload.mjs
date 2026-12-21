#!/usr/bin/env node
// Exercise the real profile-photo change handler with synthetic browser and
// Supabase objects. No hosted project, credentials, or customer data is used.
import assert from "node:assert/strict";
import fs from "node:fs";
import vm from "node:vm";
import { randomUUID } from "node:crypto";

const html = fs.readFileSync(new URL("../index.html", import.meta.url), "utf8");
const marker = 'document.getElementById("profilePhoto").addEventListener("change",async event=>{';
const endMarker = '\n});\ndocument.getElementById("saveProfile").addEventListener("click",async()=>{';
const start = html.indexOf(marker);
assert.notEqual(start, -1, "profile-photo listener exists");
const bodyStart = start + marker.length;
const end = html.indexOf(endMarker, bodyStart);
assert.notEqual(end, -1, "profile-photo listener has a stable end marker");
const handlerSource = "async(event)=>{" + html.slice(bodyStart, end) + "}";

function harness(options = {}) {
  const user = { id: "synthetic-user-1", email: "synthetic@timovo.invalid" };
  const nodes = new Map();
  const makeNode = (id, value = "") => {
    const n = { id, value, textContent: "", disabled: false, src: "", files: [],
      classList: { add(){}, remove(){}, contains(){return false;} } };
    nodes.set(id, n); return n;
  };
  makeNode("profileMessage"); makeNode("saveProfile");
  makeNode("profileAvatarPreview"); makeNode("dashboardProfileAvatar");
  const target = makeNode("profilePhoto");
  target.files = options.noFile ? [] : [{ type: options.type || "image/jpeg", size: options.size ?? 1024, name: "synthetic.jpg" }];
  let uploadCalls = 0, profileWrites = 0;
  let finishUpload;
  const uploadPromise = options.pendingUpload ? new Promise(resolve => { finishUpload = resolve; }) : null;
  const publicUrl = "https://synthetic-project.supabase.co/storage/v1/object/public/profile-photos/synthetic-user-1/test.jpg";
  const db = {
    auth: { async getUser(){ return options.authResult ?? { data: { user }, error: null }; } },
    storage: { from(bucket) {
      assert.equal(bucket, "profile-photos");
      return {
        async upload(path, file, config) {
          uploadCalls++;
          assert.match(path, /^synthetic-user-1\//);
          assert.equal(config.contentType, "image/jpeg");
          assert.equal(config.upsert, false);
          if (uploadPromise) return uploadPromise;
          return options.storageError ? { error: { message: "synthetic storage error" } } : { error: null };
        },
        getPublicUrl(){ return { data: { publicUrl } }; }
      };
    } },
    from(table) {
      assert.equal(table, "profiles");
      return { update(payload) {
        profileWrites++;
        assert.equal(payload.avatar_url, publicUrl);
        return { eq(column, id) {
          assert.equal(column, "id"); assert.equal(id, user.id);
          return { select(){ return { async maybeSingle(){
            return options.dbError
              ? { data: null, error: { message: "synthetic database error" } }
              : { data: { id: user.id, avatar_url: publicUrl }, error: null };
          } }; } };
        } };
      } };
    }
  };
  const context = {
    IS_DEPLOY_PREVIEW: !!options.preview,
    currentUser: user,
    window: { timovoAccountRole: "passenger" },
    db, document: { getElementById(id){ return nodes.get(id) || null; } },
    crypto: { randomUUID }, Date,
    profilePhotoUploadInProgress: false,
    currentProfileAvatarUrl: "",
    timovoPrepareProfilePhoto: async file => file,
    message(id, value){ nodes.get(id).textContent = value; }
  };
  const handler = vm.runInNewContext("(" + handlerSource + ")", context);
  return { handler, context, nodes, target, user, get uploadCalls(){return uploadCalls;},
    get profileWrites(){return profileWrites;}, finishUpload, publicUrl };
}

{
  const h = harness();
  await h.handler({ target: h.target });
  assert.equal(h.uploadCalls, 1);
  assert.equal(h.profileWrites, 1);
  assert.equal(h.context.currentProfileAvatarUrl, h.publicUrl);
  assert.equal(h.nodes.get("profileAvatarPreview").src, h.publicUrl);
  assert.equal(h.nodes.get("dashboardProfileAvatar").src, h.publicUrl);
  assert.match(h.nodes.get("profileMessage").textContent, /photo is saved/i);
  assert.equal(h.context.profilePhotoUploadInProgress, false);
  console.log("PASS: successful photo upload is persisted and applied to both profile views");
}
{
  const h = harness({ preview: true });
  await h.handler({ target: h.target });
  assert.equal(h.uploadCalls, 0);
  assert.equal(h.profileWrites, 0);
  assert.match(h.nodes.get("profileMessage").textContent, /preview only/i);
  console.log("PASS: preview guard prevents profile-photo writes");
}
{
  const h = harness({ type: "image/gif" });
  await h.handler({ target: h.target });
  assert.equal(h.uploadCalls, 0);
  assert.equal(h.profileWrites, 0);
  assert.match(h.nodes.get("profileMessage").textContent, /choose a JPG/i);
  console.log("PASS: unsupported photo types are rejected before upload");
}
{
  const h = harness({ size: 5 * 1024 * 1024 + 1 });
  await h.handler({ target: h.target });
  assert.equal(h.uploadCalls, 0);
  assert.equal(h.profileWrites, 0);
  console.log("PASS: photos larger than 5 MB are rejected");
}
{
  const h = harness({ authResult: { data: { user: { id: "different-user" } }, error: null } });
  await h.handler({ target: h.target });
  assert.equal(h.uploadCalls, 0);
  assert.equal(h.profileWrites, 0);
  assert.match(h.nodes.get("profileMessage").textContent, /sign-in could not be confirmed/i);
  console.log("PASS: mismatched Auth identity cannot upload a profile photo");
}
{
  const h = harness({ storageError: true });
  await h.handler({ target: h.target });
  assert.equal(h.uploadCalls, 1);
  assert.equal(h.profileWrites, 0);
  assert.match(h.nodes.get("profileMessage").textContent, /photo could not be uploaded/i);
  console.log("PASS: Storage errors do not update the profile row");
}
{
  const h = harness({ dbError: true });
  await h.handler({ target: h.target });
  assert.equal(h.uploadCalls, 1);
  assert.equal(h.profileWrites, 1);
  assert.notEqual(h.context.currentProfileAvatarUrl, h.publicUrl);
  assert.match(h.nodes.get("profileMessage").textContent, /could not confirm it was saved/i);
  console.log("PASS: database errors cannot produce a saved-photo success state");
}
{
  const h = harness({ pendingUpload: true });
  const pending = h.handler({ target: h.target });
  h.context.currentUser = { id: "different-user" };
  h.finishUpload({ error: null });
  await pending;
  assert.equal(h.profileWrites, 0, "stale account upload must not write a profile row");
  assert.equal(h.nodes.get("profileAvatarPreview").src, "");
  console.log("PASS: account switch during upload prevents stale profile writes");
}
