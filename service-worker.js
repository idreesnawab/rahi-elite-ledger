/* RAHI ELITE V11 — offline app-shell cache (Phase 1) */
'use strict';
const CACHE='rahi-elite-v11-shell-v1';
const CORE=['./','./index.html','./offline-db.js','./rahi-elite-logo-new.jpg'];
self.addEventListener('install',event=>{event.waitUntil(caches.open(CACHE).then(c=>c.addAll(CORE)).then(()=>self.skipWaiting()));});
self.addEventListener('activate',event=>{event.waitUntil(caches.keys().then(keys=>Promise.all(keys.filter(k=>k.startsWith('rahi-elite-v11-')&&k!==CACHE).map(k=>caches.delete(k)))).then(()=>self.clients.claim()));});
self.addEventListener('fetch',event=>{
 const req=event.request;if(req.method!=='GET')return;
 const url=new URL(req.url);
 if(req.mode==='navigate'){
  event.respondWith(fetch(req).then(res=>{if(res.ok){const copy=res.clone();caches.open(CACHE).then(c=>c.put('./index.html',copy));}return res;}).catch(()=>caches.match('./index.html').then(r=>r||Response.error())));
  return;
 }
 if(url.origin===self.location.origin||['cdn.jsdelivr.net'].includes(url.hostname)){
  event.respondWith(caches.match(req).then(cached=>{
   const fresh=fetch(req).then(res=>{if(res&& (res.ok||res.type==='opaque'))caches.open(CACHE).then(c=>c.put(req,res.clone()));return res;}).catch(()=>cached);
   return cached||fresh;
  }));
 }
});