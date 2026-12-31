import { Router } from 'express';
import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { db, audit } from './db.mjs';

const router=Router();
const isOwner=(req,res,next)=>req.user?.role==='owner'?next():res.status(403).json({error:'Owner access required'});
router.use(isOwner);
const here=path.dirname(fileURLToPath(import.meta.url));
const backupDir=path.resolve(process.env.DATA_DIR||path.join(here,'data'),'backups');
const schemaVersion='0009';
const tables=[
 'branches','users','role_permissions','app_settings','travel_cases','umrah_hajj_cases',
 'umrah_hajj_travelers','umrah_hajj_documents','business_documents','portal_customers',
 'portal_requests','audit_logs'
];
const columns=Object.fromEntries(tables.map(name=>[name,db.prepare('PRAGMA table_info('+name+')').all().map(x=>x.name)]));
const countRows=()=>Object.fromEntries(tables.map(name=>[name,db.prepare('SELECT COUNT(*) n FROM '+name).get().n]));
function snapshot(){
 const data={};
 for(const name of tables)data[name]=db.prepare('SELECT * FROM '+name).all();
 return {format:'RAHI-ELITE-ULTIMATE-BACKUP',schemaVersion,createdAt:new Date().toISOString(),branchCount:db.prepare('SELECT COUNT(*) n FROM branches').get().n,counts:countRows(),data};
}
function validate(input){
 if(!input||typeof input!=='object'||input.format!=='RAHI-ELITE-ULTIMATE-BACKUP'||input.schemaVersion!==schemaVersion||!input.data||typeof input.data!=='object')throw new Error('Unsupported or invalid RAHI ELITE backup file.');
 for(const name of tables){
  const rows=input.data[name];
  if(!Array.isArray(rows))throw new Error('Backup is incomplete: missing '+name+'.');
  for(const row of rows){
   if(!row||typeof row!=='object'||Array.isArray(row))throw new Error('Invalid row in '+name+'.');
   const keys=Object.keys(row);
   if(keys.length!==columns[name].length||keys.some(k=>!columns[name].includes(k)))throw new Error('Column mismatch in '+name+'.');
   for(const col of columns[name])if(!Object.prototype.hasOwnProperty.call(row,col))throw new Error('Missing '+name+'.'+col+'.');
  }
 }
 const branches=new Set(input.data.branches.map(x=>x.id));
 if(!branches.size)throw new Error('Backup must contain at least one branch.');
 const owners=input.data.users.filter(x=>x.role==='owner'&&x.is_active===1&&!x.deleted_at);
 if(!owners.length)throw new Error('Backup must contain at least one active owner account.');
 for(const name of ['users','travel_cases','umrah_hajj_cases','business_documents','audit_logs']){
  for(const row of input.data[name])if(row.branch_id&&!branches.has(row.branch_id))throw new Error('Branch ownership reference is invalid in '+name+'.');
 }
 return {counts:Object.fromEntries(tables.map(name=>[name,input.data[name].length])),branches:input.data.branches.length,users:input.data.users.length};
}
function saveSafetySnapshot(){
 fs.mkdirSync(backupDir,{recursive:true,mode:0o700});
 fs.chmodSync(backupDir,0o700);
 const name='pre-restore-'+new Date().toISOString().replace(/[:.]/g,'-')+'-'+crypto.randomBytes(4).toString('hex')+'.json';
 const target=path.join(backupDir,name);
 fs.writeFileSync(target,JSON.stringify(snapshot()),{flag:'wx',mode:0o600});
 return name;
}
router.get('/manifest',(_req,res)=>res.json({format:'RAHI-ELITE-ULTIMATE-BACKUP',schemaVersion,tables,counts:countRows(),branches:db.prepare('SELECT id,code,name,is_main FROM branches WHERE deleted_at IS NULL ORDER BY is_main DESC,name').all(),encryption:'Client-side AES-256-GCM; PBKDF2-SHA-256; 250,000 iterations'}));
router.get('/export',(_req,res)=>{
 audit({actorUserId:_req.user.id,eventType:'backup.exported',targetType:'backup',targetId:new Date().toISOString(),details:{scope:'all-branches'}});
 const backup=snapshot();
 res.setHeader('Content-Disposition','attachment; filename="rahi-elite-backup.json"');
 res.json(backup);
});
router.get('/snapshots',(_req,res)=>{
 let items=[];
 try{fs.mkdirSync(backupDir,{recursive:true,mode:0o700});fs.chmodSync(backupDir,0o700);items=fs.readdirSync(backupDir).filter(n=>/^pre-restore-[a-zA-Z0-9T_-]+\.json$/.test(n)).map(name=>{const st=fs.statSync(path.join(backupDir,name));return {name,size:st.size,createdAt:st.mtime.toISOString()};}).sort((a,b)=>b.createdAt.localeCompare(a.createdAt));}catch{}
 res.json({items});
});
router.get('/snapshots/:name',(req,res)=>{
 const name=String(req.params.name||'');
 if(!/^pre-restore-[a-zA-Z0-9T_-]+\.json$/.test(name))return res.status(400).json({error:'Invalid snapshot name.'});
 try{const target=path.join(backupDir,name);const resolved=path.resolve(target);if(path.dirname(resolved)!==backupDir)return res.status(400).json({error:'Invalid snapshot path.'});const data=JSON.parse(fs.readFileSync(resolved,'utf8'));validate(data);res.json(data);}
 catch{return res.status(404).json({error:'Safety snapshot not found or invalid.'});}
});
router.post('/inspect',(req,res)=>{
 try{const result=validate(req.body?.backup);res.json({valid:true,...result,warning:'Restore replaces the current application data. A protected pre-restore server snapshot will be created first.'});}
 catch(e){res.status(400).json({valid:false,error:e.message});}
});
router.post('/restore',(req,res)=>{
 const {backup,confirmation,fingerprint}=req.body||{};
 if(confirmation!=='RESTORE RAHI ELITE DATA')return res.status(400).json({error:'The exact restore confirmation phrase is required.'});
 try{
  validate(backup);
  const actual=crypto.createHash('sha256').update(JSON.stringify(backup)).digest('hex');
  if(typeof fingerprint!=='string'||!/^[a-f0-9]{64}$/.test(fingerprint)||!crypto.timingSafeEqual(Buffer.from(actual),Buffer.from(fingerprint)))return res.status(400).json({error:'Backup fingerprint mismatch. Re-select and inspect the backup file.'});
 }catch(e){return res.status(400).json({error:e.message||'Invalid backup fingerprint.'});}
 let safetyName;
 try{safetyName=saveSafetySnapshot();}catch(e){return res.status(500).json({error:'Restore stopped: could not create the pre-restore safety snapshot.'});}
 const deleteOrder=[...tables].reverse();
 try{
  const apply=db.transaction(()=>{
   for(const name of deleteOrder)db.prepare('DELETE FROM '+name).run();
   for(const name of tables){
    const rows=backup.data[name];
    if(!rows.length)continue;
    const cols=columns[name];
    const stmt=db.prepare('INSERT INTO '+name+' ('+cols.join(',')+') VALUES ('+cols.map(()=>'?').join(',')+')');
    for(const row of rows)stmt.run(...cols.map(c=>row[c]));
   }
   const fk=db.pragma('foreign_key_check');
   if(fk.length)throw new Error('Foreign-key validation failed during restore.');
   db.prepare('DELETE FROM idempotency_records').run();
   const owner=db.prepare("SELECT COUNT(*) n FROM users WHERE role='owner' AND is_active=1 AND deleted_at IS NULL").get().n;
   if(!owner)throw new Error('Restore would leave no active owner.');
   const actorExists=db.prepare('SELECT id FROM users WHERE id=?').get(req.user.id);
   audit({actorUserId:actorExists?.id||null,eventType:'backup.restored',targetType:'backup',targetId:backup.createdAt,details:{restoredCounts:countRows(),safetySnapshot:safetyName}});
  });
  apply();
  res.json({ok:true,restoredCounts:countRows(),safetySnapshot:safetyName,message:'Restore completed. Existing browser sessions were not restored.'});
 }catch(e){
  res.status(400).json({error:'Restore rolled back; current database was not changed. '+e.message,safetySnapshot:safetyName});
 }
});
export default router;
