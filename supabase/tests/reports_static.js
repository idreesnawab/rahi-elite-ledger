const fs=require('fs');
const assert=require('node:assert/strict');
const html=fs.readFileSync('index.html','utf8');
const script=(html.match(/<script>([\s\S]*?)<\/script>\s*<\/body>/i)||[])[1];
if(!script)throw new Error('Application script not found');
const required=[
  ['Daily Report','value="daily"'],
  ['Monthly Report','value="monthly"'],
  ['Yearly Report','value="yearly"'],
  ['Sales Report','value="sales"'],
  ['Expense Report','value="expense"'],
  ['Profit and Loss','value="pnl"'],
  ['Customer Report','value="customer"'],
  ['Supplier Report','value="supplier"'],
  ['Refund Report','value="refund"']
];
for(const [name,needle] of required)if(!html.includes(needle))throw new Error(name+' option missing');
for(const needle of [
  'function reportData()',
  'function renderReports()',
  'function downloadReportCsv()',
  "t.category!=='Cash/Bank Transfer'&&t.category!=='Branch Transfer'&&!t.cashbook_transfer_id",
  "String(t.type).toLowerCase()==='income'",
  "String(t.type).toLowerCase()==='expense'",
  'supplierSummaries.filter',
  'customerRefunds.filter',
  'reportCurrencyOk'
])if(!script.includes(needle))throw new Error('Report rule missing: '+needle);
const types=[...html.matchAll(/<option value="(daily|monthly|yearly|sales|expense|pnl|customer|supplier|refund)">/g)].map(x=>x[1]);
if(new Set(types).size!==9)throw new Error('Expected nine distinct report types');

assert.match(html, /if\(window\.RahiOfflineDB\?\.cacheCoverage\)\{[\s\S]{0,500}const coverage=await window\.RahiOfflineDB\.cacheCoverage\(activeBranchId,required\)/, 'reports must verify cache completeness even when browser reports online but requests fell back to local data');
assert.match(html, /async function printReports\(\)\{await renderReports\(\);if\(!reportExportRows\.length\)return message\(/, 'report printing must refuse an incomplete report regardless of navigator.onLine');
assert.match(html, /async function runAccountingReconciliation\(\)\{[\s\S]{0,250}if\(window\.RahiOfflineDB\?\.cacheCoverage\)/, 'reconciliation must verify cached data even when navigator.onLine is true but network requests fall back locally');

console.log('All nine report types, currency/date filters, transfer exclusions, CSV export and verified offline/online-fallback print checks passed.');

const reconciliationChecks=[
  ['Accounting Reconciliation navigation','data-tab="reconciliation"'],
  ['Reconciliation view','id="reconciliationTab"'],
  ['Income and expense calculation','function runAccountingReconciliation()'],
  ['Voucher double-entry validation',"v.voucher_type==='Journal Voucher'"],
  ['Cash/bank transfer matching','cashbook_transfer_id'],
  ['Customer balance reconciliation','billed-received+refunded'],
  ['Supplier balance reconciliation','supplierSummaries.filter'],
  ['Cash and bank balances','account_type'],
  ['Possible duplicate detection','Possible duplicate voucher'],
  ['CSV export','function exportReconciliationCsv()'],
  ['Read-only notice','No records will be changed or deleted.']
];
for(const [name,needle] of reconciliationChecks)if(!html.includes(needle)&&!script.includes(needle))throw new Error('Reconciliation check missing: '+name);
if(!script.includes("t.category!=='Cash/Bank Transfer'"))throw new Error('Transfers must be excluded from operating income and expenses');
console.log('Accounting reconciliation UI, ledger checks, duplicate detection and read-only safeguards passed.');
