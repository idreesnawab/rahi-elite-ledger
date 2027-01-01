const CACHE='rahi-elite-shell-v2';
const ASSETS=['/','/index.html','/workspace.html','/app.js','/offline.js','/styles.css','/manifest.webmanifest','/offline-icon.svg','/rahi-elite-logo.webp','/portal.html','/portal.js'];
self.addEventListener('install',event=>event.waitUntil((async()=>{const cache=await caches.open(CACHE);await cache.addAll(ASSETS);await self.skipWaiting();})()));
self.addEventListener('activate',event=>event.waitUntil((async()=>{for(const name of await caches.keys())if(name!==CACHE)await caches.delete(name);await self.clients.claim();})()));
self.addEventListener('fetch',event=>{
 const req=event.request,url=new URL(req.url);
 if(req.method!=='GET'||url.origin!==self.location.origin||url.pathname.startsWith('/api/'))return;
 if(req.mode==='navigate'){
  event.respondWith((async()=>{try{const response=await fetch(req);if(response.ok){const cache=await caches.open(CACHE);await cache.put('/index.html',response.clone());}return response;}catch{const cache=await caches.open(CACHE);return (await cache.match(req,{ignoreSearch:true}))||(await cache.match('/index.html'))||Response.error();}})());
  return;
 }
 event.respondWith((async()=>{const cache=await caches.open(CACHE);const cached=await cache.match(req,{ignoreSearch:true});if(cached)return cached;try{const response=await fetch(req);if(response.ok)await cache.put(req,response.clone());return response;}catch{return Response.error();}})());
});
