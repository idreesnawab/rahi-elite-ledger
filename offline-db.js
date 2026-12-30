/* RAHI ELITE V11 — IndexedDB local data layer (Phase 2)
 * Branch-scoped CRUD and accounting workflows run locally while offline.
 * Local changes are durable in IndexedDB and explicitly marked pending sync.
 * Internet-dependent delivery and cross-device synchronization remain online-only.
 */
(function(){
 'use strict';
 const DB_NAME='rahi-elite-ledger-local', DB_VERSION=7;
 const TABLES=['profiles','branches','branch_memberships','branch_member_permissions','customers','service_operations','travel_quotes','agency_documents','staff_tasks','staff_task_activity','crm_leads','crm_followups','transactions','bookings','suppliers','invoices','customer_payments','customer_refunds','vouchers','supplier_bills','supplier_payments','cashbook_transfers','currency_exchange_rates','tickets','visas','umrah_groups','umrah_cases','umrah_pilgrims','umrah_arrangements','branch_transfers','backup_history','supplier_ledger_summary','supplier_payment_statement'];
 const STORES=[...TABLES,'outbox','sync_meta'];
 let dbPromise,encryptionKey=null;
 const clone=x=>x==null?x:JSON.parse(JSON.stringify(x));
 const b64=b=>btoa(String.fromCharCode(...new Uint8Array(b))),un64=s=>Uint8Array.from(atob(s),c=>c.charCodeAt(0));
 async function deriveLocalKey(pass,salt){if(!crypto?.subtle)throw Error('Secure Web Crypto is unavailable.');const m=await crypto.subtle.importKey('raw',new TextEncoder().encode(pass),'PBKDF2',false,['deriveKey']);return crypto.subtle.deriveKey({name:'PBKDF2',salt,iterations:310000,hash:'SHA-256'},m,{name:'AES-GCM',length:256},false,['encrypt','decrypt']);}
 async function enc(value,key=encryptionKey){if(!key)throw Error('Offline database is locked.');const iv=crypto.getRandomValues(new Uint8Array(12)),data=await crypto.subtle.encrypt({name:'AES-GCM',iv},key,new TextEncoder().encode(JSON.stringify(value)));return {iv:b64(iv),data:b64(data)};}
 async function dec(value,key=encryptionKey){if(!key)throw Error('Offline database is locked.');const data=await crypto.subtle.decrypt({name:'AES-GCM',iv:un64(value.iv)},key,un64(value.data));return JSON.parse(new TextDecoder().decode(data));}
 function keyMeta(store,row){if(store==='outbox')return {mutation_id:row.mutation_id,status:row.status,created_at:row.created_at};if(store==='supplier_ledger_summary'||store==='supplier_payment_statement')return {_local_key:row._local_key,branch_id:row.branch_id,updated_at:row.updated_at};return {id:row.id,branch_id:row.branch_id,updated_at:row.updated_at};}
 async function seal(store,row,key=encryptionKey){const full=keyRecord(store,clone(row));if(!key){const saved=await api.getMeta('local_encryption_v1');if(saved?.value)throw Error('Offline database is locked. Unlock before saving local changes.');return full;}const c=await enc(full,key);return {...keyMeta(store,full),__rahi_encrypted_v1:true,__iv:c.iv,__data:c.data};}
 async function reveal(row){return row?.__rahi_encrypted_v1?dec({iv:row.__iv,data:row.__data}):row;}
 async function rawAll(store){return runTx([store],'readonly',s=>request(s[store].getAll()));}
 async function unlockLocalData(pass){
  if(typeof pass!=='string'||pass.length<12)throw Error('Passphrase must contain at least 12 characters.');
  const saved=await api.getMeta('local_encryption_v1');
  if(saved?.value){const key=await deriveLocalKey(pass,un64(saved.value.salt));try{const v=await dec(saved.value.verifier,key);if(v.marker!=='RAHI-ELITE-LOCAL-DB-V1')throw Error();}catch(_){throw Error('Incorrect passphrase. Offline data was not changed.');}
   for(const n of [...TABLES,'outbox']){const rows=await rawAll(n);if(rows.some(r=>!r.__rahi_encrypted_v1))throw Error('Incomplete encryption migration detected. Local records are locked for safety.');}encryptionKey=key;return {migrated:false,encrypted:true};}
  const salt=crypto.getRandomValues(new Uint8Array(16)),key=await deriveLocalKey(pass,salt),verifier=await enc({marker:'RAHI-ELITE-LOCAL-DB-V1'},key),names=[...TABLES,'outbox'],raw={},encrypted={};
  for(const n of names){raw[n]=await rawAll(n);encrypted[n]=await Promise.all(raw[n].map(r=>seal(n,r,key)));}
  const config={salt:b64(salt),verifier,algorithm:'AES-GCM-256',kdf:'PBKDF2-SHA-256',iterations:310000,version:1,created_at:new Date().toISOString()};
  await runTx([...names,'sync_meta'],'readwrite',stores=>{for(const n of names){stores[n].clear();encrypted[n].forEach(r=>stores[n].put(r));}stores.sync_meta.put({key:'local_encryption_v1',value:config,updated_at:new Date().toISOString()});});
  encryptionKey=key;return {migrated:true,encrypted:true,records:Object.values(raw).reduce((a,x)=>a+x.length,0)};
 }
 const uuid=()=>crypto.randomUUID?crypto.randomUUID():('xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replace(/[xy]/g,c=>{const r=Math.random()*16|0;return(c==='x'?r:(r&3|8)).toString(16);}));
 function open(){
  if(dbPromise)return dbPromise;
  dbPromise=new Promise((resolve,reject)=>{
   if(!('indexedDB' in window)){reject(new Error('IndexedDB is not supported in this browser.'));return;}
   const req=indexedDB.open(DB_NAME,DB_VERSION);
   req.onupgradeneeded=()=>{
    const d=req.result;
    for(const name of STORES)if(!d.objectStoreNames.contains(name)){
     const keyPath=name==='sync_meta'?'key':name==='outbox'?'mutation_id':(name==='supplier_ledger_summary'||name==='supplier_payment_statement'?'_local_key':'id');
     const store=d.createObjectStore(name,{keyPath});
     if(name==='outbox'){store.createIndex('status','status',{unique:false});store.createIndex('created_at','created_at',{unique:false});}
     if(TABLES.includes(name)){store.createIndex('branch_id','branch_id',{unique:false});store.createIndex('updated_at','updated_at',{unique:false});}
    }
   };
   req.onsuccess=()=>resolve(req.result);
   req.onerror=()=>reject(req.error||new Error('Could not open local database.'));
   req.onblocked=()=>reject(new Error('Local database upgrade is blocked by another tab.'));
  });
  return dbPromise;
 }
 function request(req){return new Promise((resolve,reject)=>{req.onsuccess=()=>resolve(req.result);req.onerror=()=>reject(req.error||new Error('IndexedDB request failed.'));});}
 async function runTx(names,mode,fn){
  const d=await open();
  return new Promise((resolve,reject)=>{
   const t=d.transaction(names,mode),stores={};names.forEach(n=>stores[n]=t.objectStore(n));
   let value;try{value=fn(stores,t);}catch(e){try{t.abort();}catch(_){}reject(e);return;}
   t.oncomplete=()=>resolve(value);t.onerror=()=>reject(t.error||new Error('Local transaction failed.'));t.onabort=()=>reject(t.error||new Error('Local transaction aborted.'));
  });
 }
 const keyRecord=(table,row)=>table==='supplier_ledger_summary'?{...row,_local_key:row._local_key||[row.supplier_id,row.currency||'PKR'].join('|')}:table==='supplier_payment_statement'?{...row,_local_key:row._local_key||[row.supplier_id,row.bill_id,row.entry_type,row.entry_date,row.debit||0,row.credit||0,row.notes||''].join('|')}:row;
 async function all(table){if(!TABLES.includes(table))throw new Error('Unsupported local table: '+table);return Promise.all((await rawAll(table)).map(reveal));}
 async function putMany(table,rows){if(!TABLES.includes(table))throw Error('Unsupported local table: '+table);const p=await Promise.all(rows.map(r=>seal(table,r)));return runTx([table],'readwrite',s=>{p.forEach(r=>s[table].put(r));});}
 async function replaceAll(table,rows){if(!TABLES.includes(table))throw Error('Unsupported local table: '+table);const p=await Promise.all(rows.map(r=>seal(table,r)));return runTx([table],'readwrite',s=>{s[table].clear();p.forEach(r=>s[table].put(r));});}
 async function cacheRows(table,rows){
  if(!TABLES.includes(table)||!rows?.length)return;
  const existing=await all(table),keyOf=r=>(table==='supplier_ledger_summary'||table==='supplier_payment_statement')?keyRecord(table,r)._local_key:r.id;
  const map=new Map(existing.map(r=>[keyOf(r),r]));
  for(const incoming of rows){const key=keyOf(incoming);if(key==null)continue;map.set(key,{...(map.get(key)||{}),...clone(incoming)});}
  await putMany(table,[...map.values()]);
 }
 async function cacheOnlineRows(table,rows,ops){
  if(!TABLES.includes(table)||!Array.isArray(rows))return;
  const branchFilter=ops.find(o=>o.type==='eq'&&o.column==='branch_id');
  const transferOr=ops.find(o=>o.type==='or'&&/^from_branch_id\.eq\.([A-Za-z0-9_-]+),to_branch_id\.eq\.\1$/i.test(o.expression||''));
  const transferBranch=transferOr?.expression.match(/^from_branch_id\.eq\.([A-Za-z0-9_-]+),to_branch_id\.eq\.\1$/i)?.[1]||null;
  const branchScoped=!!branchFilter&&ops.every(o=>o.type==='select'||o.type==='order'||(o.type==='eq'&&o.column==='branch_id'));
  const transferScoped=table==='branch_transfers'&&!!transferBranch&&ops.every(o=>o.type==='select'||o.type==='or');
  const full=ops.every(o=>o.type==='select'||o.type==='order');
  if(!branchScoped&&!transferScoped&&!full){await cacheRows(table,rows);return;}
  const scopeBranch=branchScoped?branchFilter.value:transferScoped?transferBranch:null;
  const pending=await api.pending();
  const dirty=pending.some(m=>{
   if(m.kind==='table_mutation')return m.table===table&&(!scopeBranch||m.branch_id===scopeBranch);
   return Array.isArray(m.tables)&&m.tables.includes(table)&&(!scopeBranch||m.branch_ids?.includes(scopeBranch));
  });
  if(dirty){
   await cacheRows(table,rows);
   const pendingDeletes=pending.filter(m=>m.kind==='table_mutation'&&m.table===table&&m.operation==='delete'&&(!scopeBranch||m.branch_id===scopeBranch)).flatMap(m=>m.record_ids||[]);
   for(const id of pendingDeletes)await api.remove(table,id);
  }
  else if(branchScoped){const existing=await all(table),outside=existing.filter(row=>row.branch_id!==branchFilter.value);await replaceAll(table,[...outside,...rows]);}
  else if(transferScoped){const existing=await all(table),outside=existing.filter(row=>row.from_branch_id!==scopeBranch&&row.to_branch_id!==scopeBranch);await replaceAll(table,[...outside,...rows]);}
  else if(full)await replaceAll(table,rows);
  else await cacheRows(table,rows);
  if(scopeBranch)await api.setMeta('branch_cache:'+scopeBranch+':'+table,{complete:true,record_count:rows.length,updated_at:new Date().toISOString()});
 }
 async function enqueue(item){const row={...clone(item),mutation_id:item.mutation_id||('local-'+uuid()),status:'pending',created_at:item.created_at||new Date().toISOString(),attempts:0},p=await seal('outbox',row);await runTx(['outbox'],'readwrite',s=>request(s.outbox.put(p)));try{window.dispatchEvent(new Event('rahi-offline-queue-changed'));}catch(_){}return row;}
 const TABLE_MODULE={staff_tasks:'staff_tasks',service_operations:'bookings',travel_quotes:'bookings',agency_documents:'customers',customers:'customers',crm_leads:'customers',crm_followups:'customers',transactions:'transactions',bookings:'bookings',suppliers:'suppliers',invoices:'invoices',customer_payments:'customer_payments',customer_refunds:'customer_refunds',vouchers:'vouchers',supplier_bills:'supplier_bills',supplier_payments:'supplier_payments',cashbook_transfers:'cashbook',currency_exchange_rates:'currency_rates',tickets:'tickets',visas:'visas',umrah_groups:'umrah_cases',umrah_cases:'umrah_cases',umrah_pilgrims:'umrah_cases',umrah_arrangements:'umrah_cases'};
 async function localContext(client){
  const auth=await client?.auth?.getSession?.(),user=auth?.data?.session?.user;if(!user?.id)return null;
  const [profiles,memberships,permissionRows,branches]=await Promise.all([all('profiles'),all('branch_memberships'),all('branch_member_permissions'),all('branches')]);
  const uid=user.id,profile=profiles.find(x=>x.id===uid)||{},owner=String(profile.role||'').toLowerCase()==='owner';
  const assignedTaskIds=new Set((await all('staff_tasks')).filter(x=>x.assigned_to===uid).map(x=>x.id));
  const membershipFor=branch=>memberships.find(x=>x.user_id===uid&&x.branch_id===branch&&x.is_active!==false);
  const roleFor=branch=>owner?'owner':String(membershipFor(branch)?.role||'staff').toLowerCase();
  const can=(branch,module,action)=>{
   if(owner)return true;
   if(!membershipFor(branch))return false;
   const custom=permissionRows.find(x=>x.branch_id===branch&&x.user_id===uid)?.permissions?.[module]?.[action];
   if(typeof custom==='boolean')return custom;
   if(roleFor(branch)==='manager')return true;
   return ['customers','bookings','tickets','visas','umrah_cases'].includes(module)&&['view','add','edit'].includes(action);
  };
  return {uid,profile,owner,memberships,permissionRows,branches,roleFor,can,assignedTaskIds,allowed:new Set(owner?branches.map(x=>x.id):memberships.filter(x=>x.is_active!==false).map(x=>x.branch_id))};
 }
 function scopeRows(table,rows,ctx){
  if(ctx.owner)return rows;
  if(table==='profiles')return rows.filter(x=>x.id===ctx.uid);
  if(table==='branches')return rows.filter(x=>ctx.allowed.has(x.id));
  if(table==='branch_memberships')return rows.filter(x=>x.user_id===ctx.uid);
  if(table==='branch_member_permissions')return rows.filter(x=>x.user_id===ctx.uid&&ctx.allowed.has(x.branch_id));
  if(table==='backup_history')return [];
  if(table==='staff_tasks')return rows.filter(x=>x.branch_id&&ctx.allowed.has(x.branch_id)&&(ctx.can(x.branch_id,'staff_tasks','view')||x.assigned_to===ctx.uid));
  if(table==='staff_task_activity')return rows.filter(x=>x.branch_id&&ctx.allowed.has(x.branch_id)&&(ctx.can(x.branch_id,'staff_tasks','view')||ctx.assignedTaskIds?.has(x.task_id)));
  if(table==='branch_transfers')return rows.filter(x=>(ctx.allowed.has(x.from_branch_id)||ctx.allowed.has(x.to_branch_id))&&(ctx.roleFor(x.from_branch_id)==='manager'||ctx.roleFor(x.to_branch_id)==='manager'));
  if(table==='supplier_ledger_summary'||table==='supplier_payment_statement')return rows.filter(x=>ctx.supplierIds?.has(x.supplier_id)&&ctx.can(ctx.supplierBranches?.get(x.supplier_id),'suppliers','view'));
  const module=TABLE_MODULE[table];
  if(!module)return [];
  return rows.filter(x=>x.branch_id&&ctx.allowed.has(x.branch_id)&&(table==='transactions'?(ctx.can(x.branch_id,'transactions','view')||ctx.can(x.branch_id,'cashbook','view')):ctx.can(x.branch_id,module,'view')));
 }
 function assertLocalWrite(table,operation,row,ctx,isExisting=false){
  if(['supplier_ledger_summary','supplier_payment_statement'].includes(table))throw new Error('Ledger summary views are read-only.');
  if(table==='profiles'||table==='branches'||table==='branch_memberships'||table==='branch_member_permissions')if(!ctx.owner)throw new Error('Only the owner can change workspace and team settings offline.');
  if(table==='backup_history'){if(!ctx.owner||operation!=='insert'&&operation!=='upsert')throw new Error('Backup history is owner-only and append-only.');return;}
  if(table==='branch_transfers'){if(!ctx.owner)throw new Error('Branch transfer records can only be changed through the authorized transfer workflow.');return;}
  if(['profiles','branches','branch_memberships','branch_member_permissions'].includes(table))return;
  if(table==='staff_tasks'&&operation==='update'&&row?.assigned_to===ctx.uid&&!ctx.can(row.branch_id,'staff_tasks','edit'))return;
  const module=TABLE_MODULE[table],branch=row?.branch_id;
  if(!module||!branch)throw new Error('Offline permission could not be verified for this record. No changes were made.');
  const action=operation==='delete'?'delete':operation==='update'||(operation==='upsert'&&isExisting)?'edit':'add';
  if(!ctx.can(branch,module,action))throw new Error('You do not have '+action+' permission for '+module+' in this branch. No changes were made.');
 }
 const api={
  version:DB_VERSION,tables:TABLES.slice(),isUnlocked:()=>!!encryptionKey,unlock:unlockLocalData,lock:()=>{encryptionKey=null;},
  ready:async()=>{const d=await open();return {name:DB_NAME,version:d.version,stores:Array.from(d.objectStoreNames)};},
  all,put:async(table,row)=>putMany(table,[row]),putMany,replaceAll,cacheRows,cacheOnlineRows,
  remove:async(table,id)=>runTx([table],'readwrite',s=>request(s[table].delete(id))),
  clear:async(table)=>runTx([table],'readwrite',s=>request(s[table].clear())),
  enqueue,
  pending:async()=>Promise.all((await runTx(['outbox'],'readonly',s=>request(s.outbox.index('status').getAll('pending')))).map(reveal)),
  updateMutation:async(row)=>{const p=await seal('outbox',row);return runTx(['outbox'],'readwrite',s=>request(s.outbox.put(p)));},
  setMeta:async(key,value)=>runTx(['sync_meta'],'readwrite',s=>request(s.sync_meta.put({key,value,updated_at:new Date().toISOString()}))),
  getMeta:async(key)=>runTx(['sync_meta'],'readonly',s=>request(s.sync_meta.get(key))),
  cacheCoverage:async(branchId,tables)=>{const rows=await Promise.all(tables.map(async table=>({table,...((await api.getMeta('branch_cache:'+branchId+':'+table))?.value||{})})));return {complete:rows.every(x=>x.complete===true),tables:rows};},
  exportLocal:async()=>{const tables={};for(const name of TABLES)tables[name]=await all(name);return {app:'RAHI ELITE LEDGER',local_schema_version:DB_VERSION,exported_at:new Date().toISOString(),tables,outbox:await api.pending()};},
  query:async(table,ops,client)=>{
   if(!TABLES.includes(table))return {data:null,error:{message:'This module has no local store: '+table}};
   const write=ops.find(o=>['insert','upsert','update','delete'].includes(o.type));
   try{
    const ctx=await localContext(client);if(!ctx)return {data:null,error:{message:'Offline access requires a previously authenticated session.'}};
    if(!ctx.owner){const suppliers=await all('suppliers'),visible=suppliers.filter(x=>ctx.allowed.has(x.branch_id));ctx.supplierIds=new Set(visible.map(x=>x.id));ctx.supplierBranches=new Map(visible.map(x=>[x.id,x.branch_id]));}
    if(write){
     let changed=[],before=[];
     if(write.type==='insert'||write.type==='upsert'){
      const incoming=Array.isArray(write.value)?write.value:[write.value],existing=await all(table),map=new Map(existing.map(x=>[x.id,x])),conflict=(write.options?.onConflict||'id').split(',').map(x=>x.trim()).filter(Boolean);
      const rows=incoming.map(input=>{const prior=write.type==='upsert'?existing.find(row=>conflict.every(col=>String(row[col]??'')===String(input[col]??''))):null;before.push(prior?clone(prior):null);if(prior)assertLocalWrite(table,'update',prior,ctx,true);const id=input.id||prior?.id||uuid(),row={...(prior||{}),...clone(input),id,created_at:input.created_at||prior?.created_at||new Date().toISOString(),updated_at:new Date().toISOString()};assertLocalWrite(table,write.type,row,ctx,!!prior);return row;});
      rows.forEach(x=>map.set(x.id,{...(map.get(x.id)||{}),...x}));changed=rows;
     }else{
      const existing=scopeRows(table,await all(table),ctx),matched=existing.filter(row=>matches(row,ops));
      if(write.type==='update'&&table==='staff_tasks'&&matched.length&&!ctx.can(matched[0]?.branch_id,'staff_tasks','edit')&&(!matched.every(row=>row.assigned_to===ctx.uid)||Object.keys(write.value||{}).some(k=>!['status','updated_at'].includes(k))))throw new Error('Assigned staff may only update the status of their own tasks.');
      matched.forEach(row=>assertLocalWrite(table,write.type,row,ctx,true));before=matched.map(clone);
      if(write.type==='update'){changed=matched.map(row=>{const updated={...row,...clone(write.value),updated_at:new Date().toISOString()};assertLocalWrite(table,'update',updated,ctx,true);return updated;});}
      else{changed=matched;}
     }
     const mutation={mutation_id:'local-'+uuid(),kind:'table_mutation',table,operation:write.type,payload:clone(['insert','upsert'].includes(write.type)?changed:write.value),expected_records:before,options:clone(write.options||{}),record_ids:changed.map(row=>row.id||row._local_key),filters:ops.filter(o=>['eq','neq','gt','gte','lt','lte','is','not','match','in','or','filter'].includes(o.type)),branch_id:changed[0]?.branch_id||null,status:'pending',created_at:new Date().toISOString(),attempts:0};
     const encRows=write.type==='delete'?[]:await Promise.all(changed.map(row=>seal(table,row))),encMutation=await seal('outbox',mutation);
     await runTx([table,'outbox'],'readwrite',stores=>{if(write.type==='delete')changed.forEach(row=>stores[table].delete(row.id||row._local_key));else encRows.forEach(row=>stores[table].put(row));stores.outbox.put(encMutation);});
     try{window.dispatchEvent(new Event('rahi-offline-queue-changed'));}catch(_){}
     return shape(changed,ops);
    }
    let rows=scopeRows(table,await all(table),ctx);rows=rows.filter(row=>matches(row,ops));
    const order=ops.filter(o=>o.type==='order');for(let i=order.length-1;i>=0;i--){const o=order[i];rows.sort((a,b)=>{const av=a[o.column],bv=b[o.column];const cmp=av==null?(bv==null?0:-1):bv==null?1:(String(av).localeCompare(String(bv),undefined,{numeric:true}));return o.ascending?cmp:-cmp;});}
    const range=ops.find(o=>o.type==='range');if(range)rows=rows.slice(range.from,range.to+1);const limit=ops.find(o=>o.type==='limit');if(limit)rows=rows.slice(0,limit.count);
    return shape(rows,ops);
   }catch(e){return {data:null,error:{message:e.message||String(e)}};}
  },
  outbox:async()=>Promise.all((await rawAll('outbox')).map(reveal)),
  syncOutbox:async(client)=>{
   if(!navigator.onLine)return {synced:0,pending:0,conflicts:0,failed:0,offline:true};
   const auth=await client.auth.getSession(),uid=auth?.data?.session?.user?.id;if(!uid)return {error:'Authentication required'};
   const rows=(await api.outbox()).filter(x=>x.status==='pending').sort((a,b)=>String(a.created_at).localeCompare(String(b.created_at)));
   let synced=0,conflicts=0,failed=0,pendingCount=0;
   const stable=value=>{if(value===null||typeof value!=='object')return JSON.stringify(value);if(Array.isArray(value))return '['+value.map(stable).join(',')+']';return '{'+Object.keys(value).sort().map(k=>JSON.stringify(k)+':'+stable(value[k])).join(',')+'}';};
   const verify=async(table,id,expected)=>{const check=await client.from(table).select('*').eq('id',id).maybeSingle();if(check.error)throw check.error;if(expected===null){if(check.data)throw new Error('Server still contains a record expected to be deleted.');return;}if(!check.data)throw new Error('Server did not return the saved record after synchronization.');for(const key of Object.keys(expected))if(stable(check.data[key])!==stable(expected[key]))throw new Error('Server verification mismatch for '+table+'.'+key);};
   const network=e=>isNetworkError(e)||/timeout|temporarily unavailable|connection reset|502|503|504/i.test(String(e?.message||e));
   for(const item of rows){
    if(!navigator.onLine){pendingCount++;break;}
    if(item.next_retry_at&&new Date(item.next_retry_at).getTime()>Date.now()){pendingCount++;continue;}
    try{
     if(item.kind==='table_mutation'){
      const table=item.table,ids=item.record_ids||[],payload=Array.isArray(item.payload)?item.payload:[item.payload],expected=item.expected_records||[];
      if(!TABLES.includes(table)||['profiles','branches','branch_memberships','branch_member_permissions','backup_history','branch_transfers','supplier_ledger_summary','supplier_payment_statement'].includes(table))throw new Error('This table is not allowed for automatic offline replay; owner review is required.');
      let conflict=null,alreadyApplied=new Set(),toInsert=[];
      for(let i=0;i<ids.length;i++){
       const id=ids[i],prior=expected[i]??null,desired=payload[i]??null;
       const currentRes=await client.from(table).select('*').eq('id',id).maybeSingle();
       if(currentRes.error)throw currentRes.error;
       const current=currentRes.data;
       if((item.operation==='insert'||item.operation==='upsert')&&!prior){
        if(current){if(stable(current)===stable(desired))alreadyApplied.add(id);else conflict={record_id:id,server:current,local:desired};}
        else toInsert.push(desired);
        if(conflict)break;
        continue;
       }
       if(!prior){conflict={record_id:id,reason:'Missing original server snapshot'};break;}
       if(!current||stable(current)!==stable(prior)){conflict={record_id:id,server:current||null,base:prior,local:item.operation==='delete'?null:(item.operation==='update'?{...prior,...item.payload}:desired)};break;}
      }
      if(conflict){item.status='conflict';item.conflict=conflict;item.updated_at=new Date().toISOString();await api.updateMutation(item);conflicts++;continue;}
      if(item.operation==='delete'){
       for(const id of ids){const res=await client.from(table).delete().eq('id',id);if(res.error)throw res.error;await verify(table,id,null);}
      }else if(item.operation==='update'){
       for(let i=0;i<ids.length;i++){const res=await client.from(table).update(item.payload).eq('id',ids[i]);if(res.error)throw res.error;await verify(table,ids[i],item.payload);}
      }else if(item.operation==='upsert'){
       for(let i=0;i<ids.length;i++)if(expected[i]){const res=await client.from(table).update(payload[i]).eq('id',ids[i]);if(res.error)throw res.error;await verify(table,ids[i],payload[i]);}
       if(toInsert.length){const res=await client.from(table).upsert(toInsert,item.options||{});if(res.error)throw res.error;for(const record of toInsert)await verify(table,record.id,record);}
      }else if(toInsert.length){
       const res=await client.from(table).insert(toInsert);if(res.error)throw res.error;for(const record of toInsert)await verify(table,record.id,record);
      }
      item.status='synced';item.synced_at=new Date().toISOString();item.server_verified=true;await api.updateMutation(item);synced++;
     }else if(item.kind==='rpc'){
      const idempotent=['receive_customer_payment','refund_customer_payment','pay_supplier_bill','create_cashbook_transfer_idempotent','v11_request_branch_transfer_idempotent','v11_approve_branch_transfer','v11_complete_branch_transfer_idempotent'];
      if(idempotent.includes(item.rpc_name)){
       if(!item.payload?.p_request_id&&!item.payload?.p_transfer_id)throw new Error('Queued accounting action has no server-enforced idempotency key.');
       const result=await client.rpc(item.rpc_name,item.payload);if(result.error)throw result.error;
       item.server_result=result.data;
      }else{
       const direct=['create_cashbook_entry','create_supplier_bill','create_v11_voucher'];
       if(!direct.includes(item.rpc_name)||!Array.isArray(item.local_records)||!item.local_records.length)throw new Error('This queued accounting action requires a server idempotency RPC and remains preserved for owner review.');
       const expected=item.expected_records||[],changes=[];
       for(let i=0;i<item.local_records.length;i++){
        const entry=item.local_records[i],table=entry.table,record=entry.record,prior=expected[i]??null;
        if(!['transactions','supplier_bills','vouchers'].includes(table))throw new Error('Restricted accounting table in offline replay.');
        const currentRes=await client.from(table).select('*').eq('id',record.id).maybeSingle();if(currentRes.error)throw currentRes.error;
        const current=currentRes.data;
        if(prior){if(!current||stable(current)!==stable(prior)){if(current&&stable(current)===stable(record))continue;throw Object.assign(new Error('Server record changed since offline snapshot; conflict preserved.'),{conflict:{record_id:record.id,table,server:current||null,base:prior,local:record}});}changes.push({table,record,operation:'update'});}
        else if(current){if(stable(current)!==stable(record))throw Object.assign(new Error('Server record ID already exists with different content; conflict preserved.'),{conflict:{record_id:record.id,table,server:current,base:null,local:record}});}
        else changes.push({table,record,operation:'insert'});
       }
       for(const change of changes){const res=change.operation==='update'?await client.from(change.table).update(change.record).eq('id',change.record.id):await client.from(change.table).insert(change.record);if(res.error)throw res.error;await verify(change.table,change.record.id,change.record);}
      }
      item.status='synced';item.synced_at=new Date().toISOString();item.server_verified=true;await api.updateMutation(item);synced++;
     }else throw new Error('Unknown queued operation; preserved for review.');
    }catch(e){
     if(e?.conflict){item.status='conflict';item.conflict=e.conflict;item.updated_at=new Date().toISOString();await api.updateMutation(item);conflicts++;continue;}
     if(network(e)){item.attempts=(item.attempts||0)+1;item.last_error=String(e.message||e);item.next_retry_at=new Date(Date.now()+Math.min(300000,1000*Math.pow(2,Math.min(item.attempts,8)))).toISOString();await api.updateMutation(item);pendingCount++;break;}
     item.status='failed';item.last_error=String(e.message||e);item.updated_at=new Date().toISOString();await api.updateMutation(item);failed++;
    }
   }
   try{window.dispatchEvent(new Event('rahi-offline-queue-changed'));}catch(_){}
   return {synced,pending:(await api.pending()).length,conflicts,failed};
  },
  resolveConflict:async(mutationId,choice,client)=>{
   const ctx=await localContext(client);if(!ctx?.owner)throw new Error('Only the owner can resolve offline sync conflicts.');
   if(!['server','local'].includes(choice))throw new Error('Choose the server or local version.');
   const item=(await api.outbox()).find(x=>x.mutation_id===mutationId);
   if(!item||item.status!=='conflict'||!item.conflict)throw new Error('Conflict is no longer available.');
   const c=item.conflict,table=c.table||item.table,id=c.record_id,server=c.server||null;
   if(!TABLES.includes(table)||!id)throw new Error('Conflict record could not be identified.');
   if(choice==='server'){
    if(server)await api.put(table,server);else await api.remove(table,id);
    item.status='resolved_server';item.resolved_at=new Date().toISOString();
   }else{
    if(item.kind==='table_mutation'){
     const index=(item.record_ids||[]).indexOf(id);if(index<0)throw new Error('Queued record could not be identified.');
     item.expected_records=item.expected_records||[];
     if(server){item.expected_records[index]=server;if(item.operation!=='delete'){item.operation='update';item.payload=clone(c.local||item.payload);}}
     else if(c.local){item.operation='insert';item.payload=[clone(c.local)];item.expected_records=[null];item.record_ids=[id];}
     else{item.status='resolved_server';item.resolved_at=new Date().toISOString();}
    }else{
     const index=(item.local_records||[]).findIndex(x=>x.table===table&&x.record?.id===id);if(index<0)throw new Error('Queued accounting record could not be identified.');
     item.expected_records=item.expected_records||[];item.expected_records[index]=server;
    }
    if(item.status!=='resolved_server'){item.status='pending';item.conflict=null;item.attempts=0;delete item.next_retry_at;delete item.last_error;}
   }
   await api.updateMutation(item);try{window.dispatchEvent(new Event('rahi-offline-queue-changed'));}catch(_){}
   return {status:item.status};
  },
  syncSummary:async()=>{const saved=await api.getMeta('local_encryption_v1');if(saved?.value&&!encryptionKey)return {locked:true,pending:0,synced:0,conflicts:0,failed:0};const rows=await api.outbox();return {locked:false,pending:rows.filter(x=>x.status==='pending').length,synced:rows.filter(x=>x.status==='synced').length,conflicts:rows.filter(x=>x.status==='conflict').length,failed:rows.filter(x=>x.status==='failed').length};},
  refreshSupplierViews:async()=>{
   const [suppliers,bills,payments]=await Promise.all([all('suppliers'),all('supplier_bills'),all('supplier_payments')]);
   const summaries=[],statement=[];
   for(const supplier of suppliers){
    const ownBills=bills.filter(b=>b.supplier_id===supplier.id),currencies=[...new Set(ownBills.map(b=>b.currency||'PKR'))];
    if(!currencies.length)currencies.push('PKR');
    for(const cur of currencies){const rows=ownBills.filter(b=>(b.currency||'PKR')===cur);summaries.push({_local_key:[supplier.id,cur].join('|'),supplier_id:supplier.id,supplier_name:supplier.name,phone:supplier.phone,service:supplier.service,currency:cur,total_bills:rows.reduce((n,b)=>n+Number(b.total_amount||0),0),total_paid:rows.reduce((n,b)=>n+Number(b.paid_amount||0),0),outstanding_balance:rows.reduce((n,b)=>n+Number(b.total_amount||0)-Number(b.paid_amount||0),0),total_bill_count:rows.length});}
    for(const bill of ownBills)statement.push({_local_key:[supplier.id,bill.id,'BILL',bill.bill_date,bill.total_amount,0].join('|'),entry_id:bill.id,supplier_id:supplier.id,supplier_name:supplier.name,bill_id:bill.id,bill_no:bill.bill_no,entry_date:bill.bill_date,entry_type:'BILL',debit:Number(bill.total_amount||0),credit:0,currency:bill.currency||'PKR',notes:bill.notes||null});
    for(const payment of payments.filter(p=>p.supplier_id===supplier.id)){const bill=ownBills.find(b=>b.id===payment.bill_id);if(bill)statement.push({_local_key:[supplier.id,payment.id,'PAYMENT',payment.payment_date,0,payment.amount].join('|'),entry_id:payment.id,supplier_id:supplier.id,supplier_name:supplier.name,bill_id:bill.id,bill_no:bill.bill_no,entry_date:payment.payment_date,entry_type:'PAYMENT',debit:0,credit:Number(payment.amount||0),currency:payment.currency||bill.currency||'PKR',notes:payment.notes||null});}
   }
   await api.replaceAll('supplier_ledger_summary',summaries);await api.replaceAll('supplier_payment_statement',statement);
   return {summaries:summaries.length,statement:statement.length};
  },
  localRpc:async(name,args,client)=>{
   const fail=message=>({data:null,error:{message}});
   try{
    const auth=await client.auth.getSession(),user=auth?.data?.session?.user;
    if(!user?.id)return fail('Offline access requires a previously authenticated session. No changes were made.');
    const uid=user.id,now=new Date().toISOString(),today=now.slice(0,10),id=uuid(),a=args||{};
    const [profiles,memberships,permissionRows,branches]=await Promise.all([all('profiles'),all('branch_memberships'),all('branch_member_permissions'),all('branches')]);
    const profile=profiles.find(x=>x.id===uid)||{},owner=String(profile.role||'').toLowerCase()==='owner';
    const membershipFor=branch=>memberships.find(x=>x.user_id===uid&&x.branch_id===branch&&x.is_active!==false);
    const roleFor=branch=>owner?'owner':String(membershipFor(branch)?.role||'staff').toLowerCase();
    const can=(branch,module,action)=>{
     if(owner)return true;
     if(!membershipFor(branch))return false;
     const role=roleFor(branch),custom=permissionRows.find(x=>x.branch_id===branch&&x.user_id===uid)?.permissions?.[module]?.[action];
     if(typeof custom==='boolean')return custom;
     if(role==='manager')return true;
     return ['customers','bookings','tickets','visas','umrah_cases'].includes(module)&&['view','add','edit'].includes(action);
    };
    const active=id=>branches.some(x=>x.id===id&&x.is_active!==false);
    const rpcQueue=(rpcName,rpcArgs)=>({mutation_id:'local-'+uuid(),kind:'rpc',rpc_name:rpcName,payload:clone(rpcArgs),status:'pending',created_at:now,attempts:0});
    const commit=async(records,rpcName,rpcArgs,result)=>{
     const names=[...new Set([...records.map(x=>x.table),'outbox'])];
     const q=rpcQueue(rpcName,rpcArgs);q.tables=[...new Set([...records.map(x=>x.table),...(['create_supplier_bill','pay_supplier_bill'].includes(rpcName)?['supplier_ledger_summary','supplier_payment_statement']:[])])];q.local_records=records.map(x=>({table:x.table,record:clone(x.row)}));q.expected_records=await Promise.all(records.map(async x=>{const prior=(await all(x.table)).find(r=>r.id===x.row.id);return prior?clone(prior):null;}));q.branch_ids=[...new Set(records.flatMap(x=>[x.row.branch_id,x.row.from_branch_id,x.row.to_branch_id].filter(Boolean)))];
     const encRecords=await Promise.all(records.map(async x=>({table:x.table,row:await seal(x.table,x.row)}))),encQueue=await seal('outbox',q);
     await runTx(names,'readwrite',stores=>{encRecords.forEach(x=>stores[x.table].put(x.row));stores.outbox.put(encQueue);});
     try{window.dispatchEvent(new Event('rahi-offline-queue-changed'));}catch(_){}
     return {data:result,error:null};
    };
    const tx=(type,amount,currency,date,description,category,branch,extra={})=>({id:uuid(),type,amount,currency,transaction_date:date||today,description,category,branch_id:branch,account_type:'cash',account_name:'Cash in Hand',created_at:now,...extra});
    const amount=n=>{const v=Number(n);if(!Number.isFinite(v)||v<=0||Math.round(v*100)!==v*100)throw new Error('Amount must be positive and have at most two decimal places.');return Number(v.toFixed(2));};
    const currency=v=>{const x=String(v||'PKR').toUpperCase();if(!['PKR','SAR','USD'].includes(x))throw new Error('Unsupported currency.');return x;};
    if(name==='create_cashbook_entry'){
     const branch=a.p_branch_id,amt=amount(a.p_amount),cur=currency(a.p_currency);
     if(!can(branch,'cashbook','add'))throw new Error('Cashbook permission required.');
     if(!['Income','Expense'].includes(a.p_entry_type)||!['cash','bank'].includes(a.p_account_type)||!String(a.p_description||'').trim())throw new Error('Invalid cashbook entry details.');
     if(a.p_account_type==='bank'&&!String(a.p_account_name||'').trim())throw new Error('Bank account name is required.');
     const row=tx(a.p_entry_type,amt,cur,a.p_date,String(a.p_description).trim(),a.p_category||null,branch,{account_type:a.p_account_type,account_name:a.p_account_type==='cash'?'Cash in Hand':a.p_account_name,payment_method:a.p_payment_method||null,reference:a.p_reference||null});
     return commit([{table:'transactions',row}],name,a,row.id);
    }
    if(name==='create_cashbook_transfer'){
     const branch=a.p_branch_id,amt=amount(a.p_amount),cur=currency(a.p_currency),fromType=a.p_from_type,toType=a.p_to_type;
     if(!can(branch,'cashbook','add'))throw new Error('Cashbook permission required.');
     const fromName=fromType==='cash'?'Cash in Hand':String(a.p_from_name||'').trim(),toName=toType==='cash'?'Cash in Hand':String(a.p_to_name||'').trim();
     if(!['cash','bank'].includes(fromType)||!['cash','bank'].includes(toType)||!fromName||!toName||(fromType===toType&&fromName.toLowerCase()===toName.toLowerCase()))throw new Error('Choose two different valid accounts.');
     const row={id,branch_id:branch,transfer_date:a.p_date||today,amount:amt,currency:cur,from_account_type:fromType,from_account_name:fromName,to_account_type:toType,to_account_name:toName,reference:a.p_reference||null,notes:a.p_notes||null,created_by:uid,created_at:now};
     const out=tx('Expense',amt,cur,a.p_date,'Transfer to '+toName,'Cash/Bank Transfer',branch,{account_type:fromType,account_name:fromName,reference:a.p_reference||null,cashbook_transfer_id:id});
     const inc=tx('Income',amt,cur,a.p_date,'Transfer from '+fromName,'Cash/Bank Transfer',branch,{account_type:toType,account_name:toName,reference:a.p_reference||null,cashbook_transfer_id:id});
     return commit([{table:'cashbook_transfers',row},{table:'transactions',row:out},{table:'transactions',row:inc}],'create_cashbook_transfer_idempotent',{...a,p_request_id:id,p_expense_transaction_id:out.id,p_income_transaction_id:inc.id},id);
    }
    if(name==='create_supplier_bill'){
     const supplier=(await all('suppliers')).find(x=>x.id===a.p_supplier_id);if(!supplier)throw new Error('Supplier not found.');
     if(!can(supplier.branch_id,'supplier_bills','add'))throw new Error('Supplier bill permission required.');
     const amt=amount(a.p_amount),cur=currency(a.p_currency);
     const row={id,supplier_id:supplier.id,branch_id:supplier.branch_id,bill_no:String(a.p_bill_no||'').trim()||null,bill_type:'regular',bill_date:a.p_bill_date||today,total_amount:amt,paid_amount:0,currency:cur,status:'Pending',notes:a.p_notes||null,created_by:uid,created_at:now};
     const result=await commit([{table:'supplier_bills',row}],name,a,{success:true,bill_id:id,branch_id:supplier.branch_id});await api.refreshSupplierViews();return result;
    }
    if(name==='pay_supplier_bill'){
     const bill=(await all('supplier_bills')).find(x=>x.id===a.p_bill_id);if(!bill)throw new Error('Supplier bill not found.');
     if(!a.p_request_id)throw new Error('Payment request ID required.');
     if(!can(bill.branch_id,'supplier_payments','add'))throw new Error('Supplier payment permission required.');
     const old=(await all('supplier_payments')).find(x=>x.idempotency_key===a.p_request_id);
     if(old)return {data:{payment_id:old.id,transaction_id:old.transaction_id,duplicate:true},error:null};
     const amt=amount(a.p_amount),balance=Number(bill.total_amount)-Number(bill.paid_amount||0);if(amt>balance)throw new Error('Payment exceeds outstanding balance.');
     const cur=currency(bill.currency),transaction=tx('Expense',amt,cur,a.p_payment_date,'Payment for supplier bill '+(bill.bill_no||bill.id),'Supplier Payment',bill.branch_id,{transfer_id:null});
     const payment={id:uuid(),supplier_id:bill.supplier_id,bill_id:bill.id,amount:amt,currency:cur,payment_date:a.p_payment_date||today,payment_method:a.p_payment_method||null,reference:a.p_reference||null,notes:a.p_notes||null,transaction_id:transaction.id,created_by:uid,idempotency_key:a.p_request_id,branch_id:bill.branch_id,created_at:now};
     const updated={...bill,paid_amount:Number(bill.paid_amount||0)+amt,status:Number(bill.paid_amount||0)+amt>=Number(bill.total_amount)?'Paid':'Partial'};
     const result=await commit([{table:'transactions',row:transaction},{table:'supplier_payments',row:payment},{table:'supplier_bills',row:updated}],name,a,{payment_id:payment.id,transaction_id:transaction.id,duplicate:false});await api.refreshSupplierViews();return result;
    }
    if(name==='receive_customer_payment'){
     if(!a.p_request_id)throw new Error('Payment request ID required.');
     const old=(await all('customer_payments')).find(x=>x.idempotency_key===a.p_request_id);if(old)return {data:{payment_id:old.id,transaction_id:old.transaction_id,duplicate:true},error:null};
     const invoice=(await all('invoices')).find(x=>x.id===a.p_invoice_id);if(!invoice)throw new Error('Invoice not found.');
     if(!can(invoice.branch_id,'customer_payments','add'))throw new Error('Customer payment permission required.');
     const amt=amount(a.p_amount),balance=Number(invoice.amount||0)-Number(invoice.paid||0);if(amt>balance)throw new Error('Payment exceeds outstanding balance.');
     const cur=currency(invoice.currency),newPaid=Number(invoice.paid||0)+amt;
     const transaction=tx('Income',amt,cur,a.p_payment_date,'Payment received for invoice '+invoice.invoice_no,'Customer Payment',invoice.branch_id,{customer_id:invoice.customer_id,booking_id:invoice.booking_id||null});
     const payment={id:uuid(),customer_id:invoice.customer_id,invoice_id:invoice.id,amount:amt,currency:cur,payment_date:a.p_payment_date||today,payment_method:a.p_payment_method||null,reference:a.p_reference||null,notes:a.p_notes||null,transaction_id:transaction.id,created_by:uid,branch_id:invoice.branch_id,idempotency_key:a.p_request_id,created_at:now};
     const updated={...invoice,paid:newPaid,status:newPaid>=Number(invoice.amount||0)?'Paid':newPaid>0?'Partial':'Pending'};
     return commit([{table:'transactions',row:transaction},{table:'customer_payments',row:payment},{table:'invoices',row:updated}],name,a,{payment_id:payment.id,transaction_id:transaction.id,duplicate:false});
    }
    if(name==='refund_customer_payment'){
     if(!a.p_request_id)throw new Error('Refund request ID required.');
     const old=(await all('customer_refunds')).find(x=>x.idempotency_key===a.p_request_id);if(old)return {data:{refund_id:old.id,duplicate:true},error:null};
     const payment=(await all('customer_payments')).find(x=>x.id===a.p_payment_id);if(!payment)throw new Error('Customer payment not found.');
     if(!can(payment.branch_id,'customer_refunds','add'))throw new Error('Customer refund permission required.');
     const invoice=(await all('invoices')).find(x=>x.id===payment.invoice_id);if(!invoice)throw new Error('Related invoice not found.');
     const refunds=(await all('customer_refunds')).filter(x=>x.payment_id===payment.id),refunded=refunds.reduce((n,x)=>n+Number(x.amount||0),0),amt=amount(a.p_amount);
     if(amt>Number(payment.amount)-refunded||amt>Number(invoice.paid||0))throw new Error('Refund exceeds the unrefunded payment or invoice paid balance.');
     const cur=currency(payment.currency),newPaid=Math.max(0,Number(invoice.paid||0)-amt);
     const transaction=tx('Expense',amt,cur,a.p_refund_date,'Refund for invoice '+(invoice.invoice_no||invoice.id),'Customer Refund',payment.branch_id,{customer_id:payment.customer_id,booking_id:invoice.booking_id||null});
     const refund={id:uuid(),customer_id:payment.customer_id,invoice_id:payment.invoice_id,payment_id:payment.id,amount:amt,currency:cur,refund_date:a.p_refund_date||today,payment_method:a.p_payment_method||null,reference:a.p_reference||null,notes:a.p_notes||null,transaction_id:transaction.id,idempotency_key:a.p_request_id,branch_id:payment.branch_id,created_by:uid,created_at:now};
     const updated={...invoice,paid:newPaid,status:newPaid>=Number(invoice.amount||0)?'Paid':newPaid>0?'Partial':'Pending'};
     return commit([{table:'transactions',row:transaction},{table:'customer_refunds',row:refund},{table:'invoices',row:updated}],name,a,{refund_id:refund.id,transaction_id:transaction.id,duplicate:false});
    }
    if(name==='create_v11_voucher'){
     const branch=a.p_branch_id;if(!can(branch,'vouchers','add'))throw new Error('Voucher permission required.');
     const amt=amount(a.p_amount),cur=currency(a.p_currency),type=a.p_voucher_type,narration=String(a.p_narration||'').trim();
     if(!['Payment Voucher','Receipt Voucher','Journal Voucher','Expense Voucher'].includes(type)||!narration)throw new Error('Invalid voucher details.');
     if(type==='Journal Voucher'&&(!a.p_debit_account||!a.p_credit_account||a.p_debit_account===a.p_credit_account))throw new Error('Journal voucher requires different debit and credit accounts.');
     const txType=['Payment Voucher','Expense Voucher'].includes(type)?'Expense':type==='Receipt Voucher'?'Income':null;
     const transaction=txType?tx(txType,amt,cur,a.p_voucher_date,(a.p_party_name?String(a.p_party_name)+' — ':'')+narration,type,branch):null;
     const row={id,voucher_no:'PENDING-OFFLINE',branch_id:branch,voucher_type:type,voucher_date:a.p_voucher_date||today,amount:amt,currency:cur,party_name:a.p_party_name||null,narration,debit_account:a.p_debit_account||null,credit_account:a.p_credit_account||null,payment_method:a.p_payment_method||null,reference:a.p_reference||null,transaction_id:transaction?.id||null,created_by:uid,created_at:now};
     const records=[{table:'vouchers',row}];if(transaction)records.push({table:'transactions',row:transaction});
     return commit(records,name,a,row);
    }
    if(name==='v11_request_branch_transfer'){
     const from=a.p_from_branch_id,to=a.p_to_branch_id,amt=amount(a.p_amount),cur=currency(a.p_currency);
     if(!from||!to||from===to||!(owner||roleFor(from)==='manager')||!active(to))throw new Error('Source branch manager or owner and active destination branch are required.');
     const row={id,from_branch_id:from,to_branch_id:to,amount:amt,currency:cur,transfer_date:a.p_transfer_date||today,status:'pending',notes:a.p_notes||null,requested_by:uid,created_at:now,updated_at:now};
     return commit([{table:'branch_transfers',row}],'v11_request_branch_transfer_idempotent',{...a,p_transfer_id:id},{success:true,transfer_id:id,status:'pending'});
    }
    if(['v11_approve_branch_transfer','v11_complete_branch_transfer'].includes(name)){
     const transfer=(await all('branch_transfers')).find(x=>x.id===a.p_transfer_id);if(!transfer)throw new Error('Transfer not found.');
     const approve=name==='v11_approve_branch_transfer';
     if(approve){if(!(owner||roleFor(transfer.to_branch_id)==='manager')||transfer.status!=='pending')throw new Error('Destination manager approval is required for a pending transfer.');
      const updated={...transfer,status:'approved',approved_by:uid,updated_at:now};return commit([{table:'branch_transfers',row:updated}],name,a,{success:true,transfer_id:transfer.id,status:'approved'});
     }
     if(!(owner||roleFor(transfer.from_branch_id)==='manager')||transfer.status!=='approved')throw new Error('Source manager approval and an approved transfer are required.');
     const existing=(await all('transactions')).filter(x=>x.transfer_id===transfer.id);if(existing.length)throw new Error('Transfer ledger entries already exist.');
     const expense=tx('Expense',Number(transfer.amount),transfer.currency,transfer.transfer_date,'Transfer sent to branch '+transfer.to_branch_id,'Branch Transfer',transfer.from_branch_id,{transfer_id:transfer.id});
     const income=tx('Income',Number(transfer.amount),transfer.currency,transfer.transfer_date,'Transfer received from branch '+transfer.from_branch_id,'Branch Transfer',transfer.to_branch_id,{transfer_id:transfer.id});
     const updated={...transfer,status:'completed',completed_by:uid,updated_at:now};
     return commit([{table:'transactions',row:expense},{table:'transactions',row:income},{table:'branch_transfers',row:updated}],'v11_complete_branch_transfer_idempotent',{...a,p_expense_transaction_id:expense.id,p_income_transaction_id:income.id},{success:true,transfer_id:transfer.id,expense_transaction_id:expense.id,income_transaction_id:income.id,status:'completed'});
    }
    if(name==='restore_v11_branch_transfer_record'||name==='restore_v11_voucher_record'||name==='restore_customer_refund_record'){
     const table=name==='restore_v11_branch_transfer_record'?'branch_transfers':name==='restore_v11_voucher_record'?'vouchers':'customer_refunds',row=clone(a.p_record);
     if(!row?.id)throw new Error('Restore record is missing its ID.');
     if(!owner)throw new Error('Only the owner can restore financial records offline.');
     return commit([{table,row}],name,a,{success:true,id:row.id});
    }
    return fail('This operation is not available offline yet. No changes were made.');
   }catch(e){return {data:null,error:{message:e?.message||String(e)}};}
  },
  wrapClient(client){
   const from=table=>makeQuery(client.from(table),table,[],client);
   return new Proxy(client,{get(target,prop){if(prop==='from')return from;if(prop==='rpc')return (...args)=>{if(!navigator.onLine)return api.localRpc(args[0],args[1],target);return target.rpc(...args).then(result=>result?.error&&isNetworkError(result.error)?api.localRpc(args[0],args[1],target):result,error=>isNetworkError(error)?api.localRpc(args[0],args[1],target):Promise.reject(error));};return Reflect.get(target,prop,target);}});
  }
 };
 function isNetworkError(error){const message=String(error?.message||error||'').toLowerCase();return error instanceof TypeError||error?.status===0||/failed to fetch|fetch failed|networkerror|network request failed|load failed|connection refused|internet disconnected|offline/.test(message);}
 function compareFilter(row,column,operator,value){const actual=row[column];if(operator==='eq')return String(actual??'')===String(value??'');if(operator==='neq')return String(actual??'')!==String(value??'');if(operator==='gt')return actual!=null&&actual>value;if(operator==='gte')return actual!=null&&actual>=value;if(operator==='lt')return actual!=null&&actual<value;if(operator==='lte')return actual!=null&&actual<=value;if(operator==='is')return value==='null'?actual==null:String(actual)===String(value);return false;}
 function matches(row,ops){
  return ops.every(o=>{
   if(o.type==='eq')return compareFilter(row,o.column,'eq',o.value);
   if(o.type==='neq'||o.type==='gt'||o.type==='gte'||o.type==='lt'||o.type==='lte')return compareFilter(row,o.column,o.type,o.value);
   if(o.type==='is')return o.value===null?row[o.column]==null:row[o.column]===o.value;
   if(o.type==='not')return o.operator==='is'&&o.value===null?row[o.column]!=null:o.operator==='eq'?compareFilter(row,o.column,'neq',o.value):true;
   if(o.type==='match')return Object.entries(o.value||{}).every(([k,v])=>compareFilter(row,k,'eq',v));
   if(o.type==='filter')return compareFilter(row,o.column,o.operator,o.value);
   if(o.type==='in')return (o.values||[]).includes(row[o.column]);
   if(o.type==='or'){const clauses=o.expression.split(',').map(x=>x.trim());return clauses.some(clause=>{const m=clause.match(/^([\w]+)\.(eq|neq|gt|gte|lt|lte|is)\.(.*)$/);return m&&compareFilter(row,m[1],m[2],m[3]);});}
   return true;
  });
 }
 function shape(rows,ops){
  const single=ops.some(o=>o.type==='single'),maybe=ops.some(o=>o.type==='maybeSingle');
  if(single||maybe){if(!rows.length&&maybe)return {data:null,error:null};if(!rows.length)return {data:null,error:{message:'No rows found'}};if(rows.length>1)return {data:null,error:{message:'Multiple rows found'}};return {data:rows[0],error:null};}
  return {data:rows,error:null};
 }
 function makeQuery(real,table,ops,client){
  let query=real,selected='*',write=null;
  const chain={
   then(resolve,reject){
    if(!navigator.onLine)return api.query(table,ops,client).then(resolve,reject);
    return Promise.resolve(query).then(async result=>{
     if(result?.error&&isNetworkError(result.error))return api.query(table,ops,client);
     if(!result.error&&result.data)try{await cacheOnlineRows(table,Array.isArray(result.data)?result.data:[result.data],ops);}catch(e){console.warn('Local cache write failed',table,e);}
     return result;
    },async error=>{if(isNetworkError(error))return api.query(table,ops,client);throw error;}).then(resolve,reject);
   }
  };
  let proxy;proxy=new Proxy(chain,{get(_,prop){
   if(prop==='then')return chain.then;
   if(prop==='catch')return fn=>chain.then(undefined,fn);
   if(prop==='finally')return fn=>chain.then(v=>Promise.resolve(fn()).then(()=>v),e=>Promise.resolve(fn()).then(()=>{throw e;}));
   return (...args)=>{
    if(prop==='select'){selected=String(args[0]||'*');query=query.select(...args);ops.push({type:'select',columns:selected});}
    else if(prop==='insert'||prop==='upsert'){write={type:prop,value:args[0],options:args[1]||{}};query=query[prop](...args);ops.push(write);}
    else if(prop==='update'){write={type:'update',value:args[0]};query=query.update(...args);ops.push(write);}
    else if(prop==='delete'){write={type:'delete'};query=query.delete(...args);ops.push(write);}
    else if(prop==='eq'){query=query.eq(...args);ops.push({type:'eq',column:args[0],value:args[1]});}
    else if(prop==='in'){query=query.in(...args);ops.push({type:'in',column:args[0],values:args[1]||[]});}
    else if(['neq','gt','gte','lt','lte'].includes(prop)){query=query[prop](...args);ops.push({type:prop,column:args[0],value:args[1]});}
    else if(prop==='is'){query=query.is(...args);ops.push({type:'is',column:args[0],value:args[1]});}
    else if(prop==='not'){query=query.not(...args);ops.push({type:'not',column:args[0],operator:args[1],value:args[2]});}
    else if(prop==='match'){query=query.match(...args);ops.push({type:'match',value:args[0]||{}});}
    else if(prop==='filter'){query=query.filter(...args);ops.push({type:'filter',column:args[0],operator:args[1],value:args[2]});}
    else if(prop==='range'){query=query.range(...args);ops.push({type:'range',from:args[0],to:args[1]});}
    else if(prop==='or'){query=query.or(...args);ops.push({type:'or',expression:args[0]||''});}
    else if(prop==='order'){query=query.order(...args);ops.push({type:'order',column:args[0],ascending:args[1]?.ascending!==false});}
    else if(prop==='limit'){query=query.limit(...args);ops.push({type:'limit',count:args[0]});}
    else if(prop==='single'||prop==='maybeSingle'){query=query[prop](...args);ops.push({type:prop});}
    else if(typeof query[prop]==='function'){query=query[prop](...args);}
    else return query[prop];
    return proxy;
   };
  }});
  return proxy;
 }
 window.RahiOfflineDB=api;
})();