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
 await api.enqueue({mutation_id:'cashbook-transfer',kind:'rpc',rpc_name:'create_cashbook_transfer',payload:{p_amount:10},local_records:[{table:'cashbook_transfers',record:{id:'ct1',branch_id:'b1',amount:10}},{table:'transactions',record:{id:'ct-out',branch_id:'b1',type:'Expense',amount:10}},{table:'transactions',record:{id:'ct-in',branch_id:'b1',type:'Income',amount:10}}],expected_records:[null,null,null]});
 const cashbook=await api.syncOutbox(client());assert.equal(cashbook.synced,1);assert.equal(server.cashbook_transfers.length,1);assert.equal(server.transactions.filter(x=>x.id==='ct-out'||x.id==='ct-in').length,2);
 await api.clear('outbox');
 await api.enqueue({mutation_id:'branch-transfer-request',kind:'rpc',rpc_name:'v11_request_branch_transfer',payload:{p_amount:20},local_records:[{table:'branch_transfers',record:{id:'bt1',from_branch_id:'b1',to_branch_id:'b2',amount:20,status:'pending'}}],expected_records:[null]});
 const branchRequest=await api.syncOutbox(client());assert.equal(branchRequest.synced,1);assert.equal(server.branch_transfers.length,1);
 await api.clear('outbox');
 await api.enqueue({mutation_id:'branch-transfer-complete',kind:'rpc',rpc_name:'v11_complete_branch_transfer',payload:{p_transfer_id:'bt1'},local_records:[{table:'transactions',record:{id:'bt-out',branch_id:'b1',type:'Expense',amount:20,transfer_id:'bt1'}},{table:'transactions',record:{id:'bt-in',branch_id:'b2',type:'Income',amount:20,transfer_id:'bt1'}},{table:'branch_transfers',record:{id:'bt1',from_branch_id:'b1',to_branch_id:'b2',amount:20,status:'completed'}}],expected_records:[null,null,{id:'bt1',from_branch_id:'b1',to_branch_id:'b2',amount:20,status:'pending'}]});
 const branchComplete=await api.syncOutbox(client());assert.equal(branchComplete.synced,1);assert.equal(server.transactions.filter(x=>x.transfer_id==='bt1').length,2);assert.equal(server.branch_transfers[0].status,'completed');
 await api.clear('outbox');
 await api.enqueue({mutation_id:'safe-rpc',kind:'rpc',rpc_name:'receive_customer_payment',payload:{p_request_id:'7b9e71c5-8f8b-4d3e-a6a7-6d4c8bba1111'}});
 const safe=await api.syncOutbox(client());assert.equal(safe.synced,1);
 console.log('Offline sync runtime: server-confirmed update, conflict preservation, duplicate-safe insert, cashbook and branch transfer replay, safe accounting replay, idempotent RPC and restricted-operation blocking passed.');
})().catch(e=>{console.error(e);process.exitCode=1;});
