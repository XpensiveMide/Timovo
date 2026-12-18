const assert=require("node:assert/strict");
const fs=require("node:fs");
const vm=require("node:vm");

const source=fs.readFileSync("sw.js","utf8");
const handlers={};
const shown=[];
const opened=[];
const focused=[];
const fetched=[];
const deletedCaches=[];
let cacheNames=["timovo-prototype-v7","timovo-prototype-v8","unrelated-app-cache"];
let claimCount=0;
let skipWaitingCount=0;
let precachedFiles=[];
const cacheWrites=[];
const cacheLookups=[];
let cacheAddFailure=false;
let cachePutCount=0;
let cacheMatchCount=0;
let networkFailure=false;
let networkStatus=200;
let cachePutFailure=false;
let cacheMatchFailure=false;
let matchedWindows=[];

const self={
  location:{origin:"https://timovo.example"},
  registration:{
    showNotification:async(title,options)=>{shown.push({title,options});}
  },
  clients:{
    matchAll:async()=>matchedWindows,
    openWindow:async(url)=>{opened.push(url);return {}; },
    claim:async()=>{claimCount++;}
  },
  skipWaiting:async()=>{skipWaitingCount++;},
  addEventListener:(name,handler)=>{handlers[name]=handler;}
};
vm.runInNewContext(source,{self,URL,Response,fetch:async request=>{fetched.push(request);if(networkFailure)throw new Error("offline");return new Response("network",{status:networkStatus});},caches:{open:async()=>({addAll:async files=>{if(cacheAddFailure)throw new Error("precache failed");precachedFiles=files;},put:async(key)=>{if(cachePutFailure)throw new Error("quota exceeded");cacheWrites.push(key);cachePutCount++;}}),keys:async()=>cacheNames,delete:async key=>{deletedCaches.push(key);return true;},match:async key=>{cacheLookups.push(key);cacheMatchCount++;if(cacheMatchFailure)throw new Error("cache unavailable");return new Response("cached offline page");}}});

async function runLifecycle(name){
  let promise;
  handlers[name]({waitUntil:value=>{promise=value;}});
  await promise;
}

async function runPush(payload){
  let promise;
  handlers.push({data:{json:()=>payload},waitUntil:value=>{promise=value;}});
  await promise;
}
async function runClick(){
  let promise;
  handlers.notificationclick({notification:{close(){}},waitUntil:value=>{promise=value;}});
  await promise;
}
async function runFetch(request){
  let responsePromise;
  let intercepted=false;
  handlers.fetch({request,respondWith:value=>{intercepted=true;responsePromise=value;}});
  return {intercepted,response:responsePromise?await responsePromise:null};
}

