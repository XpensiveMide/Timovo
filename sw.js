const CACHE='timovo-prototype-v8';
const FILES=['./','./index.html','./manifests.webmanifest'];

self.addEventListener('install',event=>event.waitUntil((async()=>{
  const cache=await caches.open(CACHE);
  await cache.addAll(FILES);
  await self.skipWaiting();
})()));

self.addEventListener('activate',event=>event.waitUntil((async()=>{
  const keys=await caches.keys();
  await Promise.all(keys.filter(key=>key.startsWith('timovo-prototype-')&&key!==CACHE).map(key=>caches.delete(key)));
  await self.clients.claim();
})()));

self.addEventListener('push',event=>{
  let payload={};
  try{payload=event.data?event.data.json():{};}catch(_){payload={};}
  if(!payload||typeof payload!=="object"||Array.isArray(payload))payload={};

  // Never display server-supplied free text on a lock screen. Map only
  // allow-listed event types to short, generic copy so trip details,
  // names, phone numbers and pickup locations cannot leak in notifications.
  const messages={
    trip_update:{title:"TIMOVO trip update",body:"Your trip has a new update. Open TIMOVO to review it."},
    booking_update:{title:"TIMOVO booking update",body:"A booking has a new update. Open TIMOVO to review it."},
    safety_update:{title:"TIMOVO safety update",body:"There is a safety update. Open TIMOVO to review it."},
    account_update:{title:"TIMOVO account update",body:"There is an account update. Open TIMOVO to review it."}
  };
  const type=typeof payload.type==="string"&&Object.prototype.hasOwnProperty.call(messages,payload.type)
    ?payload.type:"update";
  const message=messages[type]||{title:"TIMOVO update",body:"You have a new update. Open TIMOVO to review it."};
  const options={
    body:message.body,
    tag:"timovo-"+type,
    data:{url:"./"},
    renotify:false
  };
  event.waitUntil(self.registration.showNotification(message.title,options));
});

self.addEventListener('notificationclick',event=>{
  event.notification.close();
  event.waitUntil((async()=>{
    const windows=await self.clients.matchAll({type:"window",includeUncontrolled:true});
    for(const client of windows){
      if(new URL(client.url).origin===self.location.origin){
        await client.focus();
        return;
      }
    }
    if(self.clients.openWindow)await self.clients.openWindow("./");
  })());
});

self.addEventListener('fetch',event=>{
  const request=event.request;
  if(request.method!=='GET')return;
  const url=new URL(request.url);
  if(url.origin!==self.location.origin)return;

  // Always check the network first for pages. A cached login page can become
  // dangerously stale after a production release, especially on iPhone Safari.
  if(request.mode==='navigate'||url.pathname==='/'||url.pathname.endsWith('/index.html')){
    event.respondWith((async()=>{
      try{
        const fresh=await fetch(request,{cache:'no-store'});
        if(fresh.ok){
          // Cache storage is an enhancement, never a reason to discard a
          // fresh network response (for example when iPhone storage is full).
          try{
            const cache=await caches.open(CACHE);
            await cache.put(request,fresh.clone());
          }catch(_){}
        }
        return fresh;
      }catch(_){
        try{
          return (await caches.match(request))||(await caches.match('./index.html'))||Response.error();
        }catch(__){
          return Response.error();
        }
      }
    })());
    return;
  }

  // Keep non-navigation requests on the network; do not cache authenticated API
  // responses or third-party resources in this service worker.
  event.respondWith(fetch(request));
});
