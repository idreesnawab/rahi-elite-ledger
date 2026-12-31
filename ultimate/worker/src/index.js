/**
 * RAHI ELITE Ultimate — isolated Cloudflare Worker migration entrypoint.
 * Business routes remain closed until their security and data rules are ported.
 */
const REQUIRED_COLUMNS = {
  auth_attempts:["scope","subject_hash","window_started_at","attempts","locked_until","updated_at"],
  app_settings:["key","value_json","updated_by","updated_at"],
  audit_logs:["id","actor_user_id","event_type","target_type","target_id","branch_id","ip_hash","details_json","created_at"],
  branches:["id","code","name","is_main","is_active","created_at","updated_at","deleted_at"],
  business_documents:["id","branch_id","document_type","document_no","customer_name","customer_phone","customer_email","issue_date","due_date","currency","items_json","subtotal","discount","total","paid_amount","status","subject","notes","terms","created_by","updated_by","created_at","updated_at","deleted_at"],
  idempotency_records:["actor_id","idempotency_key","request_hash","status_code","response_json","created_at"],
  portal_customers:["id","full_name","email","phone","password_hash","is_active","must_change_password","last_login_at","created_by","created_at","updated_at"],
  portal_requests:["id","portal_customer_id","request_type","service_type","message","preferred_date","status","created_at","updated_at"],
  role_permissions:["role","permission","allowed","updated_at"],
  schema_migrations:["version","applied_at"],
  sessions:["sid","sess","expired"],
  travel_cases:["id","branch_id","service_type","customer_name","customer_phone","reference_no","provider_name","origin","destination","start_date","end_date","passenger_count","status","details","internal_notes","created_by","updated_by","created_at","updated_at","deleted_at"],
  umrah_hajj_cases:["id","branch_id","service_type","booking_mode","group_name","customer_name","customer_phone","package_name","reference_no","departure_date","return_date","travelers_count","visa_status","booking_status","makkah_hotel","makkah_room","madinah_hotel","madinah_room","transport_details","ziyarat_details","airline","flight_details","currency","package_price","estimated_cost","notes","created_by","updated_by","created_at","updated_at","deleted_at"],
  umrah_hajj_documents:["id","case_id","doc_type","document_no","amount","currency","notes","issued_by","created_at"],
  umrah_hajj_travelers:["id","case_id","full_name","phone","passport_last4","created_at"],
  users:["id","full_name","email","password_hash","role","branch_id","is_active","must_change_password","last_login_at","created_at","updated_at","deleted_at"]
};
const json = (body, status = 200, extraHeaders = {}) => { const headers = new Headers({ "content-type":"application/json; charset=utf-8", "cache-control":"no-store, max-age=0", "x-content-type-options":"nosniff", "x-frame-options":"DENY", "referrer-policy":"no-referrer", "content-security-policy":"default-src 'none'; frame-ancestors 'none'" }); for (const [k,v] of Object.entries(extraHeaders || {})) headers.set(k,v); return new Response(JSON.stringify(body), { status, headers }); };
export default { async fetch(request, env) {
  const url = new URL(request.url);
  if (request.method === "GET" && url.pathname === "/api/health") {
    if (!env.DB) return json({ok:false,service:"rahi-elite-ultimate",database:"not_bound"},503);
    try {
      const tableRows = await env.DB.prepare("SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'").all();
      const actual = new Set((tableRows.results || []).map(row => row.name));
      const missingTables = Object.keys(REQUIRED_COLUMNS).filter(name => !actual.has(name));
      const missingColumns = [];
      for (const [table, expected] of Object.entries(REQUIRED_COLUMNS)) {
        if (!actual.has(table)) continue;
        const info = await env.DB.prepare("PRAGMA table_info('" + table + "')").all();
        const columns = new Set((info.results || []).map(row => row.name));
        for (const column of expected) if (!columns.has(column)) missingColumns.push(table + "." + column);
      }
      const owner = await env.DB.prepare("SELECT COUNT(*) AS total FROM users WHERE role='owner' AND deleted_at IS NULL AND is_active=1").first();
      const fkIssue = await env.DB.prepare("PRAGMA foreign_key_check").first();
      if (missingTables.length || missingColumns.length || fkIssue) return json({ok:false,service:"rahi-elite-ultimate",database:"schema_incomplete",missingTableCount:missingTables.length,missingColumnCount:missingColumns.length,foreignKeyIntegrity:fkIssue?"failed":"ok"},503);
      return json({ok:true,service:"rahi-elite-ultimate",database:"ready",schema:"ready",schemaTables:Object.keys(REQUIRED_COLUMNS).length,ownerConfigured:Number(owner?.total||0)>0,mode:"staging-migration"});
    } catch { return json({ok:false,service:"rahi-elite-ultimate",database:"unavailable"},503); }
  }

  // Authentication foundation: signed server-side sessions and CSRF protection.
  const enc = new TextEncoder();
  const b64 = b => btoa(String.fromCharCode(...new Uint8Array(b))).replace(/=/g,"").replaceAll("+","-").replaceAll("/","_");
  const hmac = async (secret,value) => { const k=await crypto.subtle.importKey("raw",enc.encode(secret),{name:"HMAC",hash:"SHA-256"},false,["sign"]); return b64(await crypto.subtle.sign("HMAC",k,enc.encode(value))); };
  const safeEq = (a,b) => { if(typeof a!=="string"||typeof b!=="string"||a.length!==b.length)return false; let n=0; for(let i=0;i<a.length;i++)n|=a.charCodeAt(i)^b.charCodeAt(i); return n===0; };
  const sidCookie = (sid,sig,expires) => "rahi.sid="+sid+"."+sig+"; Path=/; HttpOnly; Secure; SameSite=Strict; Expires="+new Date(expires).toUTCString();
  const getSession = async () => { if(!env.SESSION_SECRET)return null; const raw=(request.headers.get("cookie")||"").split(";").map(x=>x.trim()).find(x=>x.startsWith("rahi.sid="))?.slice(9)||""; const at=raw.lastIndexOf("."); if(at<1)return null; const sid=raw.slice(0,at),sig=raw.slice(at+1); if(!safeEq(sig,await hmac(env.SESSION_SECRET,sid)))return null; const row=await env.DB.prepare("SELECT sess,expired FROM sessions WHERE sid=?").bind(sid).first(); if(!row||Number(row.expired)<=Date.now())return null; try{return {sid,data:JSON.parse(row.sess)}}catch{return null;} };
  const putSession = async (sid,data) => { const exp=Date.now()+28800000; await env.DB.prepare("INSERT INTO sessions(sid,sess,expired) VALUES(?,?,?) ON CONFLICT(sid) DO UPDATE SET sess=excluded.sess,expired=excluded.expired").bind(sid,JSON.stringify(data),exp).run(); return exp; };
  const csrfValid = s => Boolean(s?.data?.csrfToken)&&safeEq(request.headers.get("x-csrf-token")||"",s.data.csrfToken);
  const rateAllowed = async email => { const now=Date.now(), raw=await crypto.subtle.digest("SHA-256",enc.encode(String(email).toLowerCase())), subject=b64(raw); const old=await env.DB.prepare("SELECT window_started_at,attempts,locked_until FROM auth_attempts WHERE scope='login' AND subject_hash=?").bind(subject).first(); if(old&&Number(old.locked_until)>now)return false; const same=old&&now-Number(old.window_started_at)<900000, start=same?Number(old.window_started_at):now, attempts=same?Number(old.attempts)+1:1, locked=attempts>8?now+900000:0; await env.DB.prepare("INSERT INTO auth_attempts(scope,subject_hash,window_started_at,attempts,locked_until,updated_at) VALUES('login',?,?,?,?,?) ON CONFLICT(scope,subject_hash) DO UPDATE SET window_started_at=excluded.window_started_at,attempts=excluded.attempts,locked_until=excluded.locked_until,updated_at=excluded.updated_at").bind(subject,start,attempts,locked,now).run(); return !locked; };
  const randomId = () => crypto.randomUUID();
  const hash = async p => { const salt=crypto.getRandomValues(new Uint8Array(16)); const k=await crypto.subtle.importKey("raw",enc.encode(p),"PBKDF2",false,["deriveBits"]); const bits=await crypto.subtle.deriveBits({name:"PBKDF2",hash:"SHA-256",salt,iterations:310000},k,256); return "pbkdf2-sha256$310000$"+b64(salt)+"$"+b64(bits); };
  const verify = async (p,v) => { const a=String(v||"").split("$"); if(a.length!==4||a[0]!=="pbkdf2-sha256"||a[1]!=="310000")return false; const salt=Uint8Array.from(atob(a[2].replace(/-/g,"+").replace(/_/g,"/")+"=".repeat((4-a[2].length%4)%4)),x=>x.charCodeAt(0)); const k=await crypto.subtle.importKey("raw",enc.encode(p),"PBKDF2",false,["deriveBits"]); const bits=await crypto.subtle.deriveBits({name:"PBKDF2",hash:"SHA-256",salt,iterations:310000},k,256); return safeEq(b64(bits),a[3]); };
  if(request.method==="GET"&&url.pathname==="/api/auth/csrf"){ try{if(!env.SESSION_SECRET)return json({error:"Session signing secret is not configured"},503); let s=await getSession(); if(!s)s={sid:randomId(),data:{}}; s.data.csrfToken ||= b64(crypto.getRandomValues(new Uint8Array(32))); const exp=await putSession(s.sid,s.data); return json({csrfToken:s.data.csrfToken},200,{"set-cookie":await hmac(env.SESSION_SECRET,s.sid).then(sig=>sidCookie(s.sid,sig,exp))});}catch(e){return json({error:"CSRF initialization failed",detail:String(e?.message||e)},500);} }
  if(request.method==="GET"&&url.pathname==="/api/auth/me"){ const s=await getSession(); if(!s?.data?.userId)return json({error:"Authentication required"},401); const u=await env.DB.prepare("SELECT id,full_name,email,role,branch_id,must_change_password FROM users WHERE id=? AND is_active=1 AND deleted_at IS NULL").bind(s.data.userId).first(); if(!u)return json({error:"Authentication required"},401); return json({user:{id:u.id,fullName:u.full_name,email:u.email,role:u.role,branchId:u.branch_id,mustChangePassword:Boolean(u.must_change_password)},csrfToken:s.data.csrfToken}); }
  if(request.method==="POST"&&url.pathname==="/api/auth/logout"){ const s=await getSession(); if(!s?.data?.userId)return json({error:"Authentication required"},401); if(!csrfValid(s))return json({error:"Invalid request token"},403); await env.DB.prepare("DELETE FROM sessions WHERE sid=?").bind(s.sid).run(); return json({ok:true},200,{"set-cookie":"rahi.sid=; Path=/; HttpOnly; Secure; SameSite=Strict; Max-Age=0"}); }
  if(request.method==="POST"&&url.pathname==="/api/auth/bootstrap"){if(!env.BOOTSTRAP_TOKEN||!env.SESSION_SECRET)return json({error:"Bootstrap and session secrets must be configured before owner setup"},503);const count=await env.DB.prepare("SELECT COUNT(*) AS n FROM users WHERE role='owner' AND deleted_at IS NULL AND is_active=1").first();if(Number(count?.n||0)>0)return json({error:"Initial owner is already configured"},409);const s=await getSession();if(!csrfValid(s))return json({error:"Invalid request token"},403);let b;try{b=await request.json()}catch{return json({error:"Invalid JSON"},400)}if(typeof b.token!=="string"||!safeEq(b.token,env.BOOTSTRAP_TOKEN)||typeof b.fullName!=="string"||b.fullName.trim().length<2||b.fullName.length>100||typeof b.email!=="string"||b.email.length>254||!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(b.email.trim())||typeof b.password!=="string"||b.password.length<12||b.password.length>128)return json({error:"Invalid setup details or authorization"},400);const exists=await env.DB.prepare("SELECT id FROM users WHERE email=? COLLATE NOCASE").bind(b.email.trim()).first();if(exists)return json({error:"Email already exists"},409);const branch=crypto.randomUUID(),uid=crypto.randomUUID(),pw=await hash(b.password);try{await env.DB.batch([env.DB.prepare("INSERT INTO branches(id,code,name,is_main) VALUES(?,?,?,1)").bind(branch,"MAIN-001","Main Branch"),env.DB.prepare("INSERT INTO users(id,full_name,email,password_hash,role,branch_id) VALUES(?,?,?,?, 'owner', ?)").bind(uid,b.fullName.trim(),b.email.trim().toLowerCase(),pw,branch),env.DB.prepare("INSERT INTO audit_logs(id,actor_user_id,event_type,target_type,target_id,branch_id,details_json) VALUES(?,?,?,?,?,?,?)").bind(crypto.randomUUID(),uid,"owner.bootstrap","user",uid,branch,'{"role":"owner"}')]);}catch{return json({error:"Owner setup failed"},500);}const sid=crypto.randomUUID(),data={userId:uid,csrfToken:b64(crypto.getRandomValues(new Uint8Array(32)))};const exp=await putSession(sid,data);const user=await env.DB.prepare("SELECT id,full_name,email,role,branch_id,must_change_password FROM users WHERE id=?").bind(uid).first();return json({user:{id:user.id,fullName:user.full_name,email:user.email,role:user.role,branchId:user.branch_id,mustChangePassword:Boolean(user.must_change_password)},csrfToken:data.csrfToken},201,{"set-cookie":await hmac(env.SESSION_SECRET,sid).then(sig=>sidCookie(sid,sig,exp))});}
  if(request.method==="POST"&&url.pathname==="/api/auth/login"){ if(!env.SESSION_SECRET)return json({error:"Session signing secret is not configured"},503); let b; try{b=await request.json()}catch{return json({error:"Invalid JSON"},400)} if(typeof b.email!=="string"||b.email.length>254||typeof b.password!=="string"||!b.password||b.password.length>128)return json({error:"Invalid login details"},400); if(!await rateAllowed(b.email.trim()))return json({error:"Too many login attempts; try again in 15 minutes"},429); const u=await env.DB.prepare("SELECT * FROM users WHERE email=? COLLATE NOCASE AND is_active=1 AND deleted_at IS NULL").bind(b.email.trim()).first(); if(!u||!await verify(b.password,u.password_hash))return json({error:u&&String(u.password_hash).startsWith("$argon2")?"Legacy Argon2 password requires a verified migration path":"Email or password is incorrect"},401); const sid=randomId(),data={userId:u.id,csrfToken:b64(crypto.getRandomValues(new Uint8Array(32)))}; const exp=await putSession(sid,data); await env.DB.prepare("UPDATE users SET last_login_at=datetime('now'),updated_at=datetime('now') WHERE id=?").bind(u.id).run(); await env.DB.prepare("INSERT INTO audit_logs(id,actor_user_id,event_type,target_type,target_id,branch_id,details_json) VALUES(?,?,?,?,?,?,?)").bind(randomId(),u.id,"auth.login","user",u.id,u.branch_id,"{}").run(); return json({user:{id:u.id,fullName:u.full_name,email:u.email,role:u.role,branchId:u.branch_id,mustChangePassword:Boolean(u.must_change_password)},csrfToken:data.csrfToken},200,{"set-cookie":await hmac(env.SESSION_SECRET,sid).then(sig=>sidCookie(sid,sig,exp))}); }

  if(request.method==="POST"&&url.pathname==="/api/auth/change-password"){
    const s=await getSession();if(!s?.data?.userId)return json({error:"Authentication required"},401);if(!csrfValid(s))return json({error:"Invalid request token"},403);
    let b;try{b=await request.json()}catch{return json({error:"Invalid JSON"},400)}
    if(typeof b.currentPassword!=="string"||typeof b.newPassword!=="string"||b.newPassword.length<12||b.newPassword.length>128)return json({error:"New password must contain at least 12 characters"},400);
    const u=await env.DB.prepare("SELECT * FROM users WHERE id=? AND is_active=1 AND deleted_at IS NULL").bind(s.data.userId).first();if(!u)return json({error:"Authentication required"},401);
    if(!await verify(b.currentPassword,u.password_hash))return json({error:"Current password is incorrect"},401);
    const pw=await hash(b.newPassword);await env.DB.prepare("UPDATE users SET password_hash=?,must_change_password=0,updated_at=datetime('now') WHERE id=?").bind(pw,u.id).run();
    await env.DB.prepare("INSERT INTO audit_logs(id,actor_user_id,event_type,target_type,target_id,branch_id,details_json) VALUES(?,?,?,?,?,?,?)").bind(randomId(),u.id,"auth.password_changed","user",u.id,u.branch_id,"{}").run();
    return json({ok:true});
  }

  // Travel operations API — D1 implementation with branch isolation and permission checks.
  const travelTypes=["umrah","hajj","visa","ticket","hotel","transport","tour"];
  const travelStatuses=["pending","processing","confirmed","completed","cancelled","on_hold"];
  const travelCols=["service_type","customer_name","customer_phone","reference_no","provider_name","origin","destination","start_date","end_date","passenger_count","status","details","internal_notes"];
  const travelMap=r=>({id:r.id,branchId:r.branch_id,serviceType:r.service_type,customerName:r.customer_name,customerPhone:r.customer_phone,referenceNo:r.reference_no,providerName:r.provider_name,origin:r.origin,destination:r.destination,startDate:r.start_date,endDate:r.end_date,passengerCount:r.passenger_count,status:r.status,details:r.details,internalNotes:r.internal_notes,createdAt:r.created_at,updatedAt:r.updated_at});
  const currentUser=async()=>{const s=await getSession();if(!s?.data?.userId)return null;return await env.DB.prepare("SELECT id,full_name,email,role,branch_id FROM users WHERE id=? AND is_active=1 AND deleted_at IS NULL").bind(s.data.userId).first();};
  const allowed=async(u,p)=>u.role==="owner"||(await env.DB.prepare("SELECT allowed FROM role_permissions WHERE role=? AND permission=?").bind(u.role,p).first())?.allowed===1;
  const auditEvent=async(u,event,target,id,branch,details={})=>env.DB.prepare("INSERT INTO audit_logs(id,actor_user_id,event_type,target_type,target_id,branch_id,details_json) VALUES(?,?,?,?,?,?,?)").bind(randomId(),u.id,event,target,id,branch,JSON.stringify(details)).run();
  const idemStart=async(actorId)=>{
    const key=request.headers.get("Idempotency-Key");if(!key)return null;
    if(!/^[A-Za-z0-9._:-]{8,128}$/.test(key))return {response:json({error:"Invalid idempotency key"},400)};
    const raw=await request.clone().text(),digest=await crypto.subtle.digest("SHA-256",enc.encode(raw)),requestHash=[...new Uint8Array(digest)].map(x=>x.toString(16).padStart(2,"0")).join("");
    const old=await env.DB.prepare("SELECT request_hash,status_code,response_json FROM idempotency_records WHERE actor_id=? AND idempotency_key=?").bind(actorId,key).first();
    if(old){if(old.request_hash!==requestHash)return {response:json({error:"Idempotency key was already used for a different request"},409)};if(old.response_json)return {response:json(JSON.parse(old.response_json),Number(old.status_code)||200)};return {response:json({error:"Request with this idempotency key is still processing"},409)};}
    return {key,requestHash};
  };
  const idemSave=async(actorId,idem,payload,status=200)=>{if(idem?.key)await env.DB.prepare("INSERT OR IGNORE INTO idempotency_records(actor_id,idempotency_key,request_hash,status_code,response_json) VALUES(?,?,?,?,?)").bind(actorId,idem.key,idem.requestHash,status,JSON.stringify(payload)).run();};

  if(url.pathname.startsWith("/api/travel")){
    const u=await currentUser(); if(!u)return json({error:"Authentication required"},401);
    const tail=url.pathname.slice("/api/travel".length);
    if(request.method==="GET"&&tail==="/meta"){
      if(!await allowed(u,"bookings.read"))return json({error:"Permission denied"},403);
      const rows=await env.DB.prepare("SELECT id,code,name FROM branches WHERE is_active=1 AND deleted_at IS NULL ORDER BY is_main DESC,name").all();
      return json({serviceTypes:travelTypes,statuses:travelStatuses,branches:(rows.results||[]).filter(b=>u.role==="owner"||b.id===u.branch_id),isOwner:u.role==="owner",canWrite:await allowed(u,"bookings.write")});
    }
    if(request.method==="GET"&&tail===""){
      if(!await allowed(u,"bookings.read"))return json({error:"Permission denied"},403);
      const type=url.searchParams.get("type"),status=url.searchParams.get("status"),q=(url.searchParams.get("q")||"").trim(),limit=Math.min(200,Math.max(1,Number(url.searchParams.get("limit")||100)));
      if((type&&!travelTypes.includes(type))||(status&&!travelStatuses.includes(status))||q.length>100||!Number.isInteger(limit))return json({error:"Invalid search filters"},400);
      let sql="SELECT * FROM travel_cases WHERE deleted_at IS NULL",args=[];
      if(u.role!=="owner"){sql+=" AND branch_id=?";args.push(u.branch_id);}
      if(type){sql+=" AND service_type=?";args.push(type);} if(status){sql+=" AND status=?";args.push(status);}
      if(q){sql+=" AND (customer_name LIKE ? OR customer_phone LIKE ? OR reference_no LIKE ? OR provider_name LIKE ?)";const term="%"+q+"%";args.push(term,term,term,term);}
      sql+=" ORDER BY updated_at DESC LIMIT ?";args.push(limit);
      const rows=await env.DB.prepare(sql).bind(...args).all();return json({items:(rows.results||[]).map(travelMap)});
    }
    if(request.method==="POST"&&tail===""){
      const idem=await idemStart(u.id);if(idem?.response)return idem.response;
      if(!await allowed(u,"bookings.write"))return json({error:"Permission denied"},403);
      if(!csrfValid(await getSession()))return json({error:"Invalid request token"},403);
      let b;try{b=await request.json()}catch{return json({error:"Invalid JSON"},400)}
      const str=(v,max,def="")=>v===undefined?def:typeof v==="string"?v.trim():null;
      const v={serviceType:b.serviceType,customerName:str(b.customerName,120),customerPhone:str(b.customerPhone,40),referenceNo:str(b.referenceNo,100),providerName:str(b.providerName,120),origin:str(b.origin,120),destination:str(b.destination,120),startDate:b.startDate??null,endDate:b.endDate??null,passengerCount:b.passengerCount??1,status:b.status??"pending",details:str(b.details,4000),internalNotes:str(b.internalNotes,4000)};
      const lengths=[["customerName",120],["customerPhone",40],["referenceNo",100],["providerName",120],["origin",120],["destination",120],["details",4000],["internalNotes",4000]];
      if(!travelTypes.includes(v.serviceType)||!v.customerName||v.customerName.length<2||lengths.some(([k,m])=>v[k]===null||v[k].length>m)||!Number.isInteger(v.passengerCount)||v.passengerCount<1||v.passengerCount>500||!travelStatuses.includes(v.status)||[v.startDate,v.endDate].some(d=>d!==null&&(typeof d!=="string"||!/^\d{4}-\d{2}-\d{2}$/.test(d)))||(v.startDate&&v.endDate&&v.endDate<v.startDate))return json({error:"Invalid travel record"},400);
      const branch=u.role==="owner"?(typeof b.branchId==="string"?b.branchId:u.branch_id):u.branch_id;
      const active=await env.DB.prepare("SELECT id FROM branches WHERE id=? AND is_active=1 AND deleted_at IS NULL").bind(branch).first();if(!active)return json({error:"Select an active branch"},400);
      const id=randomId(),vals=travelCols.map(c=>v[({service_type:"serviceType",customer_name:"customerName",customer_phone:"customerPhone",reference_no:"referenceNo",provider_name:"providerName",start_date:"startDate",end_date:"endDate",passenger_count:"passengerCount",internal_notes:"internalNotes"}[c]||c)]);
      await env.DB.prepare("INSERT INTO travel_cases(id,branch_id,"+travelCols.join(",")+",created_by,updated_by) VALUES("+Array(travelCols.length+4).fill("?").join(",")+")").bind(id,branch,...vals,u.id,u.id).run();
      await auditEvent(u,"travel_case.created","travel_case",id,branch,{serviceType:v.serviceType,status:v.status});
      const row=await env.DB.prepare("SELECT * FROM travel_cases WHERE id=?").bind(id).first(),payload={item:travelMap(row)};await idemSave(u.id,idem,payload,201);return json(payload,201);
    }
    const match=tail.match(/^\/([0-9a-f-]{36})$/i);
    if(match&&request.method==="PATCH"){
      if(!await allowed(u,"bookings.write"))return json({error:"Permission denied"},403);
      if(!csrfValid(await getSession()))return json({error:"Invalid request token"},403);
      let b;try{b=await request.json()}catch{return json({error:"Invalid JSON"},400)}
      const allowedKeys=["serviceType","customerName","customerPhone","referenceNo","providerName","origin","destination","startDate","endDate","passengerCount","status","details","internalNotes"];
      if(!b||typeof b!=="object"||Array.isArray(b)||!Object.keys(b).length||Object.keys(b).some(k=>!allowedKeys.includes(k)))return json({error:"Invalid update"},400);
      let sql="SELECT * FROM travel_cases WHERE id=? AND deleted_at IS NULL",args=[match[1]];if(u.role!=="owner"){sql+=" AND branch_id=?";args.push(u.branch_id);}
      const old=await env.DB.prepare(sql).bind(...args).first();if(!old)return json({error:"Travel record not found"},404);
      const current={serviceType:old.service_type,customerName:old.customer_name,customerPhone:old.customer_phone,referenceNo:old.reference_no,providerName:old.provider_name,origin:old.origin,destination:old.destination,startDate:old.start_date,endDate:old.end_date,passengerCount:old.passenger_count,status:old.status,details:old.details,internalNotes:old.internal_notes,...b};
      if(!travelTypes.includes(current.serviceType)||typeof current.customerName!=="string"||current.customerName.trim().length<2||current.customerName.length>120||!travelStatuses.includes(current.status)||!Number.isInteger(current.passengerCount)||current.passengerCount<1||current.passengerCount>500||[current.startDate,current.endDate].some(d=>d!==null&&(typeof d!=="string"||!/^\d{4}-\d{2}-\d{2}$/.test(d)))||(current.startDate&&current.endDate&&current.endDate<current.startDate))return json({error:"Invalid travel record"},400);
      const mapKeys={serviceType:"service_type",customerName:"customer_name",customerPhone:"customer_phone",referenceNo:"reference_no",providerName:"provider_name",origin:"origin",destination:"destination",startDate:"start_date",endDate:"end_date",passengerCount:"passenger_count",status:"status",details:"details",internalNotes:"internal_notes"};
      const sets=Object.keys(b).map(k=>mapKeys[k]+"=?"),vals=Object.keys(b).map(k=>b[k]);await env.DB.prepare("UPDATE travel_cases SET "+sets.join(",")+",updated_by=?,updated_at=datetime('now') WHERE id=?").bind(...vals,u.id,old.id).run();
      await auditEvent(u,"travel_case.updated","travel_case",old.id,old.branch_id,{fields:Object.keys(b)});
      return json({item:travelMap(await env.DB.prepare("SELECT * FROM travel_cases WHERE id=?").bind(old.id).first())});
    }
    if(match&&request.method==="DELETE"){
      if(!await allowed(u,"bookings.write"))return json({error:"Permission denied"},403);
      if(!csrfValid(await getSession()))return json({error:"Invalid request token"},403);
      let sql="SELECT * FROM travel_cases WHERE id=? AND deleted_at IS NULL",args=[match[1]];if(u.role!=="owner"){sql+=" AND branch_id=?";args.push(u.branch_id);}
      const old=await env.DB.prepare(sql).bind(...args).first();if(!old)return json({error:"Travel record not found"},404);
      await env.DB.prepare("UPDATE travel_cases SET deleted_at=datetime('now'),updated_by=?,updated_at=datetime('now') WHERE id=?").bind(u.id,old.id).run();
      await auditEvent(u,"travel_case.archived","travel_case",old.id,old.branch_id);return json({ok:true});
    }
    return json({error:"Travel route not found"},404);
  }


  // Business documents API — quotations, invoices and receipts.
  const docTypes=["quotation","invoice","receipt"],docStatuses=["draft","sent","accepted","paid","partially_paid","void"];
  const docMap=r=>({id:r.id,branchId:r.branch_id,documentType:r.document_type,documentNo:r.document_no,customerName:r.customer_name,customerPhone:r.customer_phone,customerEmail:r.customer_email,issueDate:r.issue_date,dueDate:r.due_date,currency:r.currency,items:JSON.parse(r.items_json),subtotal:r.subtotal,discount:r.discount,total:r.total,paidAmount:r.paid_amount,balance:Math.round((r.total-r.paid_amount)*100)/100,status:r.status,subject:r.subject,notes:r.notes,terms:r.terms,createdAt:r.created_at,updatedAt:r.updated_at});
  if(url.pathname.startsWith("/api/documents")){
    const u=await currentUser();if(!u)return json({error:"Authentication required"},401);
    const tail=url.pathname.slice("/api/documents".length),read=await allowed(u,"bookings.read"),write=await allowed(u,"bookings.write");
    if(request.method==="GET"&&tail==="/meta"){
      if(!read)return json({error:"Permission denied"},403);
      const rows=await env.DB.prepare("SELECT id,name FROM branches WHERE is_active=1 AND deleted_at IS NULL ORDER BY is_main DESC,name").all();
      return json({types:docTypes,statuses:docStatuses,isOwner:u.role==="owner",canWrite:write,branches:u.role==="owner"?(rows.results||[]):[]});
    }
    if(request.method==="GET"&&tail===""){
      if(!read)return json({error:"Permission denied"},403);
      const type=url.searchParams.get("type"),status=url.searchParams.get("status"),q=(url.searchParams.get("q")||"").trim();
      if((type&&!docTypes.includes(type))||(status&&!docStatuses.includes(status))||q.length>100)return json({error:"Invalid filters"},400);
      let sql="SELECT * FROM business_documents WHERE deleted_at IS NULL",args=[];if(u.role!=="owner"){sql+=" AND branch_id=?";args.push(u.branch_id);}
      if(type){sql+=" AND document_type=?";args.push(type);}if(status){sql+=" AND status=?";args.push(status);}
      if(q){sql+=" AND (document_no LIKE ? OR customer_name LIKE ? OR customer_phone LIKE ?)";const term="%"+q+"%";args.push(term,term,term);}
      sql+=" ORDER BY issue_date DESC,created_at DESC LIMIT 250";const rows=await env.DB.prepare(sql).bind(...args).all();return json({items:(rows.results||[]).map(docMap)});
    }
    const dm=tail.match(/^\/([0-9a-f-]{36})(\/convert)?$/i);
    if(dm&&request.method==="GET"&&!dm[2]){
      if(!read)return json({error:"Permission denied"},403);let sql="SELECT * FROM business_documents WHERE id=? AND deleted_at IS NULL",args=[dm[1]];if(u.role!=="owner"){sql+=" AND branch_id=?";args.push(u.branch_id);}
      const row=await env.DB.prepare(sql).bind(...args).first();return row?json({item:docMap(row)}):json({error:"Document not found"},404);
    }
    if(request.method==="POST"&&tail===""){
      const idem=await idemStart(u.id);if(idem?.response)return idem.response;
      if(!write)return json({error:"Permission denied"},403);if(!csrfValid(await getSession()))return json({error:"Invalid request token"},403);
      let b;try{b=await request.json()}catch{return json({error:"Invalid JSON"},400)}
      const str=(x,max,def="")=>x===undefined?def:typeof x==="string"?x.trim():null;
      const v={documentType:b.documentType,documentNo:str(b.documentNo,60),customerName:str(b.customerName,120),customerPhone:str(b.customerPhone,40),customerEmail:str(b.customerEmail,254),issueDate:b.issueDate,dueDate:b.dueDate??null,currency:b.currency??"PKR",items:b.items,discount:b.discount??0,paidAmount:b.paidAmount??0,status:b.status??"draft",subject:str(b.subject,160),notes:str(b.notes,3000),terms:str(b.terms,3000)};
      const validNo=typeof v.documentNo==="string"&&v.documentNo.length>=2&&v.documentNo.length<=60&&/^[A-Za-z0-9._/-]+$/.test(v.documentNo);
      const validDate=x=>typeof x==="string"&&/^\d{4}-\d{2}-\d{2}$/.test(x);
      const validItems=Array.isArray(v.items)&&v.items.length>=1&&v.items.length<=30&&v.items.every(x=>x&&typeof x.description==="string"&&x.description.trim().length>=1&&x.description.length<=240&&typeof x.quantity==="number"&&Number.isFinite(x.quantity)&&x.quantity>0&&x.quantity<=100000&&typeof x.unitPrice==="number"&&Number.isFinite(x.unitPrice)&&x.unitPrice>=0&&x.unitPrice<=1e10);
      const subtotal=validItems?Math.round(v.items.reduce((s,x)=>s+x.quantity*x.unitPrice,0)*100)/100:0,total=Math.round((subtotal-(Number(v.discount)||0))*100)/100;
      if(!docTypes.includes(v.documentType)||!validNo||typeof v.customerName!=="string"||v.customerName.length<2||v.customerName.length>120||v.customerPhone===null||v.customerPhone.length>40||v.customerEmail===null||v.customerEmail.length>254||(v.customerEmail&&!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(v.customerEmail))||!validDate(v.issueDate)||(v.dueDate!==null&&!validDate(v.dueDate))||(v.dueDate&&v.dueDate<v.issueDate)||!["PKR","SAR","USD"].includes(v.currency)||!validItems||typeof v.discount!=="number"||!Number.isFinite(v.discount)||v.discount<0||v.discount>subtotal||typeof v.paidAmount!=="number"||!Number.isFinite(v.paidAmount)||v.paidAmount<0||v.paidAmount>total||!docStatuses.includes(v.status)||v.subject===null||v.notes===null||v.terms===null)return json({error:"Invalid document details"},400);
      const branch=u.role==="owner"?(typeof b.branchId==="string"?b.branchId:u.branch_id):u.branch_id;const active=await env.DB.prepare("SELECT id FROM branches WHERE id=? AND is_active=1 AND deleted_at IS NULL").bind(branch).first();if(!active)return json({error:"Select an active branch"},400);
      const paid=v.documentType==="receipt"?total:Math.round(v.paidAmount*100)/100,status=v.documentType==="receipt"?"paid":paid===total&&total>0?"paid":paid>0?"partially_paid":v.status,id=randomId();
      try{await env.DB.prepare("INSERT INTO business_documents(id,branch_id,document_type,document_no,customer_name,customer_phone,customer_email,issue_date,due_date,currency,items_json,subtotal,discount,total,paid_amount,status,subject,notes,terms,created_by,updated_by) VALUES("+Array(21).fill("?").join(",")+")").bind(id,branch,v.documentType,v.documentNo,v.customerName,v.customerPhone,v.customerEmail,v.issueDate,v.dueDate,v.currency,JSON.stringify(v.items),subtotal,v.discount,total,paid,status,v.subject,v.notes,v.terms,u.id,u.id).run();}
      catch(e){return json({error:"Document number already exists or values are invalid"},409);}
      await auditEvent(u,"document.created","business_document",id,branch,{documentType:v.documentType,documentNo:v.documentNo,total,currency:v.currency});const payload={item:docMap(await env.DB.prepare("SELECT * FROM business_documents WHERE id=?").bind(id).first())};await idemSave(u.id,idem,payload,201);return json(payload,201);
    }
    if(dm&&dm[2]&&request.method==="POST"){
      const idem=await idemStart(u.id);if(idem?.response)return idem.response;
      if(!write)return json({error:"Permission denied"},403);if(!csrfValid(await getSession()))return json({error:"Invalid request token"},403);
      let b;try{b=await request.json()}catch{return json({error:"Invalid JSON"},400)}
      if(typeof b.documentNo!=="string"||b.documentNo.trim().length<2||b.documentNo.trim().length>60||!/^[A-Za-z0-9._/-]+$/.test(b.documentNo.trim())||typeof b.issueDate!=="string"||! /^\d{4}-\d{2}-\d{2}$/.test(b.issueDate))return json({error:"Enter a valid invoice number and date"},400);
      let sql="SELECT * FROM business_documents WHERE id=? AND document_type='quotation' AND deleted_at IS NULL",args=[dm[1]];if(u.role!=="owner"){sql+=" AND branch_id=?";args.push(u.branch_id);}const old=await env.DB.prepare(sql).bind(...args).first();if(!old)return json({error:"Quotation not found"},404);
      const id=randomId();try{await env.DB.prepare("INSERT INTO business_documents(id,branch_id,document_type,document_no,customer_name,customer_phone,customer_email,issue_date,due_date,currency,items_json,subtotal,discount,total,paid_amount,status,subject,notes,terms,created_by,updated_by) VALUES("+Array(21).fill("?").join(",")+")").bind(id,old.branch_id,"invoice",b.documentNo.trim(),old.customer_name,old.customer_phone,old.customer_email,b.issueDate,old.due_date,old.currency,old.items_json,old.subtotal,old.discount,old.total,0,"draft",old.subject,old.notes,old.terms,u.id,u.id).run();}catch{return json({error:"Invoice number already exists or values are invalid"},409);}
      await auditEvent(u,"document.quotation_converted","business_document",id,old.branch_id,{sourceQuotationId:old.id,documentNo:b.documentNo.trim()});const payload={item:docMap(await env.DB.prepare("SELECT * FROM business_documents WHERE id=?").bind(id).first())};await idemSave(u.id,idem,payload,201);return json(payload,201);
    }
    if(dm&&request.method==="PATCH"){
      if(!write)return json({error:"Permission denied"},403);if(!csrfValid(await getSession()))return json({error:"Invalid request token"},403);
      let b;try{b=await request.json()}catch{return json({error:"Invalid JSON"},400)}
      const keys=["status","paidAmount","notes","dueDate"];if(!b||typeof b!=="object"||Array.isArray(b)||!Object.keys(b).length||Object.keys(b).some(k=>!keys.includes(k))||(b.status!==undefined&&!docStatuses.includes(b.status))||(b.paidAmount!==undefined&&(typeof b.paidAmount!=="number"||!Number.isFinite(b.paidAmount)||b.paidAmount<0))||(b.notes!==undefined&&(typeof b.notes!=="string"||b.notes.length>3000))||(b.dueDate!==undefined&&b.dueDate!==null&&!/^\d{4}-\d{2}-\d{2}$/.test(b.dueDate)))return json({error:"Invalid document update"},400);
      let sql="SELECT * FROM business_documents WHERE id=? AND deleted_at IS NULL",args=[dm[1]];if(u.role!=="owner"){sql+=" AND branch_id=?";args.push(u.branch_id);}const old=await env.DB.prepare(sql).bind(...args).first();if(!old)return json({error:"Document not found"},404);
      const paid=b.paidAmount??old.paid_amount;if(old.document_type==="receipt"&&b.paidAmount!==undefined&&b.paidAmount!==old.total)return json({error:"A receipt records a fixed received amount; archive and reissue to correct it"},400);if(old.document_type==="receipt"&&b.status!==undefined&&b.status!=="paid")return json({error:"A receipt cannot be moved to an unpaid status"},400);if(paid>old.total)return json({error:"Paid amount cannot exceed document total"},400);if(b.dueDate&&b.dueDate<old.issue_date)return json({error:"Due date cannot be before issue date"},400);
      const status=b.status??(old.document_type==="receipt"?"paid":b.paidAmount===undefined?old.status:paid===old.total&&paid>0?"paid":paid>0?"partially_paid":["paid","partially_paid"].includes(old.status)?"sent":old.status);
      await env.DB.prepare("UPDATE business_documents SET status=?,paid_amount=?,notes=COALESCE(?,notes),due_date=COALESCE(?,due_date),updated_by=?,updated_at=datetime('now') WHERE id=?").bind(status,paid,b.notes??null,b.dueDate??null,u.id,old.id).run();
      await auditEvent(u,"document.updated","business_document",old.id,old.branch_id,{fields:Object.keys(b)});return json({item:docMap(await env.DB.prepare("SELECT * FROM business_documents WHERE id=?").bind(old.id).first())});
    }
    if(dm&&!dm[2]&&request.method==="DELETE"){
      if(!write)return json({error:"Permission denied"},403);if(!csrfValid(await getSession()))return json({error:"Invalid request token"},403);
      let sql="SELECT * FROM business_documents WHERE id=? AND deleted_at IS NULL",args=[dm[1]];if(u.role!=="owner"){sql+=" AND branch_id=?";args.push(u.branch_id);}const old=await env.DB.prepare(sql).bind(...args).first();if(!old)return json({error:"Document not found"},404);
      await env.DB.prepare("UPDATE business_documents SET deleted_at=datetime('now'),updated_by=?,updated_at=datetime('now') WHERE id=?").bind(u.id,old.id).run();await auditEvent(u,"document.archived","business_document",old.id,old.branch_id,{documentNo:old.document_no});return json({ok:true});
    }
    return json({error:"Document route not found"},404);
  }


  // Umrah and Hajj case management, travelers, issued documents and group reports.
  const uhStatuses=["pending","processing","confirmed","completed","cancelled","on_hold"];
  const uhVisas=["pending","submitted","approved","rejected","issued","not_required"];
  const uhCols=["service_type","booking_mode","group_name","customer_name","customer_phone","package_name","reference_no","departure_date","return_date","travelers_count","visa_status","booking_status","makkah_hotel","makkah_room","madinah_hotel","madinah_room","transport_details","ziyarat_details","airline","flight_details","currency","package_price","estimated_cost","notes"];
  const uhMap=r=>({id:r.id,branchId:r.branch_id,serviceType:r.service_type,bookingMode:r.booking_mode,groupName:r.group_name,customerName:r.customer_name,customerPhone:r.customer_phone,packageName:r.package_name,referenceNo:r.reference_no,departureDate:r.departure_date,returnDate:r.return_date,travelersCount:r.travelers_count,visaStatus:r.visa_status,bookingStatus:r.booking_status,makkahHotel:r.makkah_hotel,makkahRoom:r.makkah_room,madinahHotel:r.madinah_hotel,madinahRoom:r.madinah_room,transportDetails:r.transport_details,ziyaratDetails:r.ziyarat_details,airline:r.airline,flightDetails:r.flight_details,currency:r.currency,packagePrice:r.package_price,estimatedCost:r.estimated_cost,profit:r.package_price-r.estimated_cost,notes:r.notes,createdAt:r.created_at});
  if(url.pathname.startsWith("/api/umrah-hajj")){
    const u=await currentUser();if(!u)return json({error:"Authentication required"},401);
    const tail=url.pathname.slice("/api/umrah-hajj".length),read=await allowed(u,"bookings.read"),write=await allowed(u,"bookings.write");
    const scoped= u.role==="owner"?"":" AND branch_id=?";
    const scopeArgs=u.role==="owner"?[]:[u.branch_id];
    if(request.method==="GET"&&tail==="/meta"){
      if(!read)return json({error:"Permission denied"},403);
      const rows=await env.DB.prepare("SELECT id,name FROM branches WHERE is_active=1 AND deleted_at IS NULL ORDER BY is_main DESC,name").all();
      return json({statuses:uhStatuses,visaStatuses:uhVisas,canWrite:write,isOwner:u.role==="owner",branches:u.role==="owner"?(rows.results||[]):[]});
    }
    if(request.method==="GET"&&tail==="/reports/groups"){
      if(!await allowed(u,"reports.read"))return json({error:"Permission denied"},403);
      const rows=await env.DB.prepare("SELECT service_type,booking_mode,group_name,currency,COUNT(*) AS bookings,SUM(travelers_count) AS travelers,SUM(package_price) AS sales,SUM(estimated_cost) AS costs FROM umrah_hajj_cases WHERE deleted_at IS NULL"+scoped+" GROUP BY service_type,booking_mode,group_name,currency ORDER BY service_type,group_name").bind(...scopeArgs).all();
      return json({items:(rows.results||[]).map(x=>({...x,profit:x.sales-x.costs}))});
    }
    if(request.method==="GET"&&tail===""){
      if(!read)return json({error:"Permission denied"},403);
      const type=url.searchParams.get("type"),status=url.searchParams.get("status"),q=(url.searchParams.get("q")||"").trim();
      if((type&&!["umrah","hajj"].includes(type))||(status&&!uhStatuses.includes(status))||q.length>100)return json({error:"Invalid filters"},400);
      let sql="SELECT * FROM umrah_hajj_cases WHERE deleted_at IS NULL"+scoped,args=[...scopeArgs];
      if(type){sql+=" AND service_type=?";args.push(type);}if(status){sql+=" AND booking_status=?";args.push(status);}
      if(q){sql+=" AND (customer_name LIKE ? OR customer_phone LIKE ? OR group_name LIKE ? OR reference_no LIKE ?)";const term="%"+q+"%";args.push(term,term,term,term);}
      sql+=" ORDER BY departure_date,created_at DESC LIMIT 200";const rows=await env.DB.prepare(sql).bind(...args).all();return json({items:(rows.results||[]).map(uhMap)});
    }
    if(request.method==="POST"&&tail===""){
      const idem=await idemStart(u.id);if(idem?.response)return idem.response;
      if(!write)return json({error:"Permission denied"},403);if(!csrfValid(await getSession()))return json({error:"Invalid request token"},403);
      let b;try{b=await request.json()}catch{return json({error:"Invalid JSON"},400)}
      const str=(x,max,def="")=>x===undefined?def:typeof x==="string"?x.trim():null;
      const v={serviceType:b.serviceType,bookingMode:b.bookingMode??"individual",groupName:str(b.groupName,120),customerName:str(b.customerName,120),customerPhone:str(b.customerPhone,40),packageName:str(b.packageName,140),referenceNo:str(b.referenceNo,100),departureDate:b.departureDate??null,returnDate:b.returnDate??null,travelersCount:b.travelersCount??1,visaStatus:b.visaStatus??"pending",bookingStatus:b.bookingStatus??"pending",makkahHotel:str(b.makkahHotel,160),makkahRoom:str(b.makkahRoom,80),madinahHotel:str(b.madinahHotel,160),madinahRoom:str(b.madinahRoom,80),transportDetails:str(b.transportDetails,2000),ziyaratDetails:str(b.ziyaratDetails,2000),airline:str(b.airline,120),flightDetails:str(b.flightDetails,2000),currency:b.currency??"PKR",packagePrice:b.packagePrice??0,estimatedCost:b.estimatedCost??0,notes:str(b.notes,4000)};
      const textLimits=[["groupName",120],["customerName",120],["customerPhone",40],["packageName",140],["referenceNo",100],["makkahHotel",160],["makkahRoom",80],["madinahHotel",160],["madinahRoom",80],["transportDetails",2000],["ziyaratDetails",2000],["airline",120],["flightDetails",2000],["notes",4000]];
      const dateOk=x=>x===null||(typeof x==="string"&&/^\d{4}-\d{2}-\d{2}$/.test(x));
      if(!["umrah","hajj"].includes(v.serviceType)||!["individual","group"].includes(v.bookingMode)||!v.customerName||v.customerName.length<2||!v.packageName||v.packageName.length<2||textLimits.some(([k,m])=>v[k]===null||v[k].length>m)||!dateOk(v.departureDate)||!dateOk(v.returnDate)||(v.departureDate&&v.returnDate&&v.returnDate<v.departureDate)||!Number.isInteger(v.travelersCount)||v.travelersCount<1||v.travelersCount>500||!uhVisas.includes(v.visaStatus)||!uhStatuses.includes(v.bookingStatus)||!["PKR","SAR","USD"].includes(v.currency)||typeof v.packagePrice!=="number"||!Number.isFinite(v.packagePrice)||v.packagePrice<0||v.packagePrice>1e10||typeof v.estimatedCost!=="number"||!Number.isFinite(v.estimatedCost)||v.estimatedCost<0||v.estimatedCost>1e10||(v.bookingMode==="group"&&!v.groupName))return json({error:"Invalid Umrah/Hajj booking details"},400);
      const branch=u.role==="owner"?(typeof b.branchId==="string"?b.branchId:u.branch_id):u.branch_id,active=await env.DB.prepare("SELECT id FROM branches WHERE id=? AND is_active=1 AND deleted_at IS NULL").bind(branch).first();if(!active)return json({error:"Select an active branch"},400);
      const id=randomId(),vals=uhCols.map(c=>v[({service_type:"serviceType",booking_mode:"bookingMode",group_name:"groupName",customer_name:"customerName",customer_phone:"customerPhone",package_name:"packageName",reference_no:"referenceNo",departure_date:"departureDate",return_date:"returnDate",travelers_count:"travelersCount",visa_status:"visaStatus",booking_status:"bookingStatus",makkah_hotel:"makkahHotel",makkah_room:"makkahRoom",madinah_hotel:"madinahHotel",madinah_room:"madinahRoom",transport_details:"transportDetails",ziyarat_details:"ziyaratDetails",flight_details:"flightDetails",package_price:"packagePrice",estimated_cost:"estimatedCost"}[c]||c)]);
      await env.DB.prepare("INSERT INTO umrah_hajj_cases(id,branch_id,"+uhCols.join(",")+",created_by,updated_by) VALUES("+Array(uhCols.length+4).fill("?").join(",")+")").bind(id,branch,...vals,u.id,u.id).run();
      await auditEvent(u,"umrah_hajj.created","umrah_hajj_case",id,branch,{serviceType:v.serviceType,bookingMode:v.bookingMode,travelersCount:v.travelersCount});
      const payload={item:uhMap(await env.DB.prepare("SELECT * FROM umrah_hajj_cases WHERE id=?").bind(id).first())};await idemSave(u.id,idem,payload,201);return json(payload,201);
    }
    const cm=tail.match(/^\/([0-9a-f-]{36})(?:\/(travelers|documents))?$/i);
    if(cm){
      const id=cm[1],sub=cm[2]||"",sql="SELECT * FROM umrah_hajj_cases WHERE id=? AND deleted_at IS NULL"+scoped,caseRow=await env.DB.prepare(sql).bind(id,...scopeArgs).first();
      if(!caseRow)return json({error:"Booking not found"},404);
      if(sub==="travelers"){
        if(request.method==="GET"){if(!read)return json({error:"Permission denied"},403);const rows=await env.DB.prepare("SELECT id,full_name,phone,passport_last4 FROM umrah_hajj_travelers WHERE case_id=? ORDER BY full_name").bind(id).all();return json({items:rows.results||[]});}
        if(request.method==="POST"){
          const idem=await idemStart(u.id);if(idem?.response)return idem.response;
          if(!write)return json({error:"Permission denied"},403);if(!csrfValid(await getSession()))return json({error:"Invalid request token"},403);
          let b;try{b=await request.json()}catch{return json({error:"Invalid JSON"},400)}
          if(!Array.isArray(b.travelers)||b.travelers.length<1||b.travelers.length>500||b.travelers.length>caseRow.travelers_count||b.travelers.some(t=>!t||typeof t.fullName!=="string"||t.fullName.trim().length<2||t.fullName.length>120||typeof(t.phone??"")!=="string"||(t.phone??"").length>40||typeof(t.passportLast4!=="undefined"?t.passportLast4:"")!=="string"||!/^(\d{4})?$/.test(t.passportLast4??"")))return json({error:"Use names and optional last four passport digits only"},400);
          const stmts=[env.DB.prepare("DELETE FROM umrah_hajj_travelers WHERE case_id=?").bind(id),...b.travelers.map(t=>env.DB.prepare("INSERT INTO umrah_hajj_travelers(id,case_id,full_name,phone,passport_last4) VALUES(?,?,?,?,?)").bind(randomId(),id,t.fullName.trim(),(t.phone??"").trim(),t.passportLast4??""))];
          await env.DB.batch(stmts);await auditEvent(u,"umrah_hajj.travelers_updated","umrah_hajj_case",id,caseRow.branch_id,{count:b.travelers.length});const payload={ok:true,count:b.travelers.length};await idemSave(u.id,idem,payload,200);return json(payload);
        }
      }
      if(sub==="documents"){
        if(request.method==="GET"){if(!read)return json({error:"Permission denied"},403);const rows=await env.DB.prepare("SELECT id,doc_type,document_no,amount,currency,notes,created_at FROM umrah_hajj_documents WHERE case_id=? ORDER BY created_at DESC").bind(id).all();return json({items:rows.results||[]});}
        if(request.method==="POST"){
          const idem=await idemStart(u.id);if(idem?.response)return idem.response;
          if(!write)return json({error:"Permission denied"},403);if(!csrfValid(await getSession()))return json({error:"Invalid request token"},403);
          let b;try{b=await request.json()}catch{return json({error:"Invalid JSON"},400)}
          if(!b||!["invoice","receipt"].includes(b.docType)||typeof b.documentNo!=="string"||b.documentNo.trim().length<3||b.documentNo.trim().length>60||typeof b.amount!=="number"||!Number.isFinite(b.amount)||b.amount<0||b.amount>1e10||!["PKR","SAR","USD"].includes(b.currency)||typeof(b.notes??"")!=="string"||(b.notes??"").length>500)return json({error:"Invalid invoice or receipt"},400);
          const docId=randomId();try{await env.DB.prepare("INSERT INTO umrah_hajj_documents(id,case_id,doc_type,document_no,amount,currency,notes,issued_by) VALUES(?,?,?,?,?,?,?,?)").bind(docId,id,b.docType,b.documentNo.trim(),b.amount,b.currency,b.notes??"",u.id).run();}catch{return json({error:"Document number already exists"},409);}
          await auditEvent(u,"umrah_hajj.document_issued","umrah_hajj_document",docId,caseRow.branch_id,{docType:b.docType,amount:b.amount,currency:b.currency});const payload={document:{id:docId,caseId:id,docType:b.docType,documentNo:b.documentNo.trim(),amount:b.amount,currency:b.currency,notes:b.notes??""}};await idemSave(u.id,idem,payload,201);return json(payload,201);
        }
      }
      if(!sub&&request.method==="PATCH"){
        if(!write)return json({error:"Permission denied"},403);if(!csrfValid(await getSession()))return json({error:"Invalid request token"},403);
        let b;try{b=await request.json()}catch{return json({error:"Invalid JSON"},400)}
        const map={bookingStatus:"booking_status",visaStatus:"visa_status",makkahHotel:"makkah_hotel",makkahRoom:"makkah_room",madinahHotel:"madinah_hotel",madinahRoom:"madinah_room",transportDetails:"transport_details",ziyaratDetails:"ziyarat_details",airline:"airline",flightDetails:"flight_details",notes:"notes"};
        if(!b||typeof b!=="object"||Array.isArray(b)||!Object.keys(b).length||Object.keys(b).some(k=>!map[k]))return json({error:"Invalid update"},400);
        for(const [k,v] of Object.entries(b))if(typeof v!=="string"||v.length>4000||(k==="bookingStatus"&&!uhStatuses.includes(v))||(k==="visaStatus"&&!uhVisas.includes(v))||(k==="makkahHotel"&&v.length>160)||(k==="makkahRoom"&&v.length>80)||(k==="madinahHotel"&&v.length>160)||(k==="madinahRoom"&&v.length>80))return json({error:"Invalid field value"},400);
        const sets=Object.keys(b).map(k=>map[k]+"=?"),vals=Object.keys(b).map(k=>b[k]);await env.DB.prepare("UPDATE umrah_hajj_cases SET "+sets.join(",")+",updated_by=?,updated_at=datetime('now') WHERE id=?").bind(...vals,u.id,id).run();
        await auditEvent(u,"umrah_hajj.updated","umrah_hajj_case",id,caseRow.branch_id,{fields:Object.keys(b)});return json({item:uhMap(await env.DB.prepare("SELECT * FROM umrah_hajj_cases WHERE id=?").bind(id).first())});
      }
      if(!sub&&request.method==="DELETE"){
        if(!write)return json({error:"Permission denied"},403);if(!csrfValid(await getSession()))return json({error:"Invalid request token"},403);
        await env.DB.prepare("UPDATE umrah_hajj_cases SET deleted_at=datetime('now'),updated_by=?,updated_at=datetime('now') WHERE id=?").bind(u.id,id).run();await auditEvent(u,"umrah_hajj.archived","umrah_hajj_case",id,caseRow.branch_id);return json({ok:true});
      }
    }
    return json({error:"Umrah/Hajj route not found"},404);
  }


  // Owner console API: profile, dashboard, branches, staff, permissions, portal admin and audit.
  if(url.pathname.startsWith("/api/backup")){
    const u=await currentUser();if(!u)return json({error:"Authentication required"},401);if(u.role!=="owner")return json({error:"Owner access required"},403);
    const tail=url.pathname.slice("/api".length);
    const backupTables=["branches","users","role_permissions","app_settings","travel_cases","umrah_hajj_cases","umrah_hajj_travelers","umrah_hajj_documents","business_documents","portal_customers","portal_requests","audit_logs"];
  const backupSchema="0009";
  const backupColumns={};
  const getBackupColumns=async()=>{for(const name of backupTables){if(!backupColumns[name]){const info=await env.DB.prepare("PRAGMA table_info('"+name+"')").all();backupColumns[name]=(info.results||[]).map(x=>x.name);}}return backupColumns;};
  const backupCounts=async()=>{const out={};for(const name of backupTables){const r=await env.DB.prepare("SELECT COUNT(*) n FROM "+name).first();out[name]=Number(r?.n||0);}return out;};
  const takeSnapshot=async()=>{const data={};for(const name of backupTables){const rows=await env.DB.prepare("SELECT * FROM "+name).all();data[name]=rows.results||[];}const counts=await backupCounts();return {format:"RAHI-ELITE-ULTIMATE-BACKUP",schemaVersion:backupSchema,createdAt:new Date().toISOString(),branchCount:counts.branches,counts,data};};
  const validateBackup=async input=>{
    if(!input||typeof input!=="object"||input.format!=="RAHI-ELITE-ULTIMATE-BACKUP"||input.schemaVersion!==backupSchema||!input.data||typeof input.data!=="object")throw new Error("Unsupported or invalid RAHI ELITE backup file.");
    const cols=await getBackupColumns(),counts={};let total=0;
    for(const name of backupTables){const rows=input.data[name];if(!Array.isArray(rows))throw new Error("Backup is incomplete: missing "+name+".");counts[name]=rows.length;total+=rows.length;for(const row of rows){if(!row||typeof row!=="object"||Array.isArray(row))throw new Error("Invalid row in "+name+".");const keys=Object.keys(row);if(keys.length!==cols[name].length||keys.some(k=>!cols[name].includes(k))||cols[name].some(k=>!Object.prototype.hasOwnProperty.call(row,k)))throw new Error("Column mismatch in "+name+".");}}
    const branches=new Set(input.data.branches.map(x=>x.id));if(!branches.size)throw new Error("Backup must contain at least one branch.");
    const owners=input.data.users.filter(x=>x.role==="owner"&&x.is_active===1&&!x.deleted_at);if(!owners.length)throw new Error("Backup must contain at least one active owner account.");
    for(const name of ["users","travel_cases","umrah_hajj_cases","business_documents","audit_logs"])for(const row of input.data[name])if(row.branch_id&&!branches.has(row.branch_id))throw new Error("Branch ownership reference is invalid in "+name+".");
    const userIds=new Set(input.data.users.map(x=>x.id)),caseIds=new Set(input.data.umrah_hajj_cases.map(x=>x.id)),portalIds=new Set(input.data.portal_customers.map(x=>x.id));
    for(const name of ["users","travel_cases","umrah_hajj_cases","business_documents","portal_customers","app_settings"])for(const row of input.data[name])for(const col of ["created_by","updated_by"])if(row[col]&&!userIds.has(row[col]))throw new Error("User reference is invalid in "+name+"."+col+".");
    for(const row of input.data.umrah_hajj_documents)if(row.issued_by&&!userIds.has(row.issued_by))throw new Error("User reference is invalid in umrah_hajj_documents.issued_by.");
    for(const row of input.data.audit_logs)if((row.actor_user_id&&!userIds.has(row.actor_user_id))||(row.branch_id&&!branches.has(row.branch_id)))throw new Error("Audit ownership reference is invalid.");
    for(const name of ["umrah_hajj_travelers","umrah_hajj_documents"])for(const row of input.data[name])if(!caseIds.has(row.case_id))throw new Error("Pilgrimage case reference is invalid in "+name+".");
    for(const row of input.data.portal_requests)if(!portalIds.has(row.portal_customer_id))throw new Error("Portal customer reference is invalid in portal_requests.");
    if(total>5000)throw new Error("This backup exceeds the safe single-transaction restore limit of 5,000 records.");
    return {counts,branches:input.data.branches.length,users:input.data.users.length,totalRecords:total};
  };
  if(request.method==="GET"&&tail==="/backup/manifest"){
    const snap=await takeSnapshot(),branches=await env.DB.prepare("SELECT id,code,name,is_main FROM branches WHERE deleted_at IS NULL ORDER BY is_main DESC,name").all();
    return json({format:"RAHI-ELITE-ULTIMATE-BACKUP",schemaVersion:backupSchema,tables:backupTables,counts:snap.counts,branches:branches.results||[],encryption:"Client-side AES-256-GCM; PBKDF2-SHA-256; 250,000 iterations"});
  }
  if(request.method==="GET"&&tail==="/backup/export"){
    const snap=await takeSnapshot();await auditEvent(u,"backup.exported","backup",snap.createdAt,null,{scope:"all-branches"});return json(snap);
  }
  if(request.method==="GET"&&tail==="/backup/snapshots"){
    const rows=await env.DB.prepare("SELECT key,value_json,updated_at FROM app_settings WHERE key LIKE 'backup.snapshot.%' ORDER BY updated_at DESC").all();
    const items=(rows.results||[]).map(r=>{let value={};try{value=JSON.parse(r.value_json)}catch{}return {name:r.key.slice("backup.snapshot.".length),size:r.value_json.length,createdAt:r.updated_at||value.createdAt};});
    return json({items});
  }
  const snapMatch=tail.match(/^\/backup\/snapshots\/(pre-restore-[A-Za-z0-9T_-]+\.json)$/);
  if(snapMatch&&request.method==="GET"){
    const row=await env.DB.prepare("SELECT value_json FROM app_settings WHERE key=?").bind("backup.snapshot."+snapMatch[1]).first();if(!row)return json({error:"Safety snapshot not found or invalid."},404);
    try{const value=JSON.parse(row.value_json);await validateBackup(value);return json(value)}catch{return json({error:"Safety snapshot not found or invalid."},404);}
  }
  if(request.method==="POST"&&(tail==="/backup/inspect"||tail==="/backup/restore")){
    if(!csrfValid(await getSession()))return json({error:"Invalid request token"},403);let b;try{b=await request.json()}catch{return json({error:"Invalid JSON"},400)}
    if(tail==="/backup/inspect"){try{const result=await validateBackup(b?.backup);return json({valid:true,...result,warning:"Restore replaces the current application data. A protected pre-restore server snapshot will be created first."});}catch(e){return json({valid:false,error:e.message},400);}}
    if(b?.confirmation!=="RESTORE RAHI ELITE DATA")return json({error:"The exact restore confirmation phrase is required."},400);
    try{await validateBackup(b?.backup);const actual=await crypto.subtle.digest("SHA-256",enc.encode(JSON.stringify(b.backup))),actualHex=[...new Uint8Array(actual)].map(x=>x.toString(16).padStart(2,"0")).join("");if(typeof b.fingerprint!=="string"||!/^[a-f0-9]{64}$/.test(b.fingerprint)||!safeEq(actualHex,b.fingerprint))return json({error:"Backup fingerprint mismatch. Re-select and inspect the backup file."},400);}catch(e){return json({error:e.message||"Invalid backup fingerprint."},400);}
    const safety=await takeSnapshot(),safetyName="pre-restore-"+new Date().toISOString().replace(/[:.]/g,"-")+"-"+randomId().slice(0,8)+".json";
    const deleteOrder=[...backupTables].reverse(),statements=[];
    for(const name of deleteOrder)statements.push(env.DB.prepare("DELETE FROM "+name));
    const cols=await getBackupColumns();
    for(const name of backupTables){for(const row of b.backup.data[name]){const keys=cols[name];statements.push(env.DB.prepare("INSERT INTO "+name+" ("+keys.join(",")+") VALUES ("+keys.map(()=>"?").join(",")+")").bind(...keys.map(k=>row[k])));}}
    statements.push(env.DB.prepare("DELETE FROM idempotency_records"));
    const restoredOwner=b.backup.data.users.find(x=>x.role==="owner"&&x.is_active===1&&!x.deleted_at);statements.push(env.DB.prepare("INSERT INTO audit_logs(id,actor_user_id,event_type,target_type,target_id,branch_id,details_json) VALUES(?,?,?,?,?,?,?)").bind(randomId(),restoredOwner.id,"backup.restored","backup",b.backup.createdAt,restoredOwner.branch_id,JSON.stringify({safetySnapshot:safetyName})));
    try{
      await env.DB.batch(statements);
      const fk=await env.DB.prepare("PRAGMA foreign_key_check").first();if(fk)throw new Error("Foreign-key validation failed after restore.");
      await env.DB.prepare("INSERT INTO app_settings(key,value_json,updated_by,updated_at) VALUES(?,?,NULL,datetime('now')) ON CONFLICT(key) DO UPDATE SET value_json=excluded.value_json,updated_by=NULL,updated_at=datetime('now')").bind("backup.snapshot."+safetyName,JSON.stringify(safety)).run();
      const restoredCounts=await backupCounts();return json({ok:true,restoredCounts,safetySnapshot:safetyName,message:"Restore completed. Existing browser sessions were not restored."});
    }catch(e){return json({error:"Restore could not be verified. Check the database before continuing. "+String(e?.message||"Restore failed.")},500);}
  }

    return json({error:"Backup route not found"},404);
  }

  if(url.pathname.startsWith("/api/owner")){
    const u=await currentUser();if(!u)return json({error:"Authentication required"},401);if(u.role!=="owner")return json({error:"Owner access required"},403);
    const tail=url.pathname.slice("/api/owner".length);
    const readSetting=async(key,fallback)=>{const r=await env.DB.prepare("SELECT value_json FROM app_settings WHERE key=?").bind(key).first();try{return r?JSON.parse(r.value_json):fallback}catch{return fallback}};
    const writeSetting=async(key,value)=>env.DB.prepare("INSERT INTO app_settings(key,value_json,updated_by,updated_at) VALUES(?,?,?,datetime('now')) ON CONFLICT(key) DO UPDATE SET value_json=excluded.value_json,updated_by=excluded.updated_by,updated_at=datetime('now')").bind(key,JSON.stringify(value),u.id).run();
    const permissionKeys=["dashboard.read","customers.read","customers.write","bookings.read","bookings.write","finance.read","finance.write","reports.read","staff.read","staff.manage","branches.read","branches.manage","settings.manage","audit.read"];
    const branchPublic=async b=>{const [a,t]=await Promise.all([env.DB.prepare("SELECT COUNT(*) n FROM users WHERE branch_id=? AND role!='owner' AND is_active=1 AND deleted_at IS NULL").bind(b.id).first(),env.DB.prepare("SELECT COUNT(*) n FROM users WHERE branch_id=? AND role!='owner' AND deleted_at IS NULL").bind(b.id).first()]);return {id:b.id,code:b.code,name:b.name,isMain:Boolean(b.is_main),isActive:Boolean(b.is_active),createdAt:b.created_at,staffCount:Number(t?.n||0),activeStaffCount:Number(a?.n||0)};};
    if(request.method==="GET"&&tail==="/dashboard"){
      const [staff,active,branches,owners,profile,activity]=await Promise.all([
        env.DB.prepare("SELECT COUNT(*) n FROM users WHERE role!='owner' AND deleted_at IS NULL").first(),
        env.DB.prepare("SELECT COUNT(*) n FROM users WHERE role!='owner' AND is_active=1 AND deleted_at IS NULL").first(),
        env.DB.prepare("SELECT COUNT(*) n FROM branches WHERE is_active=1 AND deleted_at IS NULL").first(),
        env.DB.prepare("SELECT COUNT(*) n FROM users WHERE role='owner' AND deleted_at IS NULL").first(),
        readSetting("business.profile",null),
        env.DB.prepare("SELECT a.id,a.event_type,a.target_type,a.target_id,a.created_at,u.full_name actor_name FROM audit_logs a LEFT JOIN users u ON u.id=a.actor_user_id ORDER BY a.created_at DESC LIMIT 8").all()
      ]);
      return json({metrics:{staff:Number(staff?.n||0),activeStaff:Number(active?.n||0),branches:Number(branches?.n||0),ownerAccounts:Number(owners?.n||0)},profileConfigured:Boolean(profile),agencyName:profile?.agencyName||"RAHI ELITE",recentActivity:activity.results||[]});
    }
    const defaultProfile={agencyName:"RAHI ELITE TRAVEL AGENCY",legalName:"",email:"",phone:"",alternatePhone:"",address:"",city:"",country:"Pakistan",currency:"PKR",timezone:"Asia/Karachi"};
    if(request.method==="GET"&&tail==="/profile")return json({profile:await readSetting("business.profile",defaultProfile)});
    if(request.method==="PUT"&&tail==="/profile"){
      if(!csrfValid(await getSession()))return json({error:"Invalid request token"},403);let b;try{b=await request.json()}catch{return json({error:"Invalid JSON"},400)}
      const keys=Object.keys(defaultProfile),v={...defaultProfile,...b};if(Object.keys(b).some(k=>!keys.includes(k))||typeof v.agencyName!=="string"||v.agencyName.trim().length<2||v.agencyName.length>120||typeof v.email!=="string"||!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(v.email)||v.email.length>254||!["PKR","SAR","USD"].includes(v.currency)||typeof v.timezone!=="string"||v.timezone.length>60||keys.some(k=>typeof v[k]!=="string"||v[k].length>(k==="address"?300:k==="legalName"?160:k==="city"||k==="country"?100: k==="phone"||k==="alternatePhone"?40:120)))return json({error:"Please check the agency profile fields"},400);
      await writeSetting("business.profile",v);await auditEvent(u,"business.profile.updated","business_profile","business.profile",u.branch_id,{fields:keys});return json({ok:true,profile:v});
    }
    if(request.method==="GET"&&tail==="/branches"){
      const rows=await env.DB.prepare("SELECT * FROM branches WHERE deleted_at IS NULL ORDER BY is_main DESC,name").all();const items=[];for(const b of rows.results||[])items.push(await branchPublic(b));return json({items});
    }
    if(request.method==="POST"&&tail==="/branches"){
      const idem=await idemStart(u.id);if(idem?.response)return idem.response;
      if(!csrfValid(await getSession()))return json({error:"Invalid request token"},403);let b;try{b=await request.json()}catch{return json({error:"Invalid JSON"},400)}
      if(typeof b.code!=="string"||!/^[A-Za-z0-9_-]{2,20}$/.test(b.code.trim())||typeof b.name!=="string"||b.name.trim().length<2||b.name.trim().length>100)return json({error:"Enter a valid branch code and name"},400);
      const id=randomId();try{await env.DB.prepare("INSERT INTO branches(id,code,name,is_main) VALUES(?,?,?,0)").bind(id,b.code.trim().toUpperCase(),b.name.trim()).run()}catch{return json({error:"Branch code already exists"},409);}
      await auditEvent(u,"branch.created","branch",id,u.branch_id,{code:b.code.trim().toUpperCase(),name:b.name.trim()});const payload={branch:await branchPublic(await env.DB.prepare("SELECT * FROM branches WHERE id=?").bind(id).first())};await idemSave(u.id,idem,payload,201);return json(payload,201);
    }
    const bm=tail.match(/^\/branches\/([0-9a-f-]{36})$/i);
    if(bm&&request.method==="PATCH"){
      if(!csrfValid(await getSession()))return json({error:"Invalid request token"},403);let b;try{b=await request.json()}catch{return json({error:"Invalid JSON"},400)}
      if(!b||Object.keys(b).length===0||Object.keys(b).some(k=>!["name","isActive"].includes(k))||(b.name!==undefined&&(typeof b.name!=="string"||b.name.trim().length<2||b.name.trim().length>100))||(b.isActive!==undefined&&typeof b.isActive!=="boolean"))return json({error:"Invalid branch update"},400);
      const old=await env.DB.prepare("SELECT * FROM branches WHERE id=? AND deleted_at IS NULL").bind(bm[1]).first();if(!old)return json({error:"Branch not found"},404);
      if(old.is_main&&b.isActive===false)return json({error:"The main branch cannot be deactivated"},400);
      if(b.isActive===false){const n=await env.DB.prepare("SELECT COUNT(*) n FROM users WHERE branch_id=? AND is_active=1 AND deleted_at IS NULL").bind(old.id).first();if(Number(n?.n||0))return json({error:"Move or deactivate assigned staff before deactivating this branch"},409);}
      await env.DB.prepare("UPDATE branches SET name=COALESCE(?,name),is_active=COALESCE(?,is_active),updated_at=datetime('now') WHERE id=?").bind(b.name?.trim()??null,b.isActive===undefined?null:(b.isActive?1:0),old.id).run();
      await auditEvent(u,"branch.updated","branch",old.id,u.branch_id,b);return json({branch:await branchPublic(await env.DB.prepare("SELECT * FROM branches WHERE id=?").bind(old.id).first())});
    }
    if(request.method==="GET"&&tail==="/permissions"){
      const roles=["manager","accountant","agent","staff"],rows=await env.DB.prepare("SELECT role,permission,allowed FROM role_permissions WHERE role IN ('manager','accountant','agent','staff')").all();
      const matrix=Object.fromEntries(roles.map(role=>[role,Object.fromEntries(permissionKeys.map(k=>[k,false]))]));for(const r of rows.results||[])if(matrix[r.role]&&permissionKeys.includes(r.permission))matrix[r.role][r.permission]=Boolean(r.allowed);
      return json({permissionKeys,roles,matrix});
    }
    if(request.method==="PUT"&&tail==="/permissions"){
      if(!csrfValid(await getSession()))return json({error:"Invalid request token"},403);let b;try{b=await request.json()}catch{return json({error:"Invalid JSON"},400)}
      const roles=["manager","accountant","agent","staff"],entries=b?.permissions&&typeof b.permissions==="object"&&!Array.isArray(b.permissions)?Object.entries(b.permissions):[];
      if(!roles.includes(b?.role)||entries.length!==permissionKeys.length||entries.some(([k,v])=>!permissionKeys.includes(k)||typeof v!=="boolean"))return json({error:"Submit the complete known permission set"},400);
      await env.DB.batch(entries.map(([k,v])=>env.DB.prepare("INSERT INTO role_permissions(role,permission,allowed,updated_at) VALUES(?,?,?,datetime('now')) ON CONFLICT(role,permission) DO UPDATE SET allowed=excluded.allowed,updated_at=datetime('now')").bind(b.role,k,v?1:0)));
      await auditEvent(u,"permissions.updated","role",b.role,u.branch_id,{enabled:entries.filter(([,v])=>v).map(([k])=>k)});return json({ok:true,role:b.role,updated:entries.length});
    }
    if(request.method==="GET"&&tail==="/staff"){
      const rows=await env.DB.prepare("SELECT u.id,u.full_name,u.email,u.role,u.branch_id,u.is_active,u.last_login_at,u.created_at,b.name branch_name FROM users u LEFT JOIN branches b ON b.id=u.branch_id WHERE u.role!='owner' AND u.deleted_at IS NULL ORDER BY u.created_at DESC").all();
      return json({items:(rows.results||[]).map(x=>({id:x.id,fullName:x.full_name,email:x.email,role:x.role,branchId:x.branch_id,branchName:x.branch_name,isActive:Boolean(x.is_active),lastLoginAt:x.last_login_at,createdAt:x.created_at}))});
    }
    if(request.method==="POST"&&tail==="/staff"){
      const idem=await idemStart(u.id);if(idem?.response)return idem.response;
      if(!csrfValid(await getSession()))return json({error:"Invalid request token"},403);let b;try{b=await request.json()}catch{return json({error:"Invalid JSON"},400)}
      if(typeof b.fullName!=="string"||b.fullName.trim().length<2||b.fullName.length>100||typeof b.email!=="string"||!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(b.email)||b.email.length>254||!["manager","accountant","agent","staff"].includes(b.role)||typeof b.branchId!=="string"||typeof b.password!=="string"||b.password.length<12||b.password.length>128)return json({error:"Enter valid staff details. Password must be at least 12 characters."},400);
      const branch=await env.DB.prepare("SELECT id FROM branches WHERE id=? AND is_active=1 AND deleted_at IS NULL").bind(b.branchId).first();if(!branch)return json({error:"Select an active branch"},400);
      const id=randomId(),pw=await hash(b.password);try{await env.DB.prepare("INSERT INTO users(id,full_name,email,password_hash,role,branch_id,must_change_password) VALUES(?,?,?,?,?,?,1)").bind(id,b.fullName.trim(),b.email.trim().toLowerCase(),pw,b.role,b.branchId).run()}catch{return json({error:"An account with this email already exists"},409);}
      await auditEvent(u,"staff.created","user",id,b.branchId,{role:b.role});const payload={staff:{id,fullName:b.fullName.trim(),email:b.email.trim(),role:b.role,branchId:b.branchId,isActive:true,mustChangePassword:true}};await idemSave(u.id,idem,payload,201);return json(payload,201);
    }
    const sm=tail.match(/^\/staff\/([0-9a-f-]{36})(?:\/reset-password)?$/i);
    if(sm&&request.method==="PATCH"&&!tail.endsWith("/reset-password")){
      if(!csrfValid(await getSession()))return json({error:"Invalid request token"},403);let b;try{b=await request.json()}catch{return json({error:"Invalid JSON"},400)}
      if(!b||!Object.keys(b).length||Object.keys(b).some(k=>!["fullName","role","branchId","isActive"].includes(k))||(b.fullName!==undefined&&(typeof b.fullName!=="string"||b.fullName.trim().length<2||b.fullName.length>100))||(b.role!==undefined&&!["manager","accountant","agent","staff"].includes(b.role))||(b.branchId!==undefined&&typeof b.branchId!=="string")||(b.isActive!==undefined&&typeof b.isActive!=="boolean"))return json({error:"Invalid staff update"},400);
      const old=await env.DB.prepare("SELECT * FROM users WHERE id=? AND role!='owner' AND deleted_at IS NULL").bind(sm[1]).first();if(!old)return json({error:"Staff account not found"},404);
      if(b.branchId&&!await env.DB.prepare("SELECT id FROM branches WHERE id=? AND is_active=1 AND deleted_at IS NULL").bind(b.branchId).first())return json({error:"Select an active branch"},400);
      await env.DB.prepare("UPDATE users SET full_name=COALESCE(?,full_name),role=COALESCE(?,role),branch_id=COALESCE(?,branch_id),is_active=COALESCE(?,is_active),updated_at=datetime('now') WHERE id=?").bind(b.fullName?.trim()??null,b.role??null,b.branchId??null,b.isActive===undefined?null:(b.isActive?1:0),old.id).run();
      await auditEvent(u,"staff.updated","user",old.id,b.branchId||old.branch_id,b);return json({ok:true});
    }
    if(sm&&request.method==="POST"&&tail.endsWith("/reset-password")){
      if(!csrfValid(await getSession()))return json({error:"Invalid request token"},403);let b;try{b=await request.json()}catch{return json({error:"Invalid JSON"},400)}
      if(typeof b.password!=="string"||b.password.length<12||b.password.length>128)return json({error:"Temporary password must be at least 12 characters"},400);
      const old=await env.DB.prepare("SELECT id,branch_id FROM users WHERE id=? AND role!='owner' AND deleted_at IS NULL").bind(sm[1]).first();if(!old)return json({error:"Staff account not found"},404);
      await env.DB.prepare("UPDATE users SET password_hash=?,must_change_password=1,updated_at=datetime('now') WHERE id=?").bind(await hash(b.password),old.id).run();await auditEvent(u,"staff.password_reset","user",old.id,old.branch_id,{mustChangePassword:true});return json({ok:true,mustChangePassword:true});
    }
    if(request.method==="GET"&&tail==="/portal-customers"){
      const rows=await env.DB.prepare("SELECT id,full_name,email,phone,is_active,last_login_at,created_at FROM portal_customers ORDER BY created_at DESC").all();return json({items:(rows.results||[]).map(x=>({id:x.id,fullName:x.full_name,email:x.email,phone:x.phone,isActive:Boolean(x.is_active),lastLoginAt:x.last_login_at,createdAt:x.created_at}))});
    }
    if(request.method==="POST"&&tail==="/portal-customers"){
      const idem=await idemStart(u.id);if(idem?.response)return idem.response;
      if(!csrfValid(await getSession()))return json({error:"Invalid request token"},403);let b;try{b=await request.json()}catch{return json({error:"Invalid JSON"},400)}
      if(typeof b.fullName!=="string"||b.fullName.trim().length<2||b.fullName.length>100||typeof b.email!=="string"||!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(b.email)||b.email.length>254||typeof b.phone!=="string"||b.phone.trim().length<7||b.phone.length>40||typeof b.password!=="string"||b.password.length<12||b.password.length>128)return json({error:"Enter valid customer details; temporary password must be at least 12 characters"},400);
      const id=randomId();try{await env.DB.prepare("INSERT INTO portal_customers(id,full_name,email,phone,password_hash,created_by) VALUES(?,?,?,?,?,?)").bind(id,b.fullName.trim(),b.email.trim().toLowerCase(),b.phone.trim(),await hash(b.password),u.id).run()}catch{return json({error:"A portal account already exists for this email"},409);}
      await auditEvent(u,"portal.customer_created","portal_customer",id,u.branch_id,{});const payload={customer:{id,fullName:b.fullName.trim(),email:b.email.trim(),phone:b.phone.trim(),mustChangePassword:true}};await idemSave(u.id,idem,payload,201);return json(payload,201);
    }
    const pm=tail.match(/^\/portal-customers\/([0-9a-f-]{36})(?:\/reset-password)?$/i);
    if(pm&&request.method==="PATCH"&&!tail.endsWith("/reset-password")){
      if(!csrfValid(await getSession()))return json({error:"Invalid request token"},403);let b;try{b=await request.json()}catch{return json({error:"Invalid JSON"},400)}if(typeof b.isActive!=="boolean")return json({error:"Invalid customer account update"},400);
      const old=await env.DB.prepare("SELECT id FROM portal_customers WHERE id=?").bind(pm[1]).first();if(!old)return json({error:"Portal customer not found"},404);
      await env.DB.prepare("UPDATE portal_customers SET is_active=?,updated_at=datetime('now') WHERE id=?").bind(b.isActive?1:0,old.id).run();await auditEvent(u,"portal.customer_status_changed","portal_customer",old.id,u.branch_id,{isActive:b.isActive});return json({ok:true});
    }
    if(pm&&request.method==="POST"&&tail.endsWith("/reset-password")){
      if(!csrfValid(await getSession()))return json({error:"Invalid request token"},403);let b;try{b=await request.json()}catch{return json({error:"Invalid JSON"},400)}if(typeof b.password!=="string"||b.password.length<12||b.password.length>128)return json({error:"Temporary password must contain at least 12 characters"},400);
      const old=await env.DB.prepare("SELECT id FROM portal_customers WHERE id=?").bind(pm[1]).first();if(!old)return json({error:"Portal customer not found"},404);
      await env.DB.prepare("UPDATE portal_customers SET password_hash=?,must_change_password=1,updated_at=datetime('now') WHERE id=?").bind(await hash(b.password),old.id).run();await auditEvent(u,"portal.customer_password_reset","portal_customer",old.id,u.branch_id,{mustChangePassword:true});return json({ok:true,mustChangePassword:true});
    }
    if(request.method==="GET"&&tail==="/portal-requests"){
      const rows=await env.DB.prepare("SELECT r.*,c.full_name,c.email,c.phone FROM portal_requests r JOIN portal_customers c ON c.id=r.portal_customer_id ORDER BY CASE r.status WHEN 'pending' THEN 0 WHEN 'in_progress' THEN 1 ELSE 2 END,r.created_at DESC LIMIT 200").all();
      return json({items:(rows.results||[]).map(x=>({id:x.id,customerName:x.full_name,email:x.email,phone:x.phone,requestType:x.request_type,serviceType:x.service_type,message:x.message,preferredDate:x.preferred_date,status:x.status,createdAt:x.created_at}))});
    }
    const prm=tail.match(/^\/portal-requests\/([0-9a-f-]{36})$/i);
    if(prm&&request.method==="PATCH"){
      if(!csrfValid(await getSession()))return json({error:"Invalid request token"},403);let b;try{b=await request.json()}catch{return json({error:"Invalid JSON"},400)}if(!["pending","in_progress","resolved","rejected"].includes(b.status))return json({error:"Invalid request status"},400);
      const old=await env.DB.prepare("SELECT id FROM portal_requests WHERE id=?").bind(prm[1]).first();if(!old)return json({error:"Portal request not found"},404);
      await env.DB.prepare("UPDATE portal_requests SET status=?,updated_at=datetime('now') WHERE id=?").bind(b.status,old.id).run();await auditEvent(u,"portal.request_status_changed","portal_request",old.id,u.branch_id,{status:b.status});return json({ok:true});
    }
    if(request.method==="GET"&&tail==="/audit"){
      if(!await allowed(u,"audit.read"))return json({error:"Permission denied"},403);
      const rows=await env.DB.prepare("SELECT a.id,a.event_type,a.target_type,a.target_id,a.created_at,u.full_name actor_name FROM audit_logs a LEFT JOIN users u ON u.id=a.actor_user_id ORDER BY a.created_at DESC LIMIT 100").all();return json({items:rows.results||[]});
    }


    return json({error:"Owner route not found"},404);
  }


  // Customer portal API with isolated portal sessions and phone/email scoped read access.
  if(url.pathname.startsWith("/api/portal")){
    const tail=url.pathname.slice("/api/portal".length);
    const portalAudit=(event,target,id,details={})=>env.DB.prepare("INSERT INTO audit_logs(id,actor_user_id,event_type,target_type,target_id,branch_id,details_json) VALUES(?,NULL,?,?,?,NULL,?)").bind(randomId(),event,target,id,JSON.stringify(details)).run();
    const portalSession=await getSession(),portalId=portalSession?.data?.portalCustomerId;
    const portalCustomer=portalId?await env.DB.prepare("SELECT * FROM portal_customers WHERE id=? AND is_active=1").bind(portalId).first():null;
    const portalSafe=c=>({id:c.id,fullName:c.full_name,email:c.email,phone:c.phone,mustChangePassword:Boolean(c.must_change_password)});
    const portalRequired=()=>portalCustomer?null:json({error:"Customer sign-in required"},401);
    if(request.method==="POST"&&tail==="/login"){
      let b;try{b=await request.json()}catch{return json({error:"Invalid JSON"},400)}
      if(typeof b.email!=="string"||b.email.length>254||typeof b.password!=="string"||!b.password||b.password.length>128)return json({error:"Enter a valid email and password"},400);
      if(!await rateAllowed("portal:"+b.email.trim()))return json({error:"Too many login attempts; try again in 15 minutes"},429);
      const c=await env.DB.prepare("SELECT * FROM portal_customers WHERE email=? COLLATE NOCASE AND is_active=1").bind(b.email.trim()).first();
      if(!c||!await verify(b.password,c.password_hash))return json({error:String(c?.password_hash||"").startsWith("$argon2")?"Legacy portal password requires a verified migration path":"Email or password is incorrect"},401);
      const sid=randomId(),data={portalCustomerId:c.id,csrfToken:b64(crypto.getRandomValues(new Uint8Array(32)))},exp=await putSession(sid,data);
      await env.DB.prepare("UPDATE portal_customers SET last_login_at=datetime('now') WHERE id=?").bind(c.id).run();await portalAudit("portal.login","portal_customer",c.id,{});
      return json({customer:portalSafe(c),csrfToken:data.csrfToken},200,{"set-cookie":await hmac(env.SESSION_SECRET,sid).then(sig=>sidCookie(sid,sig,exp))});
    }
    if(request.method==="GET"&&tail==="/me"){
      const unauth=portalRequired();if(unauth)return unauth;return json({customer:portalSafe(portalCustomer),csrfToken:portalSession.data.csrfToken});
    }
    if(request.method==="POST"&&tail==="/logout"){
      const unauth=portalRequired();if(unauth)return unauth;if(!csrfValid(portalSession))return json({error:"Invalid request token"},403);
      await env.DB.prepare("DELETE FROM sessions WHERE sid=?").bind(portalSession.sid).run();return json({ok:true},200,{"set-cookie":"rahi.sid=; Path=/; HttpOnly; Secure; SameSite=Strict; Max-Age=0"});
    }
    if(request.method==="POST"&&tail==="/change-password"){
      const unauth=portalRequired();if(unauth)return unauth;if(!csrfValid(portalSession))return json({error:"Invalid request token"},403);
      let b;try{b=await request.json()}catch{return json({error:"Invalid JSON"},400)}
      if(typeof b.currentPassword!=="string"||typeof b.newPassword!=="string"||b.newPassword.length<12||b.newPassword.length>128)return json({error:"New password must contain at least 12 characters"},400);
      if(!await verify(b.currentPassword,portalCustomer.password_hash))return json({error:"Current password is incorrect"},401);
      await env.DB.prepare("UPDATE portal_customers SET password_hash=?,must_change_password=0,updated_at=datetime('now') WHERE id=?").bind(await hash(b.newPassword),portalCustomer.id).run();
      await portalAudit("portal.password_changed","portal_customer",portalCustomer.id,{});return json({ok:true});
    }
    if(request.method==="GET"&&tail==="/dashboard"){
      const unauth=portalRequired();if(unauth)return unauth;if(portalCustomer.must_change_password)return json({error:"Change your temporary password before using the portal"},403);
      const cleanPhone=v=>String(v||"").replace(/[\s().-]/g,""),phone=cleanPhone(portalCustomer.phone);
      const [travelRows,uhRows,docRows,reqRows]=await Promise.all([
        env.DB.prepare("SELECT * FROM travel_cases WHERE deleted_at IS NULL AND replace(replace(replace(replace(customer_phone,' ',''),'-',''),'(',''),')','')=? ORDER BY updated_at DESC LIMIT 100").bind(phone).all(),
        env.DB.prepare("SELECT service_type,reference_no,package_name,departure_date,return_date,visa_status,booking_status,travelers_count,makkah_hotel,madinah_hotel,airline,flight_details,transport_details,ziyarat_details,currency,updated_at FROM umrah_hajj_cases WHERE deleted_at IS NULL AND replace(replace(replace(replace(customer_phone,' ',''),'-',''),'(',''),')','')=? ORDER BY updated_at DESC LIMIT 100").bind(phone).all(),
        env.DB.prepare("SELECT id,document_type,document_no,issue_date,due_date,currency,items_json,subtotal,discount,total,paid_amount,status FROM business_documents WHERE deleted_at IS NULL AND ((customer_email<>'' AND customer_email=? COLLATE NOCASE) OR (customer_phone<>'' AND replace(replace(replace(replace(customer_phone,' ',''),'-',''),'(',''),')','')=?)) ORDER BY issue_date DESC LIMIT 100").bind(portalCustomer.email,phone).all(),
        env.DB.prepare("SELECT id,request_type,service_type,message,preferred_date,status,created_at FROM portal_requests WHERE portal_customer_id=? ORDER BY created_at DESC LIMIT 50").bind(portalCustomer.id).all()
      ]);
      const travel=(travelRows.results||[]).map(x=>({id:x.id,serviceType:x.service_type,referenceNo:x.reference_no,providerName:x.provider_name,origin:x.origin,destination:x.destination,startDate:x.start_date,endDate:x.end_date,passengerCount:x.passenger_count,status:x.status,details:x.details,updatedAt:x.updated_at}));
      const umrah=uhRows.results||[],documents=(docRows.results||[]).map(d=>({id:d.id,documentType:d.document_type,documentNo:d.document_no,issueDate:d.issue_date,dueDate:d.due_date,currency:d.currency,items:JSON.parse(d.items_json),subtotal:d.subtotal,discount:d.discount,total:d.total,paidAmount:d.paid_amount,balance:Math.max(0,d.total-d.paid_amount),status:d.status}));
      const today=new Intl.DateTimeFormat("en-CA",{timeZone:"Asia/Karachi"}).format(new Date());
      const reminders=documents.filter(d=>d.balance>0&&d.dueDate&&d.dueDate<=today).map(d=>({type:"payment_due",message:"Payment balance is due for "+d.documentNo,documentNo:d.documentNo,dueDate:d.dueDate,balance:d.balance,currency:d.currency}));
      const upcoming=[...travel.filter(x=>x.startDate&&x.startDate>=today).map(x=>({type:"travel",message:x.serviceType.toUpperCase()+" service is scheduled",date:x.startDate,referenceNo:x.referenceNo})),...umrah.filter(x=>x.departure_date&&x.departure_date>=today).map(x=>({type:"pilgrimage",message:x.service_type.toUpperCase()+" departure is scheduled",date:x.departure_date,referenceNo:x.reference_no}))];
      return json({customer:portalSafe(portalCustomer),travel,umrah,documents,reminders,upcoming,requests:(reqRows.results||[]).map(x=>({id:x.id,requestType:x.request_type,serviceType:x.service_type,message:x.message,preferredDate:x.preferred_date,status:x.status,createdAt:x.created_at}))});
    }
    if(request.method==="POST"&&tail==="/requests"){
      const idem=await idemStart(portalCustomer.id);if(idem?.response)return idem.response;
      const unauth=portalRequired();if(unauth)return unauth;if(portalCustomer.must_change_password)return json({error:"Change your temporary password before using the portal"},403);if(!csrfValid(portalSession))return json({error:"Invalid request token"},403);
      let b;try{b=await request.json()}catch{return json({error:"Invalid JSON"},400)}
      if(!["booking","support","complaint"].includes(b.requestType)||typeof b.message!=="string"||b.message.trim().length<8||b.message.length>3000||(b.serviceType!==undefined&&!["umrah","hajj","visa","ticket","hotel","transport","tour"].includes(b.serviceType))||(b.preferredDate!==undefined&&b.preferredDate!==null&&(typeof b.preferredDate!=="string"||!/^\d{4}-\d{2}-\d{2}$/.test(b.preferredDate)))||(b.requestType==="booking"&&!b.serviceType))return json({error:"Enter a request message of at least 8 characters and choose a service for booking requests"},400);
      const id=randomId();await env.DB.prepare("INSERT INTO portal_requests(id,portal_customer_id,request_type,service_type,message,preferred_date) VALUES(?,?,?,?,?,?)").bind(id,portalCustomer.id,b.requestType,b.serviceType??null,b.message.trim(),b.preferredDate??null).run();
      await portalAudit("portal.request_submitted","portal_request",id,{requestType:b.requestType});const payload={ok:true,id,status:"pending",message:"Your request has been sent to the agency."};await idemSave(portalCustomer.id,idem,payload,201);return json(payload,201);
    }
    return json({error:"Portal route not found"},404);
  }

  if(env.ASSETS&&(request.method==="GET"||request.method==="HEAD"))return env.ASSETS.fetch(request);
  return json({error:"Route not migrated yet"},404);
} };