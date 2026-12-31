import { Router } from 'express';
import { z } from 'zod';
import crypto from 'node:crypto';
import { db, audit } from './db.mjs';

const router=Router();
const types=['umrah','hajj','visa','ticket','hotel','transport','tour'];
const statuses=['pending','processing','confirmed','completed','cancelled','on_hold'];
const schema=z.object({
 serviceType:z.enum(types),
 customerName:z.string().trim().min(2).max(120),
 customerPhone:z.string().trim().max(40).default(''),
 referenceNo:z.string().trim().max(100).default(''),
 providerName:z.string().trim().max(120).default(''),
 origin:z.string().trim().max(120).default(''),
 destination:z.string().trim().max(120).default(''),
 startDate:z.string().regex(/^\d{4}-\d{2}-\d{2}$/).nullable().optional(),
 endDate:z.string().regex(/^\d{4}-\d{2}-\d{2}$/).nullable().optional(),
 passengerCount:z.number().int().min(1).max(500).default(1),
 status:z.enum(statuses).default('pending'),
 details:z.string().trim().max(4000).default(''),
 internalNotes:z.string().trim().max(4000).default('')
}).superRefine((v,ctx)=>{if(v.startDate&&v.endDate&&v.endDate<v.startDate)ctx.addIssue({code:'custom',path:['endDate'],message:'End date must not be before start date'});});
const can=(req,permission)=>req.user.role==='owner'||db.prepare('SELECT allowed FROM role_permissions WHERE role=? AND permission=?').get(req.user.role,permission)?.allowed===1;
const guard=permission=>(req,res,next)=>can(req,permission)?next():res.status(403).json({error:'Permission denied'});
const scope=req=>req.user.role==='owner'?'': ' AND branch_id=?';
const scopeArgs=req=>req.user.role==='owner'?[]:[req.user.branch_id];
const map=r=>({id:r.id,branchId:r.branch_id,serviceType:r.service_type,customerName:r.customer_name,customerPhone:r.customer_phone,referenceNo:r.reference_no,providerName:r.provider_name,origin:r.origin,destination:r.destination,startDate:r.start_date,endDate:r.end_date,passengerCount:r.passenger_count,status:r.status,details:r.details,internalNotes:r.internal_notes,createdAt:r.created_at,updatedAt:r.updated_at});
const columns=['service_type','customer_name','customer_phone','reference_no','provider_name','origin','destination','start_date','end_date','passenger_count','status','details','internal_notes'];
const values=v=>[v.serviceType,v.customerName,v.customerPhone,v.referenceNo,v.providerName,v.origin,v.destination,v.startDate||null,v.endDate||null,v.passengerCount,v.status,v.details,v.internalNotes];

