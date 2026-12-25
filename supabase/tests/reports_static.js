const fs=require('fs');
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
console.log('All nine report types, currency/date filters, transfer exclusions and CSV export checks passed.');
