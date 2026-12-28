/* RAHI ELITE V11 — local-first IndexedDB foundation (Phase 1)
 * No production records are modified by this module.
 */
(function(){
 'use strict';
 const DB_NAME='rahi-elite-ledger-local', DB_VERSION=1;
 const TABLES=['customers','transactions','bookings','suppliers','invoices','customer_payments','customer_refunds','vouchers','supplier_bills','supplier_payments','cashbook_transfers','currency_exchange_rates','tickets','visas','umrah_groups','umrah_cases','umrah_pilgrims','umrah_arrangements','branch_transfers'];
 const STORES=[...TABLES,'outbox','sync_meta'];
 let dbPromise;
 function open(){
  if(dbPromise)return dbPromise;
  dbPromise=new Promise((resolve,reject)=>{
   if(!('indexedDB' in window)){reject(new Error('This browser does not support IndexedDB.'));return;}
   const req=indexedDB.open(DB_NAME,DB_VERSION);
   req.onupgradeneeded=()=>{
    const d=req.result;
    for(const name of STORES)if(!d.objectStoreNames.contains(name)){
     const store=d.createObjectStore(name,{keyPath:name==='sync_meta'?'key':(name==='outbox'?'mutation_id':'id')});
     if(name==='outbox'){store.createIndex('status','status',{unique:false});store.createIndex('created_at','created_at',{unique:false});}
     if(TABLES.includes(name)){store.createIndex('branch_id','branch_id',{unique:false});store.createIndex('updated_at','updated_at',{unique:false});}
    }
   };
   req.onsuccess=()=>resolve(req.result);
   req.onerror=()=>reject(req.error||new Error('Could not open local database.'));
   req.onblocked=()=>reject(new Error('Local database upgrade is blocked by another open tab.'));
  });
  return dbPromise;
 }
 async function tx(storeNames,mode,work){
  const d=await open();
  return new Promise((resolve,reject)=>{
   const t=d.transaction(storeNames,mode), stores={};
   storeNames.forEach(n=>stores[n]=t.objectStore(n));
   let value;
   try{value=work(stores,t);}catch(e){reject(e);return;}
   t.oncomplete=()=>resolve(value);
   t.onerror=()=>reject(t.error||new Error('Local database transaction failed.'));
   t.onabort=()=>reject(t.error||new Error('Local database transaction aborted.'));
  });
 }
 function request(req){return new Promise((resolve,reject)=>{req.onsuccess=()=>resolve(req.result);req.onerror=()=>reject(req.error);});}
 const api={
  version:DB_VERSION, tables:TABLES.slice(),
  ready:async()=>{const d=await open();return {name:DB_NAME,version:d.version,stores:Array.from(d.objectStoreNames)};},
  put:async(table,record)=>{if(!TABLES.includes(table))throw new Error('Unknown local table: '+table);return tx([table],'readwrite',s=>request(s[table].put(record)));},
  putMany:async(table,records)=>{if(!TABLES.includes(table))throw new Error('Unknown local table: '+table);return tx([table],'readwrite',s=>{records.forEach(r=>s[table].put(r));});},
  all:async(table)=>{if(!TABLES.includes(table))throw new Error('Unknown local table: '+table);return tx([table],'readonly',s=>request(s[table].getAll()));},
  remove:async(table,id)=>{if(!TABLES.includes(table))throw new Error('Unknown local table: '+table);return tx([table],'readwrite',s=>request(s[table].delete(id)));},
  clear:async(table)=>{if(!TABLES.includes(table))throw new Error('Unknown local table: '+table);return tx([table],'readwrite',s=>request(s[table].clear()));},
  enqueue:async(mutation)=>{
   const item={...mutation,mutation_id:mutation.mutation_id||('local-'+crypto.randomUUID()),status:'pending',created_at:mutation.created_at||new Date().toISOString(),attempts:0};
   await tx(['outbox'],'readwrite',s=>request(s.outbox.put(item)));return item;
  },
  pending:async()=>tx(['outbox'],'readonly',s=>request(s.outbox.index('status').getAll('pending'))),
  updateMutation:async(item)=>tx(['outbox'],'readwrite',s=>request(s.outbox.put(item))),
  setMeta:async(key,value)=>tx(['sync_meta'],'readwrite',s=>request(s.sync_meta.put({key,value,updated_at:new Date().toISOString()}))),
  getMeta:async(key)=>tx(['sync_meta'],'readonly',s=>request(s.sync_meta.get(key))),
  exportLocal:async()=>{const tables={};for(const name of TABLES)tables[name]=await api.all(name);return {app:'RAHI ELITE LEDGER',local_schema_version:DB_VERSION,exported_at:new Date().toISOString(),tables,outbox:await api.pending()};}
 };
 window.RahiOfflineDB=api;
})();