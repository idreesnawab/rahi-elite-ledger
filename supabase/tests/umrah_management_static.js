const fs=require('node:fs');const assert=require('node:assert/strict');const html=fs.readFileSync('index.html','utf8');const migration=fs.readFileSync('supabase/migrations/20261225210000_v11_umrah_management.sql','utf8');
for(const [label,re] of [
 ['Umrah customer and package registration',/Umrah Customer \/ Package Registration/],
 ['group management',/function saveUmrahGroup\(/],
 ['passport details per pilgrim',/passport_number/],
 ['visa status integrated with visa records',/caseVisas=visas\.filter/],
 ['hotel reservations',/hotel_name/],
 ['transport planning',/pickup_location/],
 ['flight details',/flight_number/],
 ['package invoice linkage',/service_type:'Umrah Package'/],
 ['payments through customer payment RPC',/receiveUmrahCasePayment\(\)[\s\S]*?receiveCustomerPayment\(x\.invoice_id\)/],
 ['Umrah file printing',/function printUmrahCase\(/],
 ['group-aware restore',/umrah_groups/],
 ['pilgrim backup',/umrah_pilgrims/],
 ['arrangement backup',/umrah_arrangements/]
])assert.match(html,re,label);
for(const table of ['umrah_groups','umrah_pilgrims','umrah_arrangements']){assert.match(migration,new RegExp('create table if not exists public\\.'+table));assert.match(migration,new RegExp('alter table public\\.'+table+' enable row level security'));assert.match(migration,new RegExp(table+'_select'));}
assert.match(migration,/foreign key\(umrah_case_id,branch_id\)/,'Umrah child records must be constrained to their case branch');
console.log('Umrah registration, group, passport, visa, hotel, transport, flight, invoice/payment and backup checks passed.');
