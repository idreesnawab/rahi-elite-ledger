(() => {
  'use strict';
  const DB='rahi-ultimate-offline-v1', STORE='records', VERSION=1;
  let dbPromise=null, key=null, session=null, syncing=false;
  const enc=new TextEncoder(), dec=new TextDecoder();
  const openDb=()=>dbPromise||(dbPromise=new Promise((resolve,reject)=>{
    const r=indexedDB.open(DB,VERSION);
    r.onupgradeneeded=()=>{if(!r.result.objectStoreNames.contains(STORE))r.result.createObjectStore(STORE,{keyPath:'id'});};
    r.onsuccess=()=>resolve(r.result);r.onerror=()=>reject(r.error);
  }));
  async function put(id,value){const db=await openDb(),iv=crypto.getRandomValues(new Uint8Array(12)),cipher=await crypto.subtle.encrypt({name:'AES-GCM',iv},key,enc.encode(JSON.stringify(value)));return new Promise((resolve,reject)=>{const tx=db.transaction(STORE,'readwrite');tx.objectStore(STORE).put({id,iv:Array.from(iv),cipher,updatedAt:Date.now()});tx.oncomplete=resolve;tx.onerror=()=>reject(tx.error);});}
  async function get(id){const db=await openDb(),row=await new Promise((resolve,reject)=>{const tx=db.transaction(STORE);const r=tx.objectStore(STORE).get(id);r.onsuccess=()=>resolve(r.result);r.onerror=()=>reject(r.error);});if(!row)return null;try{return JSON.parse(dec.decode(await crypto.subtle.decrypt({name:'AES-GCM',iv:new Uint8Array(row.iv)},key,row.cipher)));}catch{return null;}}
  async function all(){const db=await openDb();const rows=await new Promise((resolve,reject)=>{const tx=db.transaction(STORE);const r=tx.objectStore(STORE).getAll();r.onsuccess=()=>resolve(r.result);r.onerror=()=>reject(r.error);});const out=[];for(const row of rows){try{out.push([row.id,JSON.parse(dec.decode(await crypto.subtle.decrypt({name:'AES-GCM',iv:new Uint8Array(row.iv)},key,row.cipher)))]);}catch{}}return out;}
  async function remove(id){const db=await openDb();return new Promise((resolve,reject)=>{const tx=db.transaction(STORE,'readwrite');tx.objectStore(STORE).delete(id);tx.oncomplete=resolve;tx.onerror=()=>reject(tx.error);});}
  async function derive(pin,salt){const material=await crypto.subtle.importKey('raw',enc.encode(pin),'PBKDF2',false,['deriveKey']);return crypto.subtle.deriveKey({name:'PBKDF2',salt,iterations:250000,hash:'SHA-256'},material,{name:'AES-GCM',length:256},false,['encrypt','decrypt']);}
  async function unlock(){
    if(key)return true;
    if(!('indexedDB'in window)||!crypto?.subtle)throw new Error('Secure offline storage is not supported in this browser.');
    const db=await openDb(),meta=await new Promise((resolve,reject)=>{const tx=db.transaction(STORE);const r=tx.objectStore(STORE).get('__offline_meta');r.onsuccess=()=>resolve(r.result);r.onerror=()=>reject(r.error);});
    let pin=prompt(meta?'Enter your RAHI ELITE offline passphrase to unlock this device.':'Create an offline passphrase (at least 10 characters). It encrypts offline records on this device.');
    if(pin===null||pin.length<10)throw new Error('Offline access requires a passphrase of at least 10 characters.');
    if(!meta){const confirmPin=prompt('Confirm your offline passphrase.');if(pin!==confirmPin)throw new Error('Passphrases did not match.');const salt=crypto.getRandomValues(new Uint8Array(16));key=await derive(pin,salt);const iv=crypto.getRandomValues(new Uint8Array(12));const cipher=await crypto.subtle.encrypt({name:'AES-GCM',iv},key,enc.encode('RAHI-OFFLINE-OK'));const tx=db.transaction(STORE,'readwrite');tx.objectStore(STORE).put({id:'__offline_meta',salt:Array.from(salt),iv:Array.from(iv),cipher});await new Promise((resolve,reject)=>{tx.oncomplete=resolve;tx.onerror=()=>reject(tx.error);});}
    else{key=await derive(pin,new Uint8Array(meta.salt));try{const check=await crypto.subtle.decrypt({name:'AES-GCM',iv:new Uint8Array(meta.iv)},key,meta.cipher);if(dec.decode(check)!=='RAHI-OFFLINE-OK')throw new Error();}catch{key=null;throw new Error('Incorrect offline passphrase.');}}
    render();return true;
  }
  function setSession(value){session=value||null;if(session?.csrfToken)sync().catch(()=>{});render();}
  function banner(){let el=document.getElementById('offlineStatus');if(!el){el=document.createElement('aside');el.id='offlineStatus';el.setAttribute('role','status');el.style.cssText='position:sticky;top:0;z-index:9999;padding:9px 14px;background:#10233f;color:#fff;font:13px system-ui;display:flex;gap:12px;align-items:center;justify-content:center;flex-wrap:wrap';document.body.prepend(el);}return el;}
  async function render(){const el=banner();let count=0,blocked=0;if(key){for(const [id,v] of await all()){if(id.startsWith('outbox:')){count++;if(v.state==='conflict'||v.state==='blocked')blocked++;}}}const online=navigator.onLine;el.innerHTML='<strong>'+(online?'ONLINE':'OFFLINE')+'</strong><span>'+(key?'Encrypted device storage unlocked':'Offline storage locked')+'</span><span>'+count+' pending · '+blocked+' need review</span><button id="offlineSync" type="button" style="border:1px solid #d6b46a;background:transparent;color:#fff;border-radius:6px;padding:5px 10px" '+(!online||!session||!count?'disabled':'')+'>Sync now</button>';document.getElementById('offlineSync')?.addEventListener('click',()=>sync(true));}
  async function cacheResponse(url,response){if(!key||!response.ok)return;const type=response.headers.get('content-type')||'';if(!type.includes('application/json'))return;try{await put('cache:'+url,{status:response.status,body:await response.clone().text(),savedAt:Date.now()});}catch{}}
  async function fetchRequest(url,options={}){
    const method=(options.method||'GET').toUpperCase();
    try{const response=await fetch(url,options);if(method==='GET'&&response.ok)await cacheResponse(url,response);return response;}
    catch(error){
      if(!key)throw new Error('You are offline. Unlock encrypted offline storage after signing in on this device.');
      if(method==='GET'){const cached=await get('cache:'+url);if(cached)return new Response(cached.body,{status:cached.status,headers:{'Content-Type':'application/json','X-Offline-Cache':'1'}});throw new Error('No saved offline copy is available for this page yet.');}
      if(!['POST','PUT','PATCH','DELETE'].includes(method))throw error;
      if(/\/auth\/(login|bootstrap|logout|change-password)|\/portal\/(login|logout|change-password)/.test(url))throw new Error('Sign-in, sign-out and password changes require an internet connection.');
      if(!session?.actor)throw new Error('Sign in online once on this device before queuing offline changes.');
      const id=crypto.randomUUID(),headers=options.headers||{},body=options.body||null;
      await put('outbox:'+id,{id,actor:session.actor,url,method,body,headers:{'Content-Type':headers['Content-Type']||'application/json'},createdAt:new Date().toISOString(),state:'pending',attempts:0});
      render();return new Response(JSON.stringify({offlineQueued:true,id}),{status:202,headers:{'Content-Type':'application/json','X-Offline-Queued':'1'}});
    }
  }
  async function sync(manual=false){
    if(syncing||!key||!navigator.onLine||!session?.actor||!session?.csrfToken)return;
    syncing=true;let completed=0;
    try{for(const [id,item] of await all()){
      if(!id.startsWith('outbox:')||item.actor!==session.actor||item.state==='conflict')continue;
      if(item.state==='blocked'&&item.lastError==='Sign in again or check permissions before syncing.'){item.state='pending';delete item.lastError;await put(id,item);}
      if(item.state==='blocked')continue;
      try{
        const headers={...item.headers,'x-csrf-token':session.csrfToken,'Idempotency-Key':item.id};
        const response=await fetch(item.url,{method:item.method,credentials:'same-origin',headers,body:item.body||undefined});
        if(response.ok){await remove(id);completed++;}
        else if(response.status===409){item.state='conflict';item.lastError='Server reported a conflict; review this change online.';await put(id,item);}
        else if(response.status===401||response.status===403){item.state='blocked';item.lastError='Sign in again or check permissions before syncing.';await put(id,item);break;}
        else{item.state='blocked';item.lastError='Server rejected this change ('+response.status+').';await put(id,item);}
      }catch{break;}
    }}finally{syncing=false;await render();}
    if(manual)alert(completed+' queued change(s) synchronized. Conflicts and rejected changes remain in the queue for review.');
  }
  window.RahiOffline={unlock,setSession,fetch:fetchRequest,sync,render};
  window.addEventListener('online',()=>sync().catch(()=>{}));window.addEventListener('offline',render);
  // Prevent stale service-worker caches from masking the live app shell on mobile.
  if('serviceWorker'in navigator)window.addEventListener('load',async()=>{
    try{
      const registrations=await navigator.serviceWorker.getRegistrations();
      await Promise.all(registrations.map(reg=>reg.unregister()));
      if('caches'in window){const names=await caches.keys();await Promise.all(names.map(name=>caches.delete(name)));}
    }catch{}
  });
  document.addEventListener('DOMContentLoaded',render);
})();