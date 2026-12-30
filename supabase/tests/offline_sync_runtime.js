'use strict';
const assert=require('node:assert/strict');
const fs=require('node:fs');
require('fake-indexeddb/auto');
global.window=global;global.navigator={onLine:true};global.dispatchEvent=()=>true;global.addEventListener=()=>{};
eval(fs.readFileSync('offline-db.js','utf8'));
const api=global.RahiOfflineDB;
const server={customers:[{id:'c1',branch_id:'b1',name:'Before',updated_at:'v1'}],invoices:[],transactions:[],cashbook_transfers:[],branch_transfers:[],supplier_bills:[],vouchers:[]};
function client(){
 const auth={getSession:async()=>({data:{session:{user:{id:'owner'}}}})};
 return {auth,rpc:async(name,args)=>({data:{ok:true,name,args},error:null}),from(table){
  let mode='select',id=null,payload=null,one=false;
  const q={
   select(){mode='select';return q;},eq(k,v){if(k==='id')id=v;return q;},maybeSingle(){one=true;return Promise.resolve({data:(server[table]||[]).find(x=>x.id===id)||null,error:null});},
   update(v){mode='update';payload=v;return q;},delete(){mode='delete';return q;},insert(v){mode='insert';payload=v;return q;},upsert(v){mode='upsert';payload=v;return q;},
   then(resolve,reject){try{let rows=server[table]||(server[table]=[]);if(mode==='update'){const row=rows.find(x=>x.id===id);if(row)Object.assign(row,payload);}else if(mode==='delete'){server[table]=rows.filter(x=>x.id!==id);}else if(mode==='insert'||mode==='upsert'){for(const x of (Array.isArray(payload)?payload:[payload])){const i=rows.findIndex(y=>y.id===x.id);if(i>=0){if(mode==='insert')throw new Error('duplicate');rows[i]=x;}else rows.push(x);}}resolve({data:null,error:null});}catch(e){reject(e);}}
  };return q;
 }};
}
(async()=>{
 await api.ready();await api.clear('outbox');
 await api.enqueue({mutation_id:'sync-update',kind:'table_mutation',table:'customers',operation:'update',record_ids:['c1'],payload:{name:'After'},expected_records:[{id:'c1',branch_id:'b1',name:'Before',updated_at:'v1'}]});
 const result=await api.syncOutbox(client());
 assert.equal(result.synced,1);assert.equal(server.customers[0].name,'After');
 assert.equal((await api.outbox()).find(x=>x.mutation_id==='sync-update').server_verified,true);
 await api.clear('outbox');
 await api.enqueue({mutation_id:'sync-conflict',kind:'table_mutation',table:'customers',operation:'update',record_ids:['c1'],payload:{name:'Local'},expected_records:[{id:'c1',branch_id:'b1',name:'Before',updated_at:'v1'}]});
 const conflict=await api.syncOutbox(client());assert.equal(conflict.conflicts,1);
 assert.equal(server.customers[0].name,'After');assert.equal((await api.outbox())[0].status,'conflict');
 await api.put('profiles',{id:'owner',role:'owner'});await api.put('customers',server.customers[0]);
 const resolved=await api.resolveConflict('sync-conflict','server',client());assert.equal(resolved.status,'resolved_server');
 assert.equal((await api.all('customers')).find(x=>x.id==='c1').name,'After');
 await api.clear('outbox');
 await api.enqueue({mutation_id:'sync-insert',kind:'table_mutation',table:'customers',operation:'insert',record_ids:['c2'],payload:[{id:'c2',branch_id:'b1',name:'New'}],expected_records:[null]});
 const inserted=await api.syncOutbox(client());assert.equal(inserted.synced,1);assert.equal(server.customers.filter(x=>x.id==='c2').length,1);
 await api.clear('outbox');
 await api.enqueue({mutation_id:'safe-direct-rpc',kind:'rpc',rpc_name:'create_cashbook_entry',payload:{p_amount:10},local_records:[{table:'transactions',record:{id:'tx-local',branch_id:'b1',type:'Income',amount:10}}],expected_records:[null]});
 const direct=await api.syncOutbox(client());assert.equal(direct.synced,1);assert.equal(server.transactions.length,1);
 await api.clear('outbox');
 await api.enqueue({mutation_id:'unsafe-rpc',kind:'rpc',rpc_name:'create_cashbook_transfer',payload:{p_amount:10},local_records:[{table:'cashbook_transfers',record:{id:'ct1'}}],expected_records:[null]});
 const unsafe=await api.syncOutbox(client());assert.equal(unsafe.failed,1);assert.equal((await api.outbox())[0].status,'failed');
 await api.clear('outbox');
 await api.enqueue({mutation_id:'safe-rpc',kind:'rpc',rpc_name:'receive_customer_payment',payload:{p_request_id:'7b9e71c5-8f8b-4d3e-a6a7-6d4c8bba1111'}});
 const safe=await api.syncOutbox(client());assert.equal(safe.synced,1);
 await api.clear('outbox');
 for(const [name,payload] of [['create_cashbook_transfer_idempotent',{p_request_id:'11111111-1111-4111-8111-111111111111',p_expense_transaction_id:'11111111-1111-4111-8111-111111111112',p_income_transaction_id:'11111111-1111-4111-8111-111111111113'}],['v11_request_branch_transfer_idempotent',{p_transfer_id:'22222222-2222-4222-8222-222222222222'}],['v11_approve_branch_transfer',{p_transfer_id:'22222222-2222-4222-8222-222222222222'}],['v11_complete_branch_transfer_idempotent',{p_transfer_id:'22222222-2222-4222-8222-222222222222',p_expense_transaction_id:'22222222-2222-4222-8222-222222222223',p_income_transaction_id:'22222222-2222-4222-8222-222222222224'}]]) await api.enqueue({mutation_id:'safe-'+name,kind:'rpc',rpc_name:name,payload});
 const transferReplay=await api.syncOutbox(client());assert.equal(transferReplay.synced,4);assert.equal(transferReplay.failed,0);
 console.log('Offline sync runtime: server-confirmed update, conflict preservation, duplicate-safe insert, restricted privileged transfer replay, safe accounting replay, idempotent RPC and restricted-operation blocking passed.');
})().catch(e=>{console.error(e);process.exitCode=1;});
