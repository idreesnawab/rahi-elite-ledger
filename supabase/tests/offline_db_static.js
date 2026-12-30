'use strict';
const fs=require('fs');
const source=fs.readFileSync('offline-db.js','utf8');
const app=fs.readFileSync('index.html','utf8');
const serviceWorker=fs.readFileSync('service-worker.js','utf8');
const headers=fs.readFileSync('_headers','utf8');
const required=[
 "DB_VERSION=7",
 "function scopeRows(table,rows,ctx)",
 "function assertLocalWrite(table,operation,row,ctx,isExisting=false)",
 "async function localContext(client)",
 "function isNetworkError(error)",
 "function compareFilter(row,column,operator,value)",
 "if(o.type==='neq'||o.type==='gt'||o.type==='gte'||o.type==='lt'||o.type==='lte')",
 "if(o.type==='match')",
 "if(o.type==='filter')",
 "if(o.type==='or')",
 "if(prop==='range')",
 "if(prop==='rpc')",
 "No changes were made."
];
for(const token of required)if(!source.includes(token))throw new Error('Offline DB requirement missing: '+token);
const rpcHandlers=[
 "create_cashbook_entry","create_cashbook_transfer","create_supplier_bill","pay_supplier_bill",
 "receive_customer_payment","refund_customer_payment","create_v11_voucher",
 "v11_request_branch_transfer","v11_approve_branch_transfer","v11_complete_branch_transfer"
];
for(const name of rpcHandlers)if(!source.includes("name==='"+name+"'")&&!source.includes("includes(name)"))throw new Error('Offline accounting RPC handler missing: '+name);
if(!source.includes("kind:'rpc'")||!source.includes("status:'pending'"))throw new Error('Offline RPC durable queue missing.');
if(!source.includes("client.auth.getSession()"))throw new Error('Offline session guard missing.');
if(!serviceWorker.includes('rahi-elite-v17-shell-v16'))throw new Error('Offline shell cache version was not refreshed.');
for(const token of ['service_operations','travel_quotes','agency_documents','staff_tasks','staff_task_activity','crm_leads','crm_followups'])if(!source.includes(token)||!app.includes('CRM & Enquiries'))throw new Error('CRM offline data path missing: '+token);
for(const token of ['./modules/module-registry.js','./modules/shared-services.js','./modules/document-center.js','./modules/staff-tasks.js'])if(!serviceWorker.includes(token)||!app.includes(token))throw new Error('Modular offline asset is not linked and precached: '+token);
for(const token of ['پہلی بار لاگ اِن کرنے کے لیے انٹرنیٹ کنکشن ضروری ہے۔','Pending changes remain saved locally and have not been uploaded.'])if(!app.includes(token))throw new Error('Offline UI safeguard missing: '+token);
if(!app.includes('.keyboard-hint{display:none!important}'))throw new Error('Nonessential keyboard hint must remain hidden by default.');
if(!app.includes('id="offlineStatus" class="offline-status" role="status" aria-live="polite"></div>'))throw new Error('Offline status area must start empty and remain available for important alerts.');
for(const token of ["assignedTaskIds","Assigned staff may only update the status of their own tasks.","staff_tasks:'staff_tasks'","cacheCoverage:async(branchId,tables)","branch_cache:","const transferOr=ops.find","await api.setMeta('branch_cache:"])if(!source.includes(token))throw new Error('Offline cache coverage safeguard missing: '+token);
for(const token of ["Offline report unavailable: this device does not have a verified complete cache","Complete backup stopped: verified branch cache is missing","snapshot_source:navigator.onLine?'online-server-plus-local-cache':'verified-offline-local-cache'","pending_operations:pendingLocal","restore will NOT replay them","if(!window.jspdf?.jsPDF){","Then choose “Save as PDF” to create the voucher offline","async function printReports()","async function downloadReportCsv()","async function printSupplierStatement()","supplier_payment_statement","async function runAccountingReconciliation()","async function exportReconciliationCsv()","async function printReconciliation()"])if(!app.includes(token))throw new Error('Offline PDF/report/backup safeguard missing: '+token);
for(const token of ['Strict-Transport-Security:','X-Content-Type-Options: nosniff','X-Frame-Options: DENY','Referrer-Policy: strict-origin-when-cross-origin','frame-ancestors \'none\'','https://imnzvupmnjgfbqvmihdj.supabase.co','https://api.pwnedpasswords.com','/service-worker.js','Cache-Control: no-cache'])if(!headers.includes(token))throw new Error('HTTP security header missing: '+token);
console.log('Offline DB static safeguards, branch permissions, accounting RPC coverage, cache completeness, offline PDF fallback, reports, backups and HTTP security headers passed.');
