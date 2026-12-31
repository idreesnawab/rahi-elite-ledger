import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import Database from 'better-sqlite3';

const schema=fs.readFileSync(new URL('../schema.sql',import.meta.url),'utf8');
const offline=fs.readFileSync(new URL('../public/offline.js',import.meta.url),'utf8');
const sw=fs.readFileSync(new URL('../public/sw.js',import.meta.url),'utf8');
const server=fs.readFileSync(new URL('../server.mjs',import.meta.url),'utf8');
const admin=fs.readFileSync(new URL('../public/app.js',import.meta.url),'utf8');
const portal=fs.readFileSync(new URL('../public/portal.js',import.meta.url),'utf8');
const index=fs.readFileSync(new URL('../public/index.html',import.meta.url),'utf8');
const portalHtml=fs.readFileSync(new URL('../public/portal.html',import.meta.url),'utf8');

test('offline migration creates durable idempotency storage',()=>{
 const db=new Database(':memory:');db.exec(schema);
 const cols=db.prepare("PRAGMA table_info('idempotency_records')").all().map(x=>x.name);
 for(const col of ['actor_id','idempotency_key','request_hash','status_code','response_json'])assert.ok(cols.includes(col));
 assert.equal(db.prepare("SELECT COUNT(*) n FROM schema_migrations WHERE version='0008_offline_sync'").get().n,1);
 db.close();
});
test('offline outbox and encrypted cache use browser cryptography and IndexedDB',()=>{
 assert.match(offline,/indexedDB\.open/);assert.match(offline,/PBKDF2/);assert.match(offline,/AES-GCM/);
 assert.match(offline,/outbox:/);assert.match(offline,/cache:/);assert.match(offline,/Idempotency-Key/);
 assert.match(offline,/state='conflict'/);
});
test('all browser API clients route requests through the offline layer',()=>{
 assert.match(admin,/RahiOffline\.fetch\('\/api'/);assert.match(portal,/RahiOffline\.fetch\('\/api\/portal'/);
 assert.match(admin,/setSession\(/);assert.match(portal,/setSession\(/);
});
test('PWA shell caches both owner workspace and customer portal',()=>{
 for(const p of ['/','/portal.html','/styles.css','/offline.js'])assert.ok(sw.includes(p));
 assert.match(index,/manifest\.webmanifest/);assert.match(portalHtml,/manifest\.webmanifest/);
});
test('server provides actor-scoped idempotent mutation replay',()=>{
 assert.match(server,/idempotency_records/);assert.match(server,/request_hash/);assert.match(server,/Idempotency-Key/);
 assert.match(server,/Idempotency key was reused for a different request/);
});
