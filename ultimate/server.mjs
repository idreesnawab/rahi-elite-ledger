import express from 'express';
import session from 'express-session';
import SQLiteStoreFactory from 'connect-sqlite3';
import helmet from 'helmet';
import rateLimit from 'express-rate-limit';
import argon2 from 'argon2';
import { z } from 'zod';
import crypto from 'node:crypto';
import { db, audit } from './db.mjs';
import ownerRouter from './owner.mjs';
import travelRouter from './travel.mjs';
import umrahHajjRouter from './umrah-hajj.mjs';
import documentsRouter from './documents.mjs';
import portalRouter from './portal.mjs';
import backupRouter from './backup.mjs';

const app = express();
const SQLiteStore = SQLiteStoreFactory(session);
const PORT = Number(process.env.PORT || 3000);
const production = process.env.NODE_ENV === 'production';
if (production && !process.env.SESSION_SECRET) throw new Error('SESSION_SECRET is required in production.');
if (production && !process.env.BOOTSTRAP_TOKEN) throw new Error('BOOTSTRAP_TOKEN is required until the first owner is created.');
app.disable('x-powered-by');
app.use(helmet({ contentSecurityPolicy: { directives: { defaultSrc: ["'self'"], scriptSrc: ["'self'"], styleSrc: ["'self'"], imgSrc: ["'self'", 'data:'], objectSrc: ["'none'"], frameAncestors: ["'none'"] } } }));
app.use(express.json({ limit: '64mb' }));
app.use(session({
  name: 'rahi.sid',
  secret: process.env.SESSION_SECRET || 'development-only-change-me',
  resave: false,
  saveUninitialized: false,
  store: new SQLiteStore({ db: 'sessions.sqlite', dir: process.env.DATA_DIR || './data', table: 'sessions' }),
  cookie: { httpOnly: true, sameSite: 'strict', secure: production, maxAge: 1000 * 60 * 60 * 8 }
}));

const loginLimiter = rateLimit({ windowMs: 15 * 60 * 1000, limit: 8, standardHeaders: 'draft-7', legacyHeaders: false });
const ownerCount = () => db.prepare("SELECT COUNT(*) AS n FROM users WHERE role='owner' AND deleted_at IS NULL").get().n;
const safeUser = u => ({ id:u.id, fullName:u.full_name, email:u.email, role:u.role, branchId:u.branch_id, mustChangePassword:Boolean(u.must_change_password) });
const currentUser = req => req.session.userId ? db.prepare('SELECT * FROM users WHERE id=? AND is_active=1 AND deleted_at IS NULL').get(req.session.userId) : null;
const requireAuth = (req,res,next) => { const u=currentUser(req); if(!u) return res.status(401).json({error:'Authentication required'}); req.user=u; next(); };
const requirePermission = permission => (req,res,next) => {
  const allowed = db.prepare('SELECT allowed FROM role_permissions WHERE role=? AND permission=?').get(req.user.role, permission)?.allowed;
  if (req.user.role !== 'owner' && allowed !== 1) return res.status(403).json({error:'Permission denied'});
  next();
};
const safeEqual = (a,b) => { const x=Buffer.from(String(a)); const y=Buffer.from(String(b)); return x.length===y.length && crypto.timingSafeEqual(x,y); };
const csrf = (req,res,next) => {
  if (['GET','HEAD','OPTIONS'].includes(req.method)) return next();
  const token = req.get('x-csrf-token');
  if (!req.session.csrfToken || !token || !safeEqual(token, req.session.csrfToken)) return res.status(403).json({error:'Invalid request token'});
  next();
};
app.use('/api', (req,res,next) => {
  if (req.path === '/health' || req.path === '/auth/login' || req.path === '/auth/bootstrap' || req.path === '/portal/login') return next();
  return csrf(req,res,next);
});
app.use('/api', (req,res,next) => {
  if (!req.session.userId || ['/auth/change-password','/auth/logout','/auth/me'].includes(req.path)) return next();
  const user = db.prepare('SELECT must_change_password,is_active,deleted_at FROM users WHERE id=?').get(req.session.userId);
  if (!user || !user.is_active || user.deleted_at) return res.status(401).json({error:'Authentication required'});
  if (user.must_change_password) return res.status(403).json({error:'Change your temporary password before using the workspace'});
  next();
});
app.use('/api', (req,res,next) => {
  if (!['POST','PUT','PATCH','DELETE'].includes(req.method)) return next();
  const key = req.get('Idempotency-Key');
  if (!key) return next();
  if (!/^[0-9a-f-]{36}$/i.test(key)) return res.status(400).json({error:'Invalid idempotency key'});
  const actor = req.session.userId || req.session.portalCustomerId;
  if (!actor) return next();
  const requestHash = crypto.createHash('sha256').update(req.method+'|'+req.originalUrl+'|'+JSON.stringify(req.body ?? null)).digest('hex');
  const existing = db.prepare('SELECT * FROM idempotency_records WHERE actor_id=? AND idempotency_key=?').get(actor,key);
  if (existing) {
    if (existing.request_hash !== requestHash) return res.status(409).json({error:'Idempotency key was reused for a different request'});
    if (existing.status_code == null || existing.response_json == null) return res.status(409).json({error:'This change is already being processed'});
    return res.status(existing.status_code).type('application/json').send(existing.response_json);
  }
  db.prepare('INSERT INTO idempotency_records(actor_id,idempotency_key,request_hash) VALUES (?,?,?)').run(actor,key,requestHash);
  const originalJson = res.json.bind(res);
  res.json = body => {
    const status = res.statusCode;
    if (status >= 200 && status < 300) db.prepare('UPDATE idempotency_records SET status_code=?,response_json=? WHERE actor_id=? AND idempotency_key=?').run(status,JSON.stringify(body),actor,key);
    else db.prepare('DELETE FROM idempotency_records WHERE actor_id=? AND idempotency_key=?').run(actor,key);
    return originalJson(body);
  };
  return next();
});
app.get('/api/health', (_req,res) => res.json({ok:true, service:'rahi-elite-ultimate', database:'ready', ownerConfigured:ownerCount()>0}));
app.get('/api/auth/csrf', (req,res) => { req.session.csrfToken ||= crypto.randomBytes(32).toString('hex'); res.json({csrfToken:req.session.csrfToken}); });

