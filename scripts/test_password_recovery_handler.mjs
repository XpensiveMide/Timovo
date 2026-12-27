#!/usr/bin/env node
// Execute the real password-recovery handler with synthetic Auth/DOM objects.
// No hosted Supabase, real email, password, or customer account is used.
import assert from "node:assert/strict";
import fs from "node:fs";
import vm from "node:vm";

const html = fs.readFileSync(new URL("../index.html", import.meta.url), "utf8");
const start = html.indexOf("async function updatePassword(){");
const end = html.indexOf("\nfunction timovoPasswordIssue(", start);
assert.notEqual(start, -1, "password recovery handler exists");
assert.notEqual(end, -1, "password validation function has a stable boundary");
const source = html.slice(start, end);

function harness({ preview=false, active=false, user=true, updateError=null }={}) {
  const nodes = new Map();
  const node = (id, value="") => {
    const n = { id, value, textContent:"", disabled:false, hidden:false,
      classList:{ add(){ n.hidden=true; }, remove(){ n.hidden=false; } } };
    nodes.set(id,n); return n;
  };
  node("newPassword","StrongPassword123!");
  node("confirmNewPassword","StrongPassword123!");
  node("passwordResetMessage");
  node("authMessage");
  node("updatePasswordButton");
  node("passwordResetPanel");
  let updateCalls=0, sessionChecks=0, keepCalls=0, signOutCalls=0;
  const context = {
    IS_DEPLOY_PREVIEW:preview,
    timovoPasswordRecoveryActive:active,
    timovoLoginInProgress:false,
    currentUser: user ? {id:"synthetic-user"} : null,
    document:{getElementById(id){return nodes.get(id)||null;}},
    message(id,value){const n=nodes.get(id);if(n)n.textContent=value;},
    db:{auth:{
      async getUser(){sessionChecks++;return user?{data:{user:{id:"synthetic-user"}},error:null}:{data:{user:null},error:{message:"expired"}};},
      async updateUser(){updateCalls++;return {error:updateError};},
      async signOut(){signOutCalls++;return {error:null};}
    }},
    async timovoKeepOnlyCurrentSession(){keepCalls++;},
    timovoPasswordIssue(password){if(password.length<12)return "Use at least 12 characters.";if(!/[A-Z]/.test(password))return "Add at least one uppercase letter.";if(!/[a-z]/.test(password))return "Add at least one lowercase letter.";if(!/[0-9]/.test(password))return "Add at least one number.";if(!/[^A-Za-z0-9]/.test(password))return "Add at least one symbol.";return "";},
    console
  };
  const fn=vm.runInNewContext(source+"\nupdatePassword;",context);
  return {run:fn,context,nodes,get updateCalls(){return updateCalls;},
    get sessionChecks(){return sessionChecks;},get keepCalls(){return keepCalls;},
    get signOutCalls(){return signOutCalls;}};
}

{
 const h=harness(); await h.run();
 assert.equal(h.sessionChecks,0); assert.equal(h.updateCalls,0);
 assert.match(h.nodes.get("passwordResetMessage").textContent,/latest password-reset link/i);
 console.log("PASS: ordinary signed-in session cannot change password without recovery event");
}
{
 const h=harness({active:true,user:false}); await h.run();
 assert.equal(h.updateCalls,0);
 assert.match(h.nodes.get("passwordResetMessage").textContent,/session is no longer valid/i);
 console.log("PASS: expired recovery session is rejected before password update");
}
{
 const h=harness({preview:true,active:true}); await h.run();
 assert.equal(h.sessionChecks,0); assert.equal(h.updateCalls,0);
 assert.match(h.nodes.get("passwordResetMessage").textContent,/preview only/i);
 console.log("PASS: preview environment blocks password recovery writes");
}
{
 const h=harness({active:true}); h.nodes.get("confirmNewPassword").value="DifferentPassword123!";
 await h.run();
 assert.equal(h.updateCalls,0);
 assert.match(h.nodes.get("passwordResetMessage").textContent,/do not match/i);
 console.log("PASS: mismatched password confirmation is rejected");
}
{
 const h=harness({active:true}); await h.run();
 assert.equal(h.updateCalls,1); assert.equal(h.keepCalls,1);
 assert.equal(h.nodes.get("newPassword").value,"");
 assert.equal(h.nodes.get("confirmNewPassword").value,"");
 assert.equal(h.context.timovoPasswordRecoveryActive,false);
 assert.equal(h.nodes.get("passwordResetPanel").hidden,true);
 assert.match(h.nodes.get("authMessage").textContent,/changed successfully/i);
 console.log("PASS: valid recovery updates password, secures session and clears sensitive form fields");
}
{
 const h=harness({active:true,updateError:{message:"synthetic update failure"}}); await h.run();
 assert.equal(h.updateCalls,1); assert.equal(h.keepCalls,0);
 assert.match(h.nodes.get("passwordResetMessage").textContent,/could not be updated/i);
 assert.equal(h.nodes.get("newPassword").value,"StrongPassword123!");
 console.log("PASS: failed password update does not claim success or clear form fields");
}

const resetStart = html.indexOf("async function sendPasswordReset(){");
const resetEnd = html.indexOf("\nlet timovoPasswordRecoveryActive", resetStart);
assert.notEqual(resetStart, -1, "password reset request handler exists");
assert.notEqual(resetEnd, -1, "password reset request handler has a stable boundary");
const resetSource = html.slice(resetStart, resetEnd);

function resetHarness({preview=false,email="pilot@example.test",result={error:null},throws=false}={}) {
  const nodes = new Map([["email",{value:email}]]);
  const messages = [];
  let calls=0, args=null;
  const context = {
    IS_DEPLOY_PREVIEW:preview,
    timovoAuthRedirectUrl(){return "https://timovo.pages.dev";},
    document:{getElementById(id){return nodes.get(id)||null;}},
    message(id,value){messages.push({id,value});},
    db:{auth:{async resetPasswordForEmail(...values){calls++;args=values;if(throws)throw new Error("synthetic network failure");return result;}}},
  };
  const fn=vm.runInNewContext(resetSource+"\nsendPasswordReset;",context);
  return {run:fn,messages,get calls(){return calls;},get args(){return args;}};
}
{
 const h=resetHarness({preview:true}); await h.run();
 assert.equal(h.calls,0);
 assert.match(h.messages.at(-1).value,/preview only/i);
 console.log("PASS: preview blocks password-reset email requests");
}
{
 const h=resetHarness({email:"   "}); await h.run();
 assert.equal(h.calls,0);
 assert.match(h.messages.at(-1).value,/enter the email/i);
 console.log("PASS: empty email is rejected before provider request");
}
{
 const h=resetHarness(); await h.run();
 assert.equal(h.calls,1);
 assert.equal(h.args[0],"pilot@example.test");
 assert.equal(h.args[1].redirectTo,"https://timovo.pages.dev");
 assert.match(h.messages.at(-1).value,/if an account exists/i);
 console.log("PASS: reset request uses configured redirect and non-enumerating success response");
}
{
 const h=resetHarness({result:{error:{message:"provider rejected request"}}}); await h.run();
 assert.equal(h.calls,1);
 assert.match(h.messages.at(-1).value,/could not be requested/i);
 assert.doesNotMatch(h.messages.at(-1).value,/pilot@example\.test/i);
 console.log("PASS: provider rejection is handled without exposing account details");
}
{
 const h=resetHarness({throws:true}); await h.run();
 assert.equal(h.calls,1);
 assert.match(h.messages.at(-1).value,/could not be confirmed/i);
 console.log("PASS: interrupted reset request reports uncertainty without claiming success");
}
