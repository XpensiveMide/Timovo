const assert=require("node:assert/strict");
const fs=require("node:fs");
const vm=require("node:vm");

const source=fs.readFileSync("sw.js","utf8");
const handlers={};
const shown=[];
const opened=[];
const focused=[];
let matchedWindows=[];

const self={
  location:{origin:"https://timovo.example"},
  registration:{
    showNotification:async(title,options)=>{shown.push({title,options});}
  },
  clients:{
    matchAll:async()=>matchedWindows,
    openWindow:async(url)=>{opened.push(url);return {}; }
  },
  addEventListener:(name,handler)=>{handlers[name]=handler;}
};
vm.runInNewContext(source,{self,URL,Response,fetch:async()=>new Response("ok") ,caches:{open:async()=>({addAll:async()=>{},put:async()=>{}}),keys:async()=>[],delete:async()=>true,match:async()=>null}});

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

(async()=>{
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

  matchedWindows=[{url:"https://evil.example",focus:async()=>focused.push("evil")}];
  await runClick();
  assert.deepEqual(opened,["./"]);
  assert.deepEqual(focused,[]);

  opened.length=0;
  matchedWindows=[{url:"https://timovo.example/app",focus:async()=>focused.push("timovo")}];
  await runClick();
  assert.deepEqual(opened,[]);
  assert.deepEqual(focused,["timovo"]);

  console.log("PASS: push payload cannot inject lock-screen text or external URLs");
  console.log("PASS: unknown event types fall back to generic notification copy");
  console.log("PASS: notification clicks only focus TIMOVO or open its app root");
})().catch(error=>{console.error(error);process.exitCode=1;});
