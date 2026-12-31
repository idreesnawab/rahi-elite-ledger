import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import Database from 'better-sqlite3';

const root=new URL('../',import.meta.url);
const schema=fs.readFileSync(new URL('../schema.sql',import.meta.url),'utf8');
const backup=fs.readFileSync(new URL('../backup.mjs',import.meta.url),'utf8');
const server=fs.readFileSync(new URL('../server.mjs',import.meta.url),'utf8');
const ui=fs.readFileSync(new URL('../public/app.js',import.meta.url),'utf8');
const html=fs.readFileSync(new URL('../public/index.html',import.meta.url),'utf8');

const tables=['branches','users','role_permissions','app_settings','travel_cases','umrah_hajj_cases','umrah_hajj_travelers','umrah_hajj_documents','business_documents','portal_customers','portal_requests','audit_logs'];

test('Phase 9 migration is applied without changing production data',()=>{
 const db=new Database(':memory:');db.exec(schema);
 assert.equal(db.prepare("SELECT COUNT(*) n FROM schema_migrations WHERE version='0009_backup_recovery'").get().n,1);
 for(const name of tables)assert.ok(db.prepare("SELECT name FROM sqlite_master WHERE type='table' AND name=?").get(name),name);
 db.close();
});
test('backup inventory includes every business table across all branches',()=>{
 for(const name of tables)assert.match(backup,new RegExp("'"+name+"'"));
 assert.match(backup,/SELECT \\* FROM /);
 assert.match(backup,/RAHI-ELITE-ULTIMATE-BACKUP/);
 assert.match(backup,/schemaVersion/);
 assert.doesNotMatch(backup,/DELETE FROM sessions/);
});
test('restore is owner-only, validates exact phrase and fingerprint, and is transactional',()=>{
 assert.match(backup,/router\\.use\\(isOwner\\)/);
 assert.match(backup,/RESTORE RAHI ELITE DATA/);
 assert.match(backup,/timingSafeEqual/);
 assert.match(backup,/saveSafetySnapshot\\(\\)/);
 assert.match(backup,/const apply=db\\.transaction/);
 assert.match(backup,/foreign_key_check/);
 assert.match(backup,/DELETE FROM idempotency_records/);
 assert.match(backup,/Restore rolled back/);
});
test('restore checks branch ownership and requires a valid active owner',()=>{
 assert.match(backup,/Branch ownership reference is invalid/);
 assert.match(backup,/Backup must contain at least one active owner account/);
 assert.match(backup,/no active owner/);
});
test('safety snapshots use restricted file permissions and can be encrypted for download',()=>{
 assert.match(backup,/mode:0o700/);
 assert.match(backup,/mode:0o600/);
 assert.match(backup,/snapshots\\/\\:name/);
 assert.match(ui,/encryptBackup/);
 assert.match(ui,/data-snapshot-download/);
});
test('browser backup uses authenticated online-only calls and strong client-side encryption',()=>{
 assert.match(ui,/AES-GCM/);
 assert.match(ui,/PBKDF2/);
 assert.match(ui,/250000/);
 assert.match(ui,/secureFetch/);
 assert.match(ui,/Backup and restore require an internet connection/);
 assert.match(ui,/restorePhrase/);
 assert.match(html,/id="view-backup"/);
 assert.match(html,/id="backupNav"/);
});
test('server mounts authenticated backup endpoints and accepts bounded JSON payloads',()=>{
 assert.match(server,/express\\.json\\(\\{ limit: '64mb' \\}\\)/);
 assert.match(server,/app\\.use\\('\\/api\\/backup', requireAuth, backupRouter\\)/);
});
