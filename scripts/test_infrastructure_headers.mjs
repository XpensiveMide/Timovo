import fs from "node:fs";
import assert from "node:assert/strict";
import vm from "node:vm";
const root=new URL("../",import.meta.url);
const headers=fs.readFileSync(new URL("_headers",root),"utf8");
const worker=fs.readFileSync(new URL("sw.js",root),"utf8");
for(const rule of [
 /Strict-Transport-Security: max-age=31536000; includeSubDomains/,
 /X-Content-Type-Options: nosniff/,
 /X-Frame-Options: DENY/,
 /Referrer-Policy: strict-origin-when-cross-origin/,
 /Permissions-Policy: geolocation=\(self\), camera=\(self\), microphone=\(self\)/,
 /Content-Security-Policy: frame-ancestors 'none'/,
 /\/\*\.html\n  Cache-Control: no-cache, no-store, must-revalidate/,
 /\/sw\.js\n  Cache-Control: no-cache, no-store, must-revalidate/,
 /\/trip-share\.html\n  Cache-Control: no-cache, no-store, must-revalidate\n  Referrer-Policy: no-referrer/
]) assert.match(headers,rule);
assert.match(worker,/request\.mode==='navigate'/);
assert.match(worker,/fetch\(request,\{cache:'no-store'\}\)/);
assert.match(worker,/self\.clients\.claim\(\)/);
assert.match(worker,/key!==CACHE/);
assert.match(worker,/url\.origin!==self\.location\.origin/);
console.log("TIMOVO infrastructure headers and service-worker cache checks passed.");

 
// Execute the production client bootstrap with mocked dependencies; never contact a backend.
const app=fs.readFileSync(new URL("index.html",root),"utf8");
const tripShare=fs.readFileSync(new URL("trip-share.html",root),"utf8");
assert.match(tripShare,/const IS_DEPLOY_PREVIEW=location\.hostname\.startsWith\("deploy-preview-"\)/);
assert.match(tripShare,/if\(IS_DEPLOY_PREVIEW\)return \{data:null,error:new Error\("TIMOVO visual preview: backend access is disabled\."\)\};/);
assert.ok(tripShare.indexOf("if(IS_DEPLOY_PREVIEW)return")<tripShare.indexOf("await fetch(SUPABASE_URL+"));
const shareStart=tripShare.indexOf("const SUPABASE_URL=");
const shareEnd=tripShare.indexOf("const token=",shareStart);
assert.ok(shareStart>=0&&shareEnd>shareStart,"trip-share RPC boundaries must exist");
const shareBootstrap=tripShare.slice(shareStart,shareEnd);
for(const [hostname,preview] of [["timovo.pages.dev",false],["a1b2c3d4.timovo.pages.dev",true]]){
 let networkCalls=0;
 const context=vm.createContext({location:{hostname},URL,Response,fetch:async()=>{networkCalls++;return new Response(JSON.stringify({valid:true}),{status:200,headers:{"Content-Type":"application/json"}})}});
 vm.runInContext(shareBootstrap,context,{timeout:1000});
 const result=await vm.runInContext('db.rpc("get_public_trip_share",{p_token:"test-token"})',context);
 assert.equal(networkCalls,preview?0:1,hostname);
 assert.equal(Boolean(result.error),preview,hostname);
 if(preview)assert.match(result.error.message,/backend access is disabled/i);
}

const start=app.indexOf("const SUPABASE_URL =");
const end=app.indexOf('if(!IS_DEPLOY_PREVIEW&&window.Capacitor',start);
assert.ok(start>=0&&end>start,"Supabase bootstrap boundaries must exist");
const bootstrap=app.slice(start,end);
for(const [hostname,preview] of [
 ["timovo.pages.dev",false],
 ["www.timovo.pages.dev",true],
 ["localhost",false],
 ["b20ef6ac.timovo.pages.dev",true],
 ["product-branch.timovo.pages.dev",true],
 ["deploy-preview-123.example.com",true]
]){
 let config;
 const window={location:{hostname},fetch:async()=>new Response("live"),supabase:{createClient:(url,key,options)=>(config={url,key,options})}};
 const context=vm.createContext({window,Response});
 vm.runInContext(bootstrap,context,{timeout:1000});
 assert.equal(vm.runInContext("IS_DEPLOY_PREVIEW",context),preview,hostname);
 assert.equal(config.options.auth.persistSession,!preview,hostname);
 const direct=await vm.runInContext("timovoNetworkFetch",context)("/api/ai/chat");
 assert.equal(direct.status,preview?503:200,hostname);
 assert.equal(config.options.auth.autoRefreshToken,!preview,hostname);
 assert.equal(config.options.auth.detectSessionInUrl,!preview,hostname);
 assert.equal(Boolean(config.options.global?.fetch),preview,hostname);
 if(preview){
  const response=await config.options.global.fetch(config.url+"/auth/v1/token");
  assert.equal(response.status,503);
  assert.equal(response.headers.get("cache-control"),"no-store");
  assert.match((await response.json()).message,/backend access is disabled/i);
 }
}
assert.match(app,/if\(!IS_DEPLOY_PREVIEW&&window\.Capacitor/);
const refundCalls=app.match(/fetch\(SUPABASE_URL\s*\+\s*["']\/functions\/v1\/admin-submit-trip-refund/g)||[];
assert.equal(refundCalls.length,0,"refund endpoint must not use an unguarded direct fetch");
assert.ok(app.includes('timovoNetworkFetch(SUPABASE_URL+"/functions/v1/admin-submit-trip-refund"'));
assert.equal((app.match(/timovoNetworkFetch\("\/api\/ai\/chat"/g)||[]).length,2);
assert.doesNotMatch(app,/\bfetch\("\/api\/ai\/chat"/);
for(const channel of ["timovo-dispatch-","timovo-notifications-","trip-chat-","timovo-live-"]){
 const pos=app.indexOf('db.channel("'+channel);
 assert.ok(pos>0&&app.slice(Math.max(0,pos-5000),pos).includes("if(IS_DEPLOY_PREVIEW)return;"),channel);
}
assert.match(app,/if\(IS_DEPLOY_PREVIEW\)\{if\('serviceWorker' in navigator&&navigator\.serviceWorker\.getRegistrations\)/);
assert.match(app,/registration\.unregister\(\)/);
assert.match(app,/new URL\(registration\.scope\)\.origin===location\.origin/);
console.log("TIMOVO preview isolation bootstrap and refund transport checks passed.");
