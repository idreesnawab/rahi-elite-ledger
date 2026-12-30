'use strict';
const fs=require('node:fs');
const index=fs.readFileSync('index.html','utf8');
const offline=fs.readFileSync('offline-db.js','utf8');
const worker=fs.readFileSync('service-worker.js','utf8');
const required=['crm_leads','crm_followups','service_operations','travel_quotes','agency_documents'];
for(const table of required){
  if(!offline.includes("'"+table+"'"))throw new Error('IndexedDB store missing: '+table);
  if(!index.includes("'"+table+"'"))throw new Error('Backup/restore path missing: '+table);
}
for(const table of ['crm_leads','crm_followups','service_operations','travel_quotes','agency_documents']){
  if(!index.includes("'"+table+"'"))throw new Error('Backup/restore table coverage missing: '+table);
}
if(!index.includes("const optionalTables=['currency_exchange_rates','umrah_groups','umrah_pilgrims','umrah_arrangements','staff_tasks','staff_task_activity','service_operations','travel_quotes','agency_documents','crm_leads','crm_followups']"))
  throw new Error('Legacy-compatible restore allowlist does not include the new optional modules.');
if(!index.includes("if(v11ClientCan('customers','view'))names.push('crm_leads','crm_followups','agency_documents')"))
  throw new Error('Customer-permitted backup selection is missing.');
if(!index.includes("if(v11ClientCan('bookings','view'))names.push('service_operations','travel_quotes')"))
  throw new Error('Booking-permitted backup selection is missing.');
if(!worker.includes("rahi-elite-v19-shell-v18"))throw new Error('Offline app-shell cache version was not bumped.');
if(!worker.includes("'./modules/document-center.js'")||!worker.includes("'./modules/staff-tasks.js'"))
  throw new Error('Offline cache manifest omits a modular application dependency.');
if(!offline.includes("item.status='conflict'")||!offline.includes('item.server_verified=true'))
  throw new Error('Conflict preservation/server verification safeguards are missing.');
console.log('Offline coverage static: all Phase C–F operational stores, backup/restore allowlists, role-aware backup selection, cache version and conflict safeguards passed.');
