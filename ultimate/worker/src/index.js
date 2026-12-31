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
  return json({error:"Route not migrated yet"},404);
} };