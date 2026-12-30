/* RAHI ELITE V11 — offline app-shell cache (Phase 1) */
'use strict';
const CACHE='rahi-elite-v19-shell-v18';
const CORE=['./','./index.html','./offline-db.js','./modules/module-registry.js','./modules/shared-services.js','./modules/document-center.js','./modules/staff-tasks.js','./modules/customer-communications.js','./rahi-elite-logo-new.jpg'];
const EXTERNAL_CORE=['https://cdn.jsdelivr.net/npm/jspdf@2.5.2/dist/jspdf.umd.min.js','https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2'];
self.addEventListener('install',event=>{event.waitUntil((async()=>{
 const cache=await caches.open(CACHE);await cache.addAll(CORE);
 await Promise.allSettled(EXTERNAL_CORE.map(async url=>{try{const response=await fetch(url,{mode:'no-cors',cache:'reload'});if(response.ok||response.type==='opaque')await cache.put(url,response);}catch(_){}}));
 await self.skipWaiting();
 })());});
self.addEventListener('activate',event=>{event.waitUntil(caches.keys().then(keys=>Promise.all(keys.filter(k=>/^rahi-elite-v\d+-/.test(k)&&k!==CACHE).map(k=>caches.delete(k)))).then(()=>self.clients.claim()));});
self.addEventListener('fetch',event=>{
 const req=event.request;if(req.method!=='GET')return;
 const url=new URL(req.url);
 if(req.mode==='navigate'){
  if(url.pathname.endsWith('/customer-portal.html')){event.respondWith(fetch(req));return;}
  event.respondWith(fetch(req).then(res=>{if(res.ok){const copy=res.clone();caches.open(CACHE).then(c=>c.put('./index.html',copy));}return res;}).catch(()=>caches.match('./index.html').then(r=>r||Response.error())));
  return;
 }
 if(url.origin===self.location.origin||['cdn.jsdelivr.net'].includes(url.hostname)){
  event.respondWith(caches.match(req,{ignoreSearch:url.origin===self.location.origin}).then(cached=>{
   const fresh=fetch(req).then(res=>{if(res&& (res.ok||res.type==='opaque'))caches.open(CACHE).then(c=>c.put(req,res.clone()));return res;}).catch(()=>cached);
   return cached||fresh;
  }));
 }
});