import { Router } from 'express';
import { z } from 'zod';
import crypto from 'node:crypto';
import argon2 from 'argon2';
import rateLimit from 'express-rate-limit';
import { db, audit } from './db.mjs';
const router=Router();
const loginLimiter=rateLimit({windowMs:15*60*1000,limit:6,standardHeaders:'draft-7',legacyHeaders:false});
const safeCustomer=c=>({id:c.id,fullName:c.full_name,email:c.email,phone:c.phone,mustChangePassword:Boolean(c.must_change_password)});
const requireCustomer=(allowPasswordChange=false)=>(req,res,next)=>{
 const id=req.session.portalCustomerId;
 const c=id?db.prepare('SELECT * FROM portal_customers WHERE id=? AND is_active=1').get(id):null;
 if(!c)return res.status(401).json({error:'Customer sign-in required'});
 if(c.must_change_password&&!allowPasswordChange)return res.status(403).json({error:'Change your temporary password before using the portal'});
 req.portalCustomer=c;next();
};
const cleanPhone=v=>String(v||'').replace(/[\s().-]/g,'');
const safeBooking=r=>({id:r.id,serviceType:r.service_type,referenceNo:r.reference_no,providerName:r.provider_name,origin:r.origin,destination:r.destination,startDate:r.start_date,endDate:r.end_date,passengerCount:r.passenger_count,status:r.status,details:r.details,updatedAt:r.updated_at});
router.post('/login',loginLimiter,async(req,res)=>{
 const p=z.object({email:z.string().email().max(254),password:z.string().min(1).max(128)}).safeParse(req.body);
 if(!p.success)return res.status(400).json({error:'Enter a valid email and password'});
 const c=db.prepare('SELECT * FROM portal_customers WHERE email=? COLLATE NOCASE AND is_active=1').get(p.data.email);
 const ok=c?await argon2.verify(c.password_hash,p.data.password).catch(()=>false):false;
 if(!ok){audit({eventType:'portal.login_failed',details:{}});return res.status(401).json({error:'Email or password is incorrect'});}
 req.session.regenerate(err=>{
  if(err)return res.status(500).json({error:'Could not create secure session'});
  req.session.portalCustomerId=c.id;req.session.csrfToken=crypto.randomBytes(32).toString('hex');
  db.prepare("UPDATE portal_customers SET last_login_at=datetime('now') WHERE id=?").run(c.id);
  audit({eventType:'portal.login',targetType:'portal_customer',targetId:c.id,details:{}});
  res.json({customer:safeCustomer(c),csrfToken:req.session.csrfToken});
 });
});
router.get('/me',requireCustomer(true),(req,res)=>res.json({customer:safeCustomer(req.portalCustomer),csrfToken:req.session.csrfToken}));
router.post('/logout',requireCustomer(true),(req,res)=>{
 audit({eventType:'portal.logout',targetType:'portal_customer',targetId:req.portalCustomer.id,details:{}});
 req.session.destroy(()=>res.clearCookie('rahi.sid',{httpOnly:true,sameSite:'strict',secure:process.env.NODE_ENV==='production'}).json({ok:true}));
});
router.post('/change-password',requireCustomer(true),async(req,res)=>{
 const p=z.object({currentPassword:z.string().min(1).max(128),newPassword:z.string().min(12).max(128)}).safeParse(req.body);
 if(!p.success)return res.status(400).json({error:'New password must contain at least 12 characters'});
 const ok=await argon2.verify(req.portalCustomer.password_hash,p.data.currentPassword).catch(()=>false);
 if(!ok)return res.status(401).json({error:'Current password is incorrect'});
 const hash=await argon2.hash(p.data.newPassword,{type:argon2.argon2id});
 db.prepare("UPDATE portal_customers SET password_hash=?,must_change_password=0,updated_at=datetime('now') WHERE id=?").run(hash,req.portalCustomer.id);
 audit({eventType:'portal.password_changed',targetType:'portal_customer',targetId:req.portalCustomer.id,details:{}});
 res.json({ok:true});
});
router.get('/dashboard',requireCustomer(),(req,res)=>{
 const c=req.portalCustomer,phone=cleanPhone(c.phone);
 const travel=db.prepare("SELECT * FROM travel_cases WHERE deleted_at IS NULL AND replace(replace(replace(replace(customer_phone,' ',''),'-',''),'(',''),')','')=? ORDER BY updated_at DESC LIMIT 100").all(phone).map(safeBooking);
 const umrah=db.prepare("SELECT service_type,reference_no,package_name,departure_date,return_date,visa_status,booking_status,travelers_count,makkah_hotel,madinah_hotel,airline,flight_details,transport_details,ziyarat_details,currency,updated_at FROM umrah_hajj_cases WHERE deleted_at IS NULL AND replace(replace(replace(replace(customer_phone,' ',''),'-',''),'(',''),')','')=? ORDER BY updated_at DESC LIMIT 100").all(phone);
 const docs=db.prepare("SELECT id,document_type,document_no,issue_date,due_date,currency,items_json,subtotal,discount,total,paid_amount,status FROM business_documents WHERE deleted_at IS NULL AND ((customer_email<>'' AND customer_email=? COLLATE NOCASE) OR (customer_phone<>'' AND replace(replace(replace(replace(customer_phone,' ',''),'-',''),'(',''),')','')=?)) ORDER BY issue_date DESC LIMIT 100").all(c.email,phone).map(d=>({id:d.id,documentType:d.document_type,documentNo:d.document_no,issueDate:d.issue_date,dueDate:d.due_date,currency:d.currency,items:JSON.parse(d.items_json),subtotal:d.subtotal,discount:d.discount,total:d.total,paidAmount:d.paid_amount,balance:Math.max(0,d.total-d.paid_amount),status:d.status}));
 const today=new Intl.DateTimeFormat('en-CA',{timeZone:'Asia/Karachi'}).format(new Date());
 const reminders=docs.filter(d=>d.balance>0&&d.dueDate&&d.dueDate<=today).map(d=>({type:'payment_due',message:'Payment balance is due for '+d.documentNo,documentNo:d.documentNo,dueDate:d.dueDate,balance:d.balance,currency:d.currency}));
 const upcoming=[...travel.filter(x=>x.startDate&&x.startDate>=today).map(x=>({type:'travel',message:x.serviceType.toUpperCase()+' service is scheduled',date:x.startDate,referenceNo:x.referenceNo})),...umrah.filter(x=>x.departure_date&&x.departure_date>=today).map(x=>({type:'pilgrimage',message:x.service_type.toUpperCase()+' departure is scheduled',date:x.departure_date,referenceNo:x.reference_no}))];
 const requests=db.prepare('SELECT id,request_type,service_type,message,preferred_date,status,created_at FROM portal_requests WHERE portal_customer_id=? ORDER BY created_at DESC LIMIT 50').all(c.id).map(r=>({id:r.id,requestType:r.request_type,serviceType:r.service_type,message:r.message,preferredDate:r.preferred_date,status:r.status,createdAt:r.created_at}));
 res.json({customer:safeCustomer(c),travel,umrah,documents:docs,reminders,upcoming,requests});
});
router.post('/requests',requireCustomer(),(req,res)=>{
 const p=z.object({requestType:z.enum(['booking','support','complaint']),serviceType:z.enum(['umrah','hajj','visa','ticket','hotel','transport','tour']).optional(),message:z.string().trim().min(8).max(3000),preferredDate:z.string().regex(/^\d{4}-\d{2}-\d{2}$/).nullable().optional()}).safeParse(req.body);
 if(!p.success)return res.status(400).json({error:'Enter a request message of at least 8 characters'});
 if(p.data.requestType==='booking'&&!p.data.serviceType)return res.status(400).json({error:'Choose a service for your booking request'});
 const id=crypto.randomUUID();
 db.prepare("INSERT INTO portal_requests(id,portal_customer_id,request_type,service_type,message,preferred_date) VALUES (?,?,?,?,?,?)").run(id,req.portalCustomer.id,p.data.requestType,p.data.serviceType||null,p.data.message,p.data.preferredDate||null);
 audit({eventType:'portal.request_submitted',targetType:'portal_request',targetId:id,details:{requestType:p.data.requestType}});
 res.status(201).json({ok:true,id,status:'pending',message:'Your request has been sent to the agency.'});
});
export default router;
