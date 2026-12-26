import fs from "node:fs";
import assert from "node:assert/strict";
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
assert.ok(worker.includes("request.headers.has('authorization')"),"Authenticated requests must bypass the service-worker cache.");
assert.ok(worker.includes("PRIVATE_PATHS.test(url.pathname)"),"Private Supabase API paths must bypass caching.");
assert.ok(worker.includes("request.method!=='GET'"),"Non-GET requests must bypass the service worker.");
assert.ok(worker.includes("caches.match('./index.html')"),"Navigation must have a cached app-shell fallback.");
console.log("TIMOVO infrastructure headers and service-worker cache checks passed.");
