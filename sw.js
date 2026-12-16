const CACHE='timovo-prototype-v7';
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
