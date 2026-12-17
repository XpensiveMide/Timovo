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
  try{payload=event.data?event.data.json():{};}catch(_){
    payload={body:event.data?event.data.text():"You have a new update in TIMOVO."};
  }
  const title=typeof payload.title==="string"&&payload.title.trim()
    ?payload.title.trim().slice(0,80)
    :"TIMOVO update";
  const body=typeof payload.body==="string"&&payload.body.trim()
    ?payload.body.trim().slice(0,220)
    :"Open TIMOVO to view your latest update.";
  const options={
    body,
    tag:typeof payload.tag==="string"?payload.tag.slice(0,100):"timovo-update",
    data:{url:"./"},
    renotify:false
  };
  event.waitUntil(self.registration.showNotification(title,options));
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
          const cache=await caches.open(CACHE);
          await cache.put(request,fresh.clone());
        }
        return fresh;
      }catch(_){
        return (await caches.match(request))||(await caches.match('./index.html'))||Response.error();
      }
    })());
    return;
  }

  // Keep non-navigation requests on the network; do not cache authenticated API
  // responses or third-party resources in this service worker.
  event.respondWith(fetch(request));
});
