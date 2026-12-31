import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import Database from 'better-sqlite3';

const route=fs.readFileSync(new URL('../travel.mjs',import.meta.url),'utf8');
const server=fs.readFileSync(new URL('../server.mjs',import.meta.url),'utf8');
const html=fs.readFileSync(new URL('../public/index.html',import.meta.url),'utf8');
const ui=fs.readFileSync(new URL('../public/app.js',import.meta.url),'utf8');

test('travel operations schema is installed and enforces service, status, pax and date constraints',()=>{
 const db=new Database(':memory:');db.pragma('foreign_keys=ON');db.exec(fs.readFileSync(new URL('../schema.sql',import.meta.url),'utf8'));
 const tables=db.prepare("SELECT name FROM sqlite_master WHERE type='table'").all().map(x=>x.name);
 assert.ok(tables.includes('travel_cases'));
 db.prepare("INSERT INTO branches(id,code,name,is_main) VALUES ('b1','MAIN-001','Main',1)").run();
 const put=db.prepare("INSERT INTO travel_cases(id,branch_id,service_type,customer_name,start_date,end_date,passenger_count,status) VALUES (?,?,?,?,?,?,?,?)");
 put.run('t1','b1','umrah','Customer','2027-01-01','2027-01-12',2,'pending');
 assert.equal(db.prepare("SELECT COUNT(*) n FROM travel_cases").get().n,1);
 assert.throws(()=>put.run('t2','b1','invalid','Customer',null,null,1,'pending'));
 assert.throws(()=>put.run('t3','b1','visa','Customer',null,null,0,'pending'));
 assert.throws(()=>put.run('t4','b1','ticket','Customer','2027-02-10','2027-02-01',1,'pending'));
 db.close();
});
test('all seven travel service categories and lifecycle states are supported',()=>{
 for(const type of ['umrah','hajj','visa','ticket','hotel','transport','tour'])assert.ok(route.includes("'"+type+"'"));
 for(const status of ['pending','processing','confirmed','completed','cancelled','on_hold'])assert.ok(route.includes("'"+status+"'"));
});
test('travel API requires authentication and branch-scopes non-owner records',()=>{
 assert.ok(server.includes("app.use('/api/travel', requireAuth, travelRouter)"));
 assert.ok(route.includes("req.user.role==='owner'?'': ' AND branch_id=?'"));
 assert.ok(route.includes("guard('bookings.read')"));
 assert.ok(route.includes("guard('bookings.write')"));
});
test('travel API validates records, logs changes and archives without hard deletion',()=>{
 assert.ok(route.includes('schema.safeParse(req.body)'));
 assert.ok(route.includes('travel_case.created'));
 assert.ok(route.includes('travel_case.updated'));
 assert.ok(route.includes('travel_case.archived'));
 assert.ok(route.includes("SET deleted_at=datetime('now')"));
});
test('travel workspace contains record creation, filtering and status controls',()=>{
 assert.ok(html.includes('data-view="travel"'));
 for(const field of ['customerName','customerPhone','referenceNo','providerName','startDate','endDate','passengerCount','internalNotes'])assert.ok(html.includes('name="'+field+'"'));
 assert.ok(ui.includes('/travel/meta'));
 assert.ok(ui.includes('/travel?'));
 assert.ok(ui.includes('case-status'));
});