router.get('/meta',guard('bookings.read'),(req,res)=>{
 const branches=db.prepare("SELECT id,code,name FROM branches WHERE is_active=1 AND deleted_at IS NULL ORDER BY is_main DESC,name").all();
 res.json({serviceTypes:types,statuses,branches:req.user.role==='owner'?branches:branches.filter(b=>b.id===req.user.branch_id),isOwner:req.user.role==='owner',canWrite:can(req,'bookings.write')});
});
router.get('/',guard('bookings.read'),(req,res)=>{
 const p=z.object({type:z.enum(types).optional(),status:z.enum(statuses).optional(),q:z.string().trim().max(100).optional(),limit:z.coerce.number().int().min(1).max(200).default(100)}).safeParse(req.query);
 if(!p.success)return res.status(400).json({error:'Invalid search filters'});
 let sql='SELECT * FROM travel_cases WHERE deleted_at IS NULL'+scope(req),args=[...scopeArgs(req)];
 if(p.data.type){sql+=' AND service_type=?';args.push(p.data.type)}
 if(p.data.status){sql+=' AND status=?';args.push(p.data.status)}
 if(p.data.q){sql+=" AND (customer_name LIKE ? OR customer_phone LIKE ? OR reference_no LIKE ? OR provider_name LIKE ?)";const q='%'+p.data.q+'%';args.push(q,q,q,q)}
 sql+=' ORDER BY updated_at DESC LIMIT ?';args.push(p.data.limit);
 res.json({items:db.prepare(sql).all(...args).map(map)});
});
router.post('/',guard('bookings.write'),(req,res)=>{
 const p=schema.safeParse(req.body);if(!p.success)return res.status(400).json({error:p.error.issues[0]?.message||'Invalid travel record'});
 const branchId=req.user.role==='owner'?(typeof req.body.branchId==='string'?req.body.branchId:req.user.branch_id):req.user.branch_id;
 if(!branchId||!db.prepare('SELECT id FROM branches WHERE id=? AND is_active=1 AND deleted_at IS NULL').get(branchId))return res.status(400).json({error:'Select an active branch'});
 const id=crypto.randomUUID(),v=p.data;
 db.prepare(`INSERT INTO travel_cases(id,branch_id,${columns.join(',')},created_by,updated_by) VALUES (${columns.map(()=>'?').concat(['?','?']).join(',')})`).run(id,branchId,...values(v),req.user.id,req.user.id);
 audit({actorUserId:req.user.id,eventType:'travel_case.created',targetType:'travel_case',targetId:id,branchId,details:{serviceType:v.serviceType,status:v.status}});
 res.status(201).json({item:map(db.prepare('SELECT * FROM travel_cases WHERE id=?').get(id))});
});
router.patch('/:id',guard('bookings.write'),(req,res)=>{
 const p=schema.partial().safeParse(req.body);if(!p.success||Object.keys(req.body).some(k=>!['serviceType','customerName','customerPhone','referenceNo','providerName','origin','destination','startDate','endDate','passengerCount','status','details','internalNotes'].includes(k)))return res.status(400).json({error:p.error?.issues[0]?.message||'Invalid update'});
 const old=db.prepare('SELECT * FROM travel_cases WHERE id=? AND deleted_at IS NULL'+scope(req)).get(req.params.id,...scopeArgs(req));
 if(!old)return res.status(404).json({error:'Travel record not found'});
 const merged={serviceType:old.service_type,customerName:old.customer_name,customerPhone:old.customer_phone,referenceNo:old.reference_no,providerName:old.provider_name,origin:old.origin,destination:old.destination,startDate:old.start_date,endDate:old.end_date,passengerCount:old.passenger_count,status:old.status,details:old.details,internalNotes:old.internal_notes,...p.data};
 const valid=schema.safeParse(merged);if(!valid.success)return res.status(400).json({error:valid.error.issues[0]?.message||'Invalid travel record'});
 const v=valid.data;
 db.prepare(`UPDATE travel_cases SET ${columns.map(c=>c+'=?').join(',')},updated_by=?,updated_at=datetime('now') WHERE id=?`).run(...values(v),req.user.id,old.id);
 audit({actorUserId:req.user.id,eventType:'travel_case.updated',targetType:'travel_case',targetId:old.id,branchId:old.branch_id,details:{fields:Object.keys(p.data)}});
 res.json({item:map(db.prepare('SELECT * FROM travel_cases WHERE id=?').get(old.id))});
});
router.delete('/:id',guard('bookings.write'),(req,res)=>{
 const old=db.prepare('SELECT * FROM travel_cases WHERE id=? AND deleted_at IS NULL'+scope(req)).get(req.params.id,...scopeArgs(req));
 if(!old)return res.status(404).json({error:'Travel record not found'});
 db.prepare("UPDATE travel_cases SET deleted_at=datetime('now'),updated_by=?,updated_at=datetime('now') WHERE id=?").run(req.user.id,old.id);
 audit({actorUserId:req.user.id,eventType:'travel_case.archived',targetType:'travel_case',targetId:old.id,branchId:old.branch_id});
 res.json({ok:true});
});
export default router;
