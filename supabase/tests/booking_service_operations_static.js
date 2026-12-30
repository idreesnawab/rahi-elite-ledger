const fs=require('node:fs');const assert=require('node:assert/strict');const html=fs.readFileSync('index.html','utf8'),offline=fs.readFileSync('offline-db.js','utf8'),migration=fs.readFileSync('supabase/migrations/20261230230000_booking_service_operations.sql','utf8');
for(const [name,re] of [['hotel transport navigation',/data-tab="serviceops"/],['booking linkage',/id="soBooking"/],['service CRUD',/function saveServiceOperation\([\s\S]*?function deleteServiceOperation/],['voucher printing',/function printServiceOperation\(/],['no ledger side effect',/No accounting entry was created/],['refresh integration',/service_operations/]])assert.match(html,re,name);
assert.match(offline,/service_operations/);assert.match(offline,/DB_VERSION=5/);
for(const name of ['service_operations_select','service_operations_insert','service_operations_update','service_operations_delete'])assert.match(migration,new RegExp(name));
assert.match(migration,/foreign key\(booking_id,branch_id\)/);
console.log('Phase D hotel/transport UI, booking linkage, print, offline store and RLS checks passed.');
