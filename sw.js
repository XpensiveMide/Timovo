const CACHE='timovo-app-v14';
const SHELL=['./','./index.html','./manifests.webmanifest','./timovo-app-icon.svg'];
const PRIVATE_PATHS=/\/(auth|rest|storage|functions|realtime|graphql)\/v1(?:\/|$)/i;
const STATIC_ASSET=/\.(?:css|js|mjs|svg|png|webp|jpg|jpeg|woff2?)$/i;
self.addEventListener('install',event=>event.waitUntil((async()=>{
 const cache=await caches.open(CACHE);
 await Promise.all(SHELL.map(async path=>{try{const response=await fetch(path,{cache:'reload'});if(response.ok)await cache.put(path,response);}catch(_){}}));
 await self.skipWaiting();
})()));
self.addEventListener('activate',event=>event.waitUntil((async()=>{
 const keys=await caches.keys();
 await Promise.all(keys.filter(key=>key.startsWith('timovo-app-')&&key!==CACHE).map(key=>caches.delete(key)));
 await self.clients.claim();
})()));
self.addEventListener('fetch',event=>{
 const request=event.request;
 if(request.method!=='GET'||request.headers.has('authorization'))return;
 const url=new URL(request.url);
 if(url.origin!==self.location.origin||PRIVATE_PATHS.test(url.pathname))return;
 if(request.mode==='navigate'||url.pathname==='/'||url.pathname.endsWith('/index.html')){
  event.respondWith((async()=>{
   try{const fresh=await fetch(request,{cache:'no-store'});if(fresh.ok){const cache=await caches.open(CACHE);await cache.put('./index.html',fresh.clone());}return fresh;}
   catch(_){return (await caches.match(request))||(await caches.match('./index.html'))||Response.error();}
  })());return;
 }
 if(STATIC_ASSET.test(url.pathname)){
  const cachePromise=caches.open(CACHE);
  const updatePromise=cachePromise.then(cache=>fetch(request).then(response=>{if(response.ok)void cache.put(request,response.clone());return response;}).catch(()=>null));
  event.waitUntil(updatePromise.then(()=>{},()=>{}));
  event.respondWith(cachePromise.then(async cache=>(await cache.match(request))||(await updatePromise)||Response.error()));
 }
});
