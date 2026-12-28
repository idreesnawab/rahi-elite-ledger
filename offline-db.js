/* RAHI ELITE V11 — IndexedDB local data layer (Phase 2)
 * Local CRUD is optimistic and every write is queued for later sync.
 * RPCs with accounting side effects are deliberately blocked until their
 * matching local transaction handlers are implemented; no fake success.
 */
(function(){
 'use strict';
 const DB_NAME='rahi-elite-ledger-local', DB_VERSION=3;
 const TABLES=['profiles','branches','branch_memberships','branch_member_permissions','customers','transactions','bookings','suppliers','invoices','customer_payments','customer_refunds','vouchers','supplier_bills','supplier_payments','cashbook_transfers','currency_exchange_rates','tickets','visas','umrah_groups','umrah_cases','umrah_pilgrims','umrah_arrangements','branch_transfers','backup_history','supplier_ledger_summary','supplier_payment_statement'];
 const STORES=[...TABLES,'outbox','sync_meta'];
 let dbPromise;
 const clone=x=>x==null?x:JSON.parse(JSON.stringify(x));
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
 const keyRecord=(table,row)=>((table==='supplier_ledger_summary'||table==='supplier_payment_statement')?{...row,_local_key:row._local_key||[row.supplier_id,row.entry_id||row.entry_date,row.entry_type,row.bill_no].join('|')}:row);
 async function all(table){if(!TABLES.includes(table))throw new Error('Unsupported local table: '+table);return runTx([table],'readonly',s=>request(s[table].getAll()));}
 async function putMany(table,rows){if(!TABLES.includes(table))throw new Error('Unsupported local table: '+table);return runTx([table],'readwrite',s=>{rows.forEach(r=>s[table].put(keyRecord(table,clone(r))));});}
 async function cacheRows(table,rows){
  if(!TABLES.includes(table)||!rows?.length)return;
  const existing=await all(table),keyOf=r=>(table==='supplier_ledger_summary'||table==='supplier_payment_statement')?keyRecord(table,r)._local_key:r.id;
  const map=new Map(existing.map(r=>[keyOf(r),r]));
  for(const incoming of rows){const key=keyOf(incoming);if(key==null)continue;map.set(key,{...(map.get(key)||{}),...clone(incoming)});}
  await putMany(table,[...map.values()]);
 }
 async function enqueue(item){const row={...clone(item),mutation_id:item.mutation_id||('local-'+uuid()),status:'pending',created_at:item.created_at||new Date().toISOString(),attempts:0};await runTx(['outbox'],'readwrite',s=>request(s.outbox.put(row)));return row;}
 const api={
  version:DB_VERSION,tables:TABLES.slice(),
  ready:async()=>{const d=await open();return {name:DB_NAME,version:d.version,stores:Array.from(d.objectStoreNames)};},
  all,put:async(table,row)=>putMany(table,[row]),putMany,cacheRows,
  remove:async(table,id)=>runTx([table],'readwrite',s=>request(s[table].delete(id))),
  clear:async(table)=>runTx([table],'readwrite',s=>request(s[table].clear())),
  enqueue,
  pending:async()=>runTx(['outbox'],'readonly',s=>request(s.outbox.index('status').getAll('pending'))),
  updateMutation:async(row)=>runTx(['outbox'],'readwrite',s=>request(s.outbox.put(row))),
  setMeta:async(key,value)=>runTx(['sync_meta'],'readwrite',s=>request(s.sync_meta.put({key,value,updated_at:new Date().toISOString()}))),
  getMeta:async(key)=>runTx(['sync_meta'],'readonly',s=>request(s.sync_meta.get(key))),
  exportLocal:async()=>{const tables={};for(const name of TABLES)tables[name]=await all(name);return {app:'RAHI ELITE LEDGER',local_schema_version:DB_VERSION,exported_at:new Date().toISOString(),tables,outbox:await api.pending()};},
  query:async(table,ops)=>{
   if(!TABLES.includes(table))return {data:null,error:{message:'This module has no local store: '+table}};
   const write=ops.find(o=>['insert','upsert','update','delete'].includes(o.type));
   try{
    if(write){
     let changed=[];
     if(write.type==='insert'||write.type==='upsert'){
      const rows=(Array.isArray(write.value)?write.value:[write.value]).map(x=>({...clone(x),id:x.id||uuid(),created_at:x.created_at||new Date().toISOString(),updated_at:new Date().toISOString()}));
      const existing=await all(table);const map=new Map(existing.map(x=>[x.id,x]));
      rows.forEach(x=>map.set(x.id,{...(map.get(x.id)||{}),...x}));await putMany(table,rows);changed=rows;
     }else{
      const existing=await all(table),matched=existing.filter(row=>matches(row,ops));
      if(write.type==='update'){changed=matched.map(row=>({...row,...clone(write.value),updated_at:new Date().toISOString()}));await putMany(table,changed);}
      else{changed=matched;for(const row of matched)await api.remove(table,row.id||row._local_key);}
     }
     await enqueue({kind:'table_mutation',table,operation:write.type,payload:clone(write.value),filters:ops.filter(o=>['eq','neq','gt','gte','lt','lte','is','not','match','in','or','filter'].includes(o.type)),branch_id:changed[0]?.branch_id||null});
     return shape(changed,ops);
    }
    let rows=await all(table);rows=rows.filter(row=>matches(row,ops));
    const order=ops.filter(o=>o.type==='order');for(let i=order.length-1;i>=0;i--){const o=order[i];rows.sort((a,b)=>{const av=a[o.column],bv=b[o.column];const cmp=av==null?(bv==null?0:-1):bv==null?1:(String(av).localeCompare(String(bv),undefined,{numeric:true}));return o.ascending?cmp:-cmp;});}
    const range=ops.find(o=>o.type==='range');if(range)rows=rows.slice(range.from,range.to+1);const limit=ops.find(o=>o.type==='limit');if(limit)rows=rows.slice(0,limit.count);
    return shape(rows,ops);
   }catch(e){return {data:null,error:{message:e.message||String(e)}};}
  },
  wrapClient(client){
   const from=table=>makeQuery(client.from(table),table,[]);
   return new Proxy(client,{get(target,prop){if(prop==='from')return from;if(prop==='rpc')return (...args)=>{if(!navigator.onLine)return Promise.resolve({data:null,error:{message:'This accounting operation requires an online connection and has not yet been enabled for offline execution. No changes were made.'}});return target.rpc(...args);};return Reflect.get(target,prop,target);}});
  }
 };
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
   if(o.type==='or'){const clauses=o.expression.split(',').map(x=>x.trim());return clauses.some(clause=>{const m=clause.match(/^([\\w]+)\\.(eq|neq|gt|gte|lt|lte|is)\\.(.*)$/);return m&&compareFilter(row,m[1],m[2],m[3]);});}
   return true;
  });
 }
 function shape(rows,ops){
  const single=ops.some(o=>o.type==='single'),maybe=ops.some(o=>o.type==='maybeSingle');
  if(single||maybe){if(!rows.length&&maybe)return {data:null,error:null};if(!rows.length)return {data:null,error:{message:'No rows found'}};if(rows.length>1)return {data:null,error:{message:'Multiple rows found'}};return {data:rows[0],error:null};}
  return {data:rows,error:null};
 }
 function makeQuery(real,table,ops){
  let query=real,selected='*',write=null;
  const chain={
   then(resolve,reject){
    if(!navigator.onLine)return api.query(table,ops).then(resolve,reject);
    return Promise.resolve(query).then(async result=>{
     if(!result.error&&result.data)try{await cacheRows(table,Array.isArray(result.data)?result.data:[result.data]);}catch(e){console.warn('Local cache write failed',table,e);}
     return result;
    }).then(resolve,reject);
   }
  };
  let proxy;proxy=new Proxy(chain,{get(_,prop){
   if(prop==='then')return chain.then;
   if(prop==='catch')return fn=>chain.then(undefined,fn);
   if(prop==='finally')return fn=>chain.then(v=>Promise.resolve(fn()).then(()=>v),e=>Promise.resolve(fn()).then(()=>{throw e;}));
   return (...args)=>{
    if(prop==='select'){selected=String(args[0]||'*');query=query.select(...args);ops.push({type:'select',columns:selected});}
    else if(prop==='insert'||prop==='upsert'){write={type:prop,value:args[0]};query=query[prop](...args);ops.push(write);}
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