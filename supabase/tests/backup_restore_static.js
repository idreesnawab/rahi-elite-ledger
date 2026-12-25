const fs = require('node:fs');
const assert = require('node:assert/strict');
const html = fs.readFileSync('index.html', 'utf8');

assert.match(html, /const required=\[\.\.\.baseTables,\.\.\.\(v11Role==='staff'\?\[\]:financeTables\.filter\(k=>k!=='vouchers'\)\)\]/,
  'legacy V11 backups may omit the newer voucher table');
assert.match(html, /v11Role==='staff'&&\(\(parsed\.tables\.customer_refunds\|\|\[\]\)\.length\|\|\(parsed\.tables\.cashbook_transfers\|\|\[\]\)\.length\|\|financeTables\.some/,
  'staff restore must reject financial data');
assert.match(html, /if\(v11Role!=='staff'\)names\.push\('transactions','vouchers','suppliers'/,
  'owner backup export must include voucher records');
assert.match(html, /const financeTables=\['transactions','vouchers','suppliers','invoices','customer_payments','supplier_bills','supplier_payments'\]/,
  'financial restore requirements must include vouchers');
assert.match(html, /row\.branch_id!==activeBranchId/,
  'restore must reject rows belonging to a different branch');
assert.match(html, /const order=v11Role==='staff'\?\['customers','bookings','umrah_cases','tickets','visas'\]/,
  'staff restore must only write operational tables');
assert.match(html, /if\(v11Role!=='staff'\)for\(const refund of \(tables\.customer_refunds\|\|\[\]\)\)/,
  'only non-staff roles may restore refund records');
assert.match(html, /function backupTables\(\)\{return \{customers,transactions,vouchers,/,
  'voucher records must be present in the backup snapshot');
assert.match(html, /cashbook_transfers:cashbookTransfers/,
  'cashbook transfer records must be included in the backup snapshot');
assert.match(html, /names\.push\('transactions','vouchers','suppliers','invoices','customer_payments','customer_refunds','supplier_bills','supplier_payments','cashbook_transfers'\)/,
  'owner backup export must include cashbook transfer rows');
assert.match(html, /parsed\.tables\.cashbook_transfers!==undefined&&!Array\.isArray\(parsed\.tables\.cashbook_transfers\)/,
  'restore must validate the optional cashbook transfer section');

assert.match(html, /db\.rpc\('restore_v11_voucher_record'/, 'voucher backups must restore through a permission-checked RPC');
assert.match(html, /const order=v11Role==='staff'\?\['customers','bookings','umrah_cases','tickets','visas'\]:\['customers','suppliers','bookings','invoices','umrah_cases','tickets','visas','cashbook_transfers','transactions','customer_payments'/, 'voucher rows must not bypass the secure restore RPC through direct upsert');

console.log('Backup restore role, voucher/cashbook inclusion and branch-isolation checks passed.');