(async()=>{
  await runLifecycle("install");
  assert.deepEqual(Array.from(precachedFiles),["./","./index.html","./manifests.webmanifest"],"installation should precache only the app shell");
  assert.equal(skipWaitingCount,1,"successful installation should activate the updated service worker promptly");
  cacheAddFailure=true;
  await assert.rejects(runLifecycle("install"),/precache failed/,"failed precaching must fail installation");
  assert.equal(skipWaitingCount,1,"a failed install must not skip waiting and replace the working worker");
  cacheAddFailure=false;

  await runLifecycle("activate");
  assert.deepEqual(deletedCaches,["timovo-prototype-v7","timovo-prototype-v8"],"activation must remove every obsolete TIMOVO cache, including the previous query-key cache, while preserving unrelated caches");
  assert.equal(claimCount,1,"activation should claim eligible app clients");
  assert.ok(cacheNames.includes("unrelated-app-cache"),"unrelated app caches must be preserved");

  await runPush({
    type:"trip_update",
    title:"LEAKED CUSTOMER NAME",
    body:"LEAKED PHONE + PICKUP ADDRESS",
    url:"https://attacker.example"
  });
  assert.equal(shown[0].title,"TIMOVO trip update");
  assert.equal(shown[0].options.body,"Your trip has a new update. Open TIMOVO to review it.");
  assert.deepEqual(JSON.parse(JSON.stringify(shown[0].options.data)),{url:"./"});
  assert.ok(!JSON.stringify(shown[0]).includes("LEAKED"));
  assert.ok(!JSON.stringify(shown[0]).includes("attacker.example"));

  await runPush({type:"unknown",title:"PRIVATE DATA",body:"PRIVATE DATA"});
  assert.equal(shown[1].title,"TIMOVO update");
  assert.ok(!JSON.stringify(shown[1]).includes("PRIVATE DATA"));

  await runPush(null);
  assert.equal(shown[2].title,"TIMOVO update");
  assert.ok(!JSON.stringify(shown[2]).includes("null"));

  await runPush(["trip_update","PRIVATE DATA"]);
  assert.equal(shown[3].title,"TIMOVO update");
  assert.ok(!JSON.stringify(shown[3]).includes("PRIVATE DATA"));

  let malformedPromise;
  handlers.push({data:{json:()=>{throw new Error("malformed JSON");}},waitUntil:value=>{malformedPromise=value;}});
  await malformedPromise;
  assert.equal(shown[4].title,"TIMOVO update");
  assert.equal(shown[4].options.body,"You have a new update. Open TIMOVO to review it.");

  const postApi=await runFetch({method:"POST",url:"https://timovo.example/rest/v1/bookings",mode:"cors"});
  assert.equal(postApi.intercepted,false,"POST requests must remain untouched by the service worker");

  const externalApi=await runFetch({method:"GET",url:"https://api.example.test/data",mode:"cors"});
  assert.equal(externalApi.intercepted,false,"cross-origin requests must remain untouched by the service worker");

  const authenticatedApiRequest={method:"GET",url:"https://timovo.example/rest/v1/bookings",mode:"cors"};
  const authenticatedApi=await runFetch(authenticatedApiRequest);
  assert.equal(authenticatedApi.intercepted,true,"same-origin GET API requests should remain network-only");
  assert.equal(authenticatedApi.response.status,200);
  assert.equal(fetched.length,1);
  assert.equal(fetched[0],authenticatedApiRequest);

  const navigationRequest={method:"GET",url:"https://timovo.example/?access_token=PRIVATE_RESET_TOKEN",mode:"navigate"};
  const onlineNavigation=await runFetch(navigationRequest);
  assert.equal(onlineNavigation.intercepted,true);
  assert.equal(await onlineNavigation.response.text(),"network");
  assert.equal(cachePutCount,1,"successful online navigation should refresh the app shell cache");
  assert.deepEqual(cacheWrites,["./index.html"],"navigation query strings and tokens must never become cache keys");

  networkFailure=true;
  const offlineNavigation=await runFetch(navigationRequest);
  assert.equal(await offlineNavigation.response.text(),"cached offline page");
  assert.equal(cacheMatchCount,1,"offline navigation should fall back to the cached app shell");
  assert.deepEqual(cacheLookups,["./index.html"],"offline fallback must use only the canonical app-shell cache key");
  networkFailure=false;

  networkStatus=503;
  const unavailableNavigation=await runFetch(navigationRequest);
  assert.equal(unavailableNavigation.response.status,503);
  assert.equal(cachePutCount,1,"unsuccessful HTTP responses must not replace the cached app shell");
  networkStatus=200;

  cachePutFailure=true;
  const freshDespiteCacheFailure=await runFetch(navigationRequest);
  assert.equal(await freshDespiteCacheFailure.response.text(),"network","cache quota failures must not discard a fresh page");
  cachePutFailure=false;

  networkFailure=true;
  cacheMatchFailure=true;
  const unavailableOfflineCache=await runFetch(navigationRequest);
  assert.equal(unavailableOfflineCache.response.type,"error","cache read failures should fail safely rather than throw");
  cacheMatchFailure=false;
  networkFailure=false;

  matchedWindows=[{url:"https://evil.example",focus:async()=>focused.push("evil")}];
  await runClick();
  assert.deepEqual(opened,["./"]);
  assert.deepEqual(focused,[]);

  opened.length=0;
  matchedWindows=[{url:"https://timovo.example/app",focus:async()=>focused.push("timovo")}];
  await runClick();
  assert.deepEqual(opened,[]);
  assert.deepEqual(focused,["timovo"]);

  console.log("PASS: install precaches the app shell and activates only after successful precaching");
  console.log("PASS: activation removes only obsolete TIMOVO caches and claims app clients");
  console.log("PASS: push payload cannot inject lock-screen text or external URLs");
  console.log("PASS: unknown and malformed payloads fall back to generic notification copy");
  console.log("PASS: notification clicks only focus TIMOVO or open its app root");
  console.log("PASS: POST and cross-origin requests are not intercepted; same-origin API GET stays network-only");
  console.log("PASS: app navigation is network-first, caches successful responses, and falls back offline");
  console.log("PASS: cache write/read failures do not discard fresh pages or crash navigation");
})().catch(error=>{console.error(error);process.exitCode=1;});
