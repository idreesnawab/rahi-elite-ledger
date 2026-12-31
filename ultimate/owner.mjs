import { Router } from 'express';
import { z } from 'zod';
import crypto from 'node:crypto';
import argon2 from 'argon2';
import { db, audit } from './db.mjs';

const router=Router();
const isOwner=(req,res,next)=>req.user?.role==='owner'?next():res.status(403).json({error:'Owner access required'});
router.use(isOwner);
const profileSchema=z.object({
  agencyName:z.string().trim().min(2).max(120),
  legalName:z.string().trim().max(160).optional().default(''),
  email:z.string().trim().email().max(254),
  phone:z.string().trim().max(40).optional().default(''),
  alternatePhone:z.string().trim().max(40).optional().default(''),
  address:z.string().trim().max(300).optional().default(''),
  city:z.string().trim().max(100).optional().default(''),
  country:z.string().trim().max(100).optional().default('Pakistan'),
  currency:z.enum(['PKR','SAR','USD']).default('PKR'),
  timezone:z.string().trim().max(60).default('Asia/Karachi')
});
const readSetting=(key,fallback)=>{const row=db.prepare('SELECT value_json FROM app_settings WHERE key=?').get(key);if(!row)return fallback;try{return JSON.parse(row.value_json)}catch{return fallback}};
const writeSetting=(key,value,userId)=>db.prepare("INSERT INTO app_settings(key,value_json,updated_by,updated_at) VALUES (?,?,?,datetime('now')) ON CONFLICT(key) DO UPDATE SET value_json=excluded.value_json,updated_by=excluded.updated_by,updated_at=datetime('now')").run(key,JSON.stringify(value),userId);
const permissionKeys=["dashboard.read","customers.read","customers.write","bookings.read","bookings.write","finance.read","finance.write","reports.read","staff.read","staff.manage","branches.read","branches.manage","settings.manage","audit.read"];
const publicBranch=b=>({id:b.id,code:b.code,name:b.name,isMain:Boolean(b.is_main),isActive:Boolean(b.is_active),createdAt:b.created_at,staffCount:db.prepare("SELECT COUNT(*) n FROM users WHERE branch_id=? AND role!='owner' AND deleted_at IS NULL").get(b.id).n,activeStaffCount:db.prepare("SELECT COUNT(*) n FROM users WHERE branch_id=? AND role!='owner' AND is_active=1 AND deleted_at IS NULL").get(b.id).n});
router.get('/dashboard',(req,res)=>{
 const staff=db.prepare("SELECT COUNT(*) n FROM users WHERE role!='owner' AND deleted_at IS NULL").get().n;
 const activeStaff=db.prepare("SELECT COUNT(*) n FROM users WHERE role!='owner' AND is_active=1 AND deleted_at IS NULL").get().n;
 const branches=db.prepare("SELECT COUNT(*) n FROM branches WHERE is_active=1 AND deleted_at IS NULL").get().n;
 const profile=readSetting('business.profile',null);
 const recent=db.prepare("SELECT a.id,a.event_type,a.target_type,a.target_id,a.created_at,u.full_name actor_name FROM audit_logs a LEFT JOIN users u ON u.id=a.actor_user_id ORDER BY a.created_at DESC,a.rowid DESC LIMIT 8").all();
 res.json({metrics:{staff,activeStaff,branches,ownerAccounts:db.prepare("SELECT COUNT(*) n FROM users WHERE role='owner' AND deleted_at IS NULL").get().n},profileConfigured:Boolean(profile),agencyName:profile?.agencyName||'RAHI ELITE',recentActivity:recent});
});
router.get('/profile',(req,res)=>res.json({profile:readSetting('business.profile',{agencyName:'RAHI ELITE TRAVEL AGENCY',legalName:'',email:'',phone:'',alternatePhone:'',address:'',city:'',country:'Pakistan',currency:'PKR',timezone:'Asia/Karachi'})}));
router.put('/profile',isOwner,(req,res)=>{
 const parsed=profileSchema.safeParse(req.body);if(!parsed.success)return res.status(400).json({error:'Please check the agency profile fields'});
 writeSetting('business.profile',parsed.data,req.user.id);
 audit({actorUserId:req.user.id,eventType:'business.profile.updated',targetType:'business_profile',targetId:'business.profile',branchId:req.user.branch_id,details:{fields:Object.keys(parsed.data)}});
 res.json({ok:true,profile:parsed.data});
});
router.get('/branches',(req,res)=>res.json({items:db.prepare('SELECT * FROM branches WHERE deleted_at IS NULL ORDER BY is_main DESC,name COLLATE NOCASE').all().map(publicBranch)}));
router.post('/branches',isOwner,(req,res)=>{
 const p=z.object({code:z.string().trim().min(2).max(20).regex(/^[A-Za-z0-9_-]+$/),name:z.string().trim().min(2).max(100)}).safeParse(req.body);
 if(!p.success)return res.status(400).json({error:'Enter a valid branch code and name'});
 const id=crypto.randomUUID();
 try{db.prepare('INSERT INTO branches(id,code,name,is_main) VALUES (?,?,?,0)').run(id,p.data.code.toUpperCase(),p.data.name)}
 catch(e){if(String(e.code||'').includes('CONSTRAINT'))return res.status(409).json({error:'Branch code already exists'});throw e}
 audit({actorUserId:req.user.id,eventType:'branch.created',targetType:'branch',targetId:id,branchId:req.user.branch_id,details:{code:p.data.code.toUpperCase(),name:p.data.name}});
 res.status(201).json({branch:publicBranch(db.prepare('SELECT * FROM branches WHERE id=?').get(id))});
});
router.patch('/branches/:id',isOwner,(req,res)=>{
 const p=z.object({name:z.string().trim().min(2).max(100).optional(),isActive:z.boolean().optional()}).refine(v=>Object.keys(v).length>0).safeParse(req.body);
 if(!p.success)return res.status(400).json({error:'Invalid branch update'});
 const branch=db.prepare('SELECT * FROM branches WHERE id=? AND deleted_at IS NULL').get(req.params.id);
 if(!branch)return res.status(404).json({error:'Branch not found'});
 if(branch.is_main&&p.data.isActive===false)return res.status(400).json({error:'The main branch cannot be deactivated'});
 if(p.data.isActive===false){const assigned=db.prepare('SELECT COUNT(*) n FROM users WHERE branch_id=? AND is_active=1 AND deleted_at IS NULL').get(branch.id).n;if(assigned)return res.status(409).json({error:'Move or deactivate assigned staff before deactivating this branch'});}
 db.prepare("UPDATE branches SET name=COALESCE(?,name),is_active=COALESCE(?,is_active),updated_at=datetime('now') WHERE id=?").run(p.data.name??null,p.data.isActive===undefined?null:(p.data.isActive?1:0),branch.id);
 audit({actorUserId:req.user.id,eventType:'branch.updated',targetType:'branch',targetId:branch.id,branchId:req.user.branch_id,details:p.data});
 res.json({branch:publicBranch(db.prepare('SELECT * FROM branches WHERE id=?').get(branch.id))});
});
router.get('/permissions',(req,res)=>{
 const roles=['manager','accountant','agent','staff'];
 const rows=db.prepare('SELECT role,permission,allowed FROM role_permissions WHERE role IN (?,?,?,?)').all(...roles);
 const matrix=Object.fromEntries(roles.map(role=>[role,Object.fromEntries(permissionKeys.map(key=>[key,false]))]));
 for(const row of rows)if(matrix[row.role]&&permissionKeys.includes(row.permission))matrix[row.role][row.permission]=Boolean(row.allowed);
 res.json({permissionKeys,roles,matrix});
});
router.put('/permissions',(req,res)=>{
 const p=z.object({role:z.enum(['manager','accountant','agent','staff']),permissions:z.record(z.boolean())}).safeParse(req.body);
 if(!p.success)return res.status(400).json({error:'Invalid permission update'});
 const entries=Object.entries(p.data.permissions);
 if(entries.length!==permissionKeys.length||entries.some(([key])=>!permissionKeys.includes(key)))return res.status(400).json({error:'Submit the complete known permission set'});
 const apply=db.transaction(()=>{
  const put=db.prepare("INSERT INTO role_permissions(role,permission,allowed,updated_at) VALUES (?,?,?,datetime('now')) ON CONFLICT(role,permission) DO UPDATE SET allowed=excluded.allowed,updated_at=datetime('now')");
  for(const [key,allowed] of entries)put.run(p.data.role,key,allowed?1:0);
  audit({actorUserId:req.user.id,eventType:'permissions.updated',targetType:'role',targetId:p.data.role,branchId:req.user.branch_id,details:{enabled:entries.filter(([,v])=>v).map(([k])=>k)}});
 });
 apply();res.json({ok:true,role:p.data.role,updated:entries.length});
});
router.get('/staff',(req,res)=>{
 const items=db.prepare("SELECT u.id,u.full_name,u.email,u.role,u.branch_id,u.is_active,u.last_login_at,u.created_at,b.name branch_name FROM users u LEFT JOIN branches b ON b.id=u.branch_id WHERE u.role!='owner' AND u.deleted_at IS NULL ORDER BY u.created_at DESC").all();
 res.json({items:items.map(u=>({id:u.id,fullName:u.full_name,email:u.email,role:u.role,branchId:u.branch_id,branchName:u.branch_name,isActive:Boolean(u.is_active),lastLoginAt:u.last_login_at,createdAt:u.created_at}))});
});
router.post('/staff',isOwner,async(req,res)=>{
 const p=z.object({fullName:z.string().trim().min(2).max(100),email:z.string().trim().email().max(254),role:z.enum(['manager','accountant','agent','staff']),branchId:z.string().uuid(),password:z.string().min(12).max(128)}).safeParse(req.body);
 if(!p.success)return res.status(400).json({error:'Enter valid staff details. Password must be at least 12 characters.'});
 const branch=db.prepare('SELECT id FROM branches WHERE id=? AND is_active=1 AND deleted_at IS NULL').get(p.data.branchId);if(!branch)return res.status(400).json({error:'Select an active branch'});
 const id=crypto.randomUUID(),hash=await argon2.hash(p.data.password,{type:argon2.argon2id});
 try{db.prepare('INSERT INTO users(id,full_name,email,password_hash,role,branch_id,must_change_password) VALUES (?,?,?,?,?,?,1)').run(id,p.data.fullName,p.data.email,hash,p.data.role,p.data.branchId)}
 catch(e){if(String(e.code||'').includes('CONSTRAINT'))return res.status(409).json({error:'An account with this email already exists'});throw e}
 audit({actorUserId:req.user.id,eventType:'staff.created',targetType:'user',targetId:id,branchId:p.data.branchId,details:{role:p.data.role}});
 res.status(201).json({staff:{id,fullName:p.data.fullName,email:p.data.email,role:p.data.role,branchId:p.data.branchId,isActive:true,mustChangePassword:true}});
});
router.patch('/staff/:id',isOwner,(req,res)=>{
 const p=z.object({fullName:z.string().trim().min(2).max(100).optional(),role:z.enum(['manager','accountant','agent','staff']).optional(),branchId:z.string().uuid().optional(),isActive:z.boolean().optional()}).refine(v=>Object.keys(v).length>0).safeParse(req.body);
 if(!p.success)return res.status(400).json({error:'Invalid staff update'});
 const user=db.prepare("SELECT * FROM users WHERE id=? AND role!='owner' AND deleted_at IS NULL").get(req.params.id);if(!user)return res.status(404).json({error:'Staff account not found'});
 if(p.data.branchId&&!db.prepare('SELECT id FROM branches WHERE id=? AND is_active=1 AND deleted_at IS NULL').get(p.data.branchId))return res.status(400).json({error:'Select an active branch'});
 db.prepare("UPDATE users SET full_name=COALESCE(?,full_name),role=COALESCE(?,role),branch_id=COALESCE(?,branch_id),is_active=COALESCE(?,is_active),updated_at=datetime('now') WHERE id=?").run(p.data.fullName??null,p.data.role??null,p.data.branchId??null,p.data.isActive===undefined?null:(p.data.isActive?1:0),user.id);
 audit({actorUserId:req.user.id,eventType:'staff.updated',targetType:'user',targetId:user.id,branchId:p.data.branchId||user.branch_id,details:p.data});
 res.json({ok:true});
});
router.post('/staff/:id/reset-password',async(req,res)=>{
 const p=z.object({password:z.string().min(12).max(128)}).safeParse(req.body);
 if(!p.success)return res.status(400).json({error:'Temporary password must be at least 12 characters'});
 const user=db.prepare("SELECT id,branch_id FROM users WHERE id=? AND role!='owner' AND deleted_at IS NULL").get(req.params.id);
 if(!user)return res.status(404).json({error:'Staff account not found'});
 const hash=await argon2.hash(p.data.password,{type:argon2.argon2id});
 db.prepare("UPDATE users SET password_hash=?,must_change_password=1,updated_at=datetime('now') WHERE id=?").run(hash,user.id);
 audit({actorUserId:req.user.id,eventType:'staff.password_reset',targetType:'user',targetId:user.id,branchId:user.branch_id,details:{mustChangePassword:true}});
 res.json({ok:true,mustChangePassword:true});
});

router.get('/portal-customers',(req,res)=>{
 const items=db.prepare('SELECT id,full_name,email,phone,is_active,last_login_at,created_at FROM portal_customers ORDER BY created_at DESC').all();
 res.json({items:items.map(c=>({id:c.id,fullName:c.full_name,email:c.email,phone:c.phone,isActive:Boolean(c.is_active),lastLoginAt:c.last_login_at,createdAt:c.created_at}))});
});
router.post('/portal-customers',async(req,res)=>{
 const p=z.object({fullName:z.string().trim().min(2).max(100),email:z.string().trim().email().max(254),phone:z.string().trim().min(7).max(40),password:z.string().min(12).max(128)}).safeParse(req.body);
 if(!p.success)return res.status(400).json({error:'Enter valid customer details; temporary password must be at least 12 characters'});
 const id=crypto.randomUUID(),hash=await argon2.hash(p.data.password,{type:argon2.argon2id});
 try{db.prepare('INSERT INTO portal_customers(id,full_name,email,phone,password_hash,created_by) VALUES (?,?,?,?,?,?)').run(id,p.data.fullName,p.data.email,p.data.phone,hash,req.user.id)}
 catch(e){if(String(e.code||'').includes('CONSTRAINT'))return res.status(409).json({error:'A portal account already exists for this email'});throw e}
 audit({actorUserId:req.user.id,eventType:'portal.customer_created',targetType:'portal_customer',targetId:id,branchId:req.user.branch_id,details:{}});
 res.status(201).json({customer:{id,fullName:p.data.fullName,email:p.data.email,phone:p.data.phone,mustChangePassword:true}});
});
router.post('/portal-customers/:id/reset-password',async(req,res)=>{
 const p=z.object({password:z.string().min(12).max(128)}).safeParse(req.body);
 if(!p.success)return res.status(400).json({error:'Temporary password must contain at least 12 characters'});
 const c=db.prepare('SELECT id FROM portal_customers WHERE id=?').get(req.params.id);if(!c)return res.status(404).json({error:'Portal customer not found'});
 const hash=await argon2.hash(p.data.password,{type:argon2.argon2id});
 db.prepare("UPDATE portal_customers SET password_hash=?,must_change_password=1,updated_at=datetime('now') WHERE id=?").run(hash,c.id);
 audit({actorUserId:req.user.id,eventType:'portal.customer_password_reset',targetType:'portal_customer',targetId:c.id,branchId:req.user.branch_id,details:{mustChangePassword:true}});
 res.json({ok:true,mustChangePassword:true});
});
router.patch('/portal-customers/:id',(req,res)=>{
 const p=z.object({isActive:z.boolean()}).safeParse(req.body);if(!p.success)return res.status(400).json({error:'Invalid customer account update'});
 const c=db.prepare('SELECT id FROM portal_customers WHERE id=?').get(req.params.id);if(!c)return res.status(404).json({error:'Portal customer not found'});
 db.prepare("UPDATE portal_customers SET is_active=?,updated_at=datetime('now') WHERE id=?").run(p.data.isActive?1:0,c.id);
 audit({actorUserId:req.user.id,eventType:'portal.customer_status_changed',targetType:'portal_customer',targetId:c.id,branchId:req.user.branch_id,details:{isActive:p.data.isActive}});
 res.json({ok:true});
});
router.get('/portal-requests',(req,res)=>{
 const items=db.prepare("SELECT r.*,c.full_name,c.email,c.phone FROM portal_requests r JOIN portal_customers c ON c.id=r.portal_customer_id ORDER BY CASE r.status WHEN 'pending' THEN 0 WHEN 'in_progress' THEN 1 ELSE 2 END,r.created_at DESC LIMIT 200").all();
 res.json({items:items.map(r=>({id:r.id,customerName:r.full_name,email:r.email,phone:r.phone,requestType:r.request_type,serviceType:r.service_type,message:r.message,preferredDate:r.preferred_date,status:r.status,createdAt:r.created_at}))});
});
router.patch('/portal-requests/:id',(req,res)=>{
 const p=z.object({status:z.enum(['pending','in_progress','resolved','rejected'])}).safeParse(req.body);if(!p.success)return res.status(400).json({error:'Invalid request status'});
 const r=db.prepare('SELECT id FROM portal_requests WHERE id=?').get(req.params.id);if(!r)return res.status(404).json({error:'Portal request not found'});
 db.prepare("UPDATE portal_requests SET status=?,updated_at=datetime('now') WHERE id=?").run(p.data.status,r.id);
 audit({actorUserId:req.user.id,eventType:'portal.request_status_changed',targetType:'portal_request',targetId:r.id,branchId:req.user.branch_id,details:{status:p.data.status}});
 res.json({ok:true});
});
router.get('/audit',(req,res)=>res.json({items:db.prepare("SELECT a.id,a.event_type,a.target_type,a.target_id,a.created_at,u.full_name actor_name FROM audit_logs a LEFT JOIN users u ON u.id=a.actor_user_id ORDER BY a.created_at DESC,a.rowid DESC LIMIT 100").all()}));
export default router;
