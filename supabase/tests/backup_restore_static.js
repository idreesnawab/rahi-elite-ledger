const fs = require('node:fs');
const assert = require('node:assert/strict');

const html = fs.readFileSync('index.html', 'utf8');

assert.match(html, /const required=\[\.\.\.baseTables,\.\.\.\(v11Role==='staff'\?\[\]:financeTables\)\]/,
  'backup restore must require tables appropriate to the signed-in role');
assert.match(html, /v11Role==='staff'&&\(\(parsed\.tables\.customer_refunds\|\|\[\]\)\.length\|\|financeTables\.some/,
  'staff restore must reject financial data');
assert.match(html, /if\(v11Role!=='staff'\)names\.push\('transactions','suppliers','invoices','customer_payments','customer_refunds','supplier_bills','supplier_payments'\)/,
  'owner backup export must include customer refund records');
assert.match(html, /const financeTables=\['transactions','vouchers','suppliers','invoices','customer_payments','supplier_bills','supplier_payments'\]/,
  'financial restore requirements must remain explicitly defined');
assert.match(html, /row\.branch_id!==activeBranchId/,
  'restore must reject rows belonging to a different branch');
assert.match(html, /const order=v11Role==='staff'\?\['customers','bookings','umrah_cases','tickets','visas'\]/,
  'staff restore must only write operational tables');
assert.match(html, /if\(v11Role!=='staff'\)for\(const refund of \(tables\.customer_refunds\|\|\[\]\)\)/,
  'only non-staff roles may restore refund records');

assert.match(html, /'transactions','vouchers','customer_payments'/, 'voucher records must be included in financial backup and restore');

console.log('Backup restore role and branch-isolation checks passed.');