app.post('/api/auth/bootstrap', loginLimiter, async (req,res) => {
  if (ownerCount() > 0) return res.status(409).json({error:'Initial owner is already configured'});
  const schema = z.object({ token:z.string().min(24), fullName:z.string().trim().min(2).max(100), email:z.string().email().max(254), password:z.string().min(12).max(128) });
  const parsed = schema.safeParse(req.body);
  if (!parsed.success) return res.status(400).json({error:'Invalid setup details'});
  if (!process.env.BOOTSTRAP_TOKEN || !safeEqual(parsed.data.token, process.env.BOOTSTRAP_TOKEN)) return res.status(403).json({error:'Setup authorization failed'});
  const id=crypto.randomUUID(), hash=await argon2.hash(parsed.data.password, {type:argon2.argon2id});
  try {
    const create = db.transaction(() => {
      if (ownerCount() > 0) throw new Error('OWNER_EXISTS');
      const branchId=crypto.randomUUID();
      db.prepare("INSERT INTO branches(id,code,name,is_main) VALUES (?,?,?,1)").run(branchId,'MAIN-001','Main Branch');
      db.prepare("INSERT INTO users(id,full_name,email,password_hash,role,branch_id) VALUES (?,?,?,?,?,?)").run(id,parsed.data.fullName,parsed.data.email,hash,'owner',branchId);
      audit({actorUserId:id,eventType:'owner.bootstrap',targetType:'user',targetId:id,branchId,details:{role:'owner'}});
    });
    create();
    req.session.regenerate(err => {
      if (err) return res.status(500).json({error:'Could not create secure session'});
      req.session.userId=id;
      req.session.csrfToken=crypto.randomBytes(32).toString('hex');
      res.status(201).json({user:safeUser(db.prepare('SELECT * FROM users WHERE id=?').get(id)),csrfToken:req.session.csrfToken});
    });
  } catch (e) { if(e.message==='OWNER_EXISTS') return res.status(409).json({error:'Initial owner is already configured'}); throw e; }
});

