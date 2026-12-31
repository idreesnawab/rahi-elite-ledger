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
const json = (body, status = 200) => new Response(JSON.stringify(body), { status, headers: { "content-type":"application/json; charset=utf-8", "cache-control":"no-store, max-age=0", "x-content-type-options":"nosniff", "x-frame-options":"DENY", "referrer-policy":"no-referrer", "content-security-policy":"default-src 'none'; frame-ancestors 'none'" } });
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
  const b64 = b => btoa(String.fromCharCode(...new Uint8Array(b))).replace(/=/g,"").replace(/\\+/g,"-").replace(/\\//g,"_");
  const hmac = async (secret,value) => { const k=await crypto.subtle.importKey("raw",enc.encode(secret),{name:"HMAC",hash:"SHA-256"},false,["sign"]); return b64(await crypto.subtle.sign("HMAC",k,enc.encode(value))); };
  const safeEq = (a,b) => { if(typeof a!=="string"||typeof b!=="string"||a.length!==b.length)return false; let n=0; for(let i=0;i<a.length;i++)n|=a.charCodeAt(i)^b.charCodeAt(i); return n===0; };
  const sidCookie = (sid,sig,expires) => "rahi.sid="+sid+"."+sig+"; Path=/; HttpOnly; Secure; SameSite=Strict; Expires="+new Date(expires).toUTCString();
  const getSession = async () => { if(!env.SESSION_SECRET)return null; const raw=(request.headers.get("cookie")||"").split(";").map(x=>x.trim()).find(x=>x.startsWith("rahi.sid="))?.slice(9)||""; const at=raw.lastIndexOf("."); if(at<1)return null; const sid=raw.slice(0,at),sig=raw.slice(at+1); if(!safeEq(sig,await hmac(env.SESSION_SECRET,sid)))return null; const row=await env.DB.prepare("SELECT sess,expired FROM sessions WHERE sid=?").bind(sid).first(); if(!row||Number(row.expired)<=Date.now())return null; try{return {sid,data:JSON.parse(row.sess)}}catch{return null;} };
  const putSession = async (sid,data) => { const exp=Date.now()+28800000; await env.DB.prepare("INSERT INTO sessions(sid,sess,expired) VALUES(?,?,?) ON CONFLICT(sid) DO UPDATE SET sess=excluded.sess,expired=excluded.expired").bind(sid,JSON.stringify(data),exp).run(); return exp; };
  const csrfValid = s => Boolean(s?.data?.csrfToken)&&safeEq(request.headers.get("x-csrf-token")||"",s.data.csrfToken);
  const randomId = () => crypto.randomUUID();
  const hash = async p => { const salt=crypto.getRandomValues(new Uint8Array(16)); const k=await crypto.subtle.importKey("raw",enc.encode(p),"PBKDF2",false,["deriveBits"]); const bits=await crypto.subtle.deriveBits({name:"PBKDF2",hash:"SHA-256",salt,iterations:310000},k,256); return "pbkdf2-sha256$310000$"+b64(salt)+"$"+b64(bits); };
  const verify = async (p,v) => { const a=String(v||"").split("$"); if(a.length!==4||a[0]!=="pbkdf2-sha256"||a[1]!=="310000")return false; const salt=Uint8Array.from(atob(a[2].replace(/-/g,"+").replace(/_/g,"/")+"=".repeat((4-a[2].length%4)%4)),x=>x.charCodeAt(0)); const k=await crypto.subtle.importKey("raw",enc.encode(p),"PBKDF2",false,["deriveBits"]); const bits=await crypto.subtle.deriveBits({name:"PBKDF2",hash:"SHA-256",salt,iterations:310000},k,256); return safeEq(b64(bits),a[3]); };
  if(request.method==="GET"&&url.pathname==="/api/auth/csrf"){ if(!env.SESSION_SECRET)return json({error:"Session signing secret is not configured"},503); let s=await getSession(); if(!s)s={sid:randomId(),data:{}}; s.data.csrfToken ||= b64(crypto.getRandomValues(new Uint8Array(32))); const exp=await putSession(s.sid,s.data); return json({csrfToken:s.data.csrfToken},200,{"set-cookie":await hmac(env.SESSION_SECRET,s.sid).then(sig=>sidCookie(s.sid,sig,exp))}); }
  if(request.method==="GET"&&url.pathname==="/api/auth/me"){ const s=await getSession(); if(!s?.data?.userId)return json({error:"Authentication required"},401); const u=await env.DB.prepare("SELECT id,full_name,email,role,branch_id,must_change_password FROM users WHERE id=? AND is_active=1 AND deleted_at IS NULL").bind(s.data.userId).first(); if(!u)return json({error:"Authentication required"},401); return json({user:{id:u.id,fullName:u.full_name,email:u.email,role:u.role,branchId:u.branch_id,mustChangePassword:Boolean(u.must_change_password)},csrfToken:s.data.csrfToken}); }
  if(request.method==="POST"&&url.pathname==="/api/auth/logout"){ const s=await getSession(); if(!s?.data?.userId)return json({error:"Authentication required"},401); if(!csrfValid(s))return json({error:"Invalid request token"},403); await env.DB.prepare("DELETE FROM sessions WHERE sid=?").bind(s.sid).run(); return json({ok:true},200,{"set-cookie":"rahi.sid=; Path=/; HttpOnly; Secure; SameSite=Strict; Max-Age=0"}); }
  if(request.method==="POST"&&url.pathname==="/api/auth/login"){ if(!env.SESSION_SECRET)return json({error:"Session signing secret is not configured"},503); let b; try{b=await request.json()}catch{return json({error:"Invalid JSON"},400)} if(typeof b.email!=="string"||b.email.length>254||typeof b.password!=="string"||!b.password||b.password.length>128)return json({error:"Invalid login details"},400); const u=await env.DB.prepare("SELECT * FROM users WHERE email=? COLLATE NOCASE AND is_active=1 AND deleted_at IS NULL").bind(b.email.trim()).first(); if(!u||!await verify(b.password,u.password_hash))return json({error:u&&String(u.password_hash).startsWith("$argon2")?"Legacy Argon2 password requires a verified migration path":"Email or password is incorrect"},401); const sid=randomId(),data={userId:u.id,csrfToken:b64(crypto.getRandomValues(new Uint8Array(32)))}; const exp=await putSession(sid,data); await env.DB.prepare("UPDATE users SET last_login_at=datetime('now'),updated_at=datetime('now') WHERE id=?").bind(u.id).run(); await env.DB.prepare("INSERT INTO audit_logs(id,actor_user_id,event_type,target_type,target_id,branch_id,details_json) VALUES(?,?,?,?,?,?,?)").bind(randomId(),u.id,"auth.login","user",u.id,u.branch_id,"{}").run(); return json({user:{id:u.id,fullName:u.full_name,email:u.email,role:u.role,branchId:u.branch_id,mustChangePassword:Boolean(u.must_change_password)},csrfToken:data.csrfToken},200,{"set-cookie":await hmac(env.SESSION_SECRET,sid).then(sig=>sidCookie(sid,sig,exp))}); }
  return json({error:"Route not migrated yet"},404);
} };