app.post('/api/auth/login', loginLimiter, async (req,res) => {
  const parsed=z.object({email:z.string().email().max(254),password:z.string().min(1).max(128)}).safeParse(req.body);
  if(!parsed.success) return res.status(400).json({error:'Invalid login details'});
  const user=db.prepare('SELECT * FROM users WHERE email=? COLLATE NOCASE AND is_active=1 AND deleted_at IS NULL').get(parsed.data.email);
  const ok=user ? await argon2.verify(user.password_hash,parsed.data.password).catch(()=>false) : false;
  if(!ok) { audit({eventType:'auth.login_failed',details:{}}); return res.status(401).json({error:'Email or password is incorrect'}); }
  req.session.regenerate(err => {
    if(err) return res.status(500).json({error:'Could not create session'});
    req.session.userId=user.id; req.session.csrfToken=crypto.randomBytes(32).toString('hex');
    db.prepare('UPDATE users SET last_login_at=datetime(\'now\'),updated_at=datetime(\'now\') WHERE id=?').run(user.id);
    audit({actorUserId:user.id,eventType:'auth.login',targetType:'user',targetId:user.id,branchId:user.branch_id});
    res.json({user:safeUser(user),csrfToken:req.session.csrfToken});
  });
});
app.post('/api/auth/logout', requireAuth, (req,res) => {
  audit({actorUserId:req.user.id,eventType:'auth.logout',targetType:'user',targetId:req.user.id,branchId:req.user.branch_id});
  req.session.destroy(()=>res.clearCookie('rahi.sid',{httpOnly:true,sameSite:'strict',secure:production}).json({ok:true}));
});
app.get('/api/auth/me', requireAuth, (req,res) => res.json({user:safeUser(req.user),csrfToken:req.session.csrfToken}));
app.get('/api/owner/status', requireAuth, requirePermission('dashboard.read'), (_req,res) => res.json({ownerConfigured:ownerCount()>0, roles:['owner','manager','accountant','agent','staff'], phase:1}));
const permissionKeys = ['dashboard.read','customers.read','customers.write','bookings.read','bookings.write','finance.read','finance.write','reports.read','staff.read','staff.manage','branches.read','branches.manage','settings.manage','audit.read'];
app.put('/api/owner/permissions', requireAuth, (req,res) => {
  if (req.user.role !== 'owner') return res.status(403).json({error:'Owner access required'});
  const parsed=z.object({role:z.enum(['manager','accountant','agent','staff']),permissions:z.record(z.boolean())}).safeParse(req.body);
  if(!parsed.success) return res.status(400).json({error:'Invalid permission update'});
  const entries=Object.entries(parsed.data.permissions);
  if(entries.length===0 || entries.some(([key])=>!permissionKeys.includes(key))) return res.status(400).json({error:'Unknown or empty permission set'});
  const apply=db.transaction(() => {
    const put=db.prepare("INSERT INTO role_permissions(role,permission,allowed,updated_at) VALUES (?,?,?,datetime('now')) ON CONFLICT(role,permission) DO UPDATE SET allowed=excluded.allowed,updated_at=datetime('now')");
    for(const [permission,allowed] of entries) put.run(parsed.data.role,permission,allowed?1:0);
    audit({actorUserId:req.user.id,eventType:'permissions.updated',targetType:'role',targetId:parsed.data.role,branchId:req.user.branch_id,details:{changed:entries.map(([permission])=>permission)}});
  });
  apply();
  res.json({ok:true,role:parsed.data.role,updated:entries.length});
});

app.post('/api/auth/change-password', requireAuth, async (req,res) => {
  const parsed=z.object({currentPassword:z.string().min(1).max(128),newPassword:z.string().min(12).max(128)}).safeParse(req.body);
  if(!parsed.success) return res.status(400).json({error:'New password must be at least 12 characters'});
  const user=db.prepare('SELECT password_hash FROM users WHERE id=?').get(req.user.id);
  const valid=await argon2.verify(user.password_hash,parsed.data.currentPassword).catch(()=>false);
  if(!valid) return res.status(401).json({error:'Current password is incorrect'});
  const hash=await argon2.hash(parsed.data.newPassword,{type:argon2.argon2id});
  db.prepare("UPDATE users SET password_hash=?,must_change_password=0,updated_at=datetime('now') WHERE id=?").run(hash,req.user.id);
  audit({actorUserId:req.user.id,eventType:'auth.password_changed',targetType:'user',targetId:req.user.id,branchId:req.user.branch_id});
  res.json({ok:true});
});

app.get('/api/audit', requireAuth, requirePermission('audit.read'), (req,res) => {
  const rows=db.prepare('SELECT id,actor_user_id,event_type,target_type,target_id,branch_id,details_json,created_at FROM audit_logs ORDER BY created_at DESC LIMIT 100').all();
  res.json({items:rows});
});
app.use('/api/owner', requireAuth, ownerRouter);
app.use('/api/travel', requireAuth, travelRouter);
app.use('/api/umrah-hajj', requireAuth, umrahHajjRouter);
app.use('/api/documents', requireAuth, documentsRouter);
app.use('/api/portal', portalRouter);
app.use('/api/backup', requireAuth, backupRouter);
app.use(express.static(new URL('./public', import.meta.url).pathname));
app.use((err,_req,res,_next) => { console.error('Request failed:',err?.message || 'unknown'); res.status(500).json({error:'Internal server error'}); });
app.listen(PORT,()=>console.log(`RAHI ELITE Ultimate Foundation listening on :${PORT}`));
