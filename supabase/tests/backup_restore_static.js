const fs = require('node:fs');
const assert = require('node:assert/strict');
const html = fs.readFileSync('index.html', 'utf8');
const migration = fs.readFileSync('supabase/migrations/20261225190000_v11_backup_history.sql', 'utf8');

assert.match(html, /schema_version:2/, 'new backups must use the integrity-aware schema');
assert.match(html, /backupSha256\(JSON\.stringify\(payload\)\)/, 'backup generation must calculate a SHA-256 checksum');
assert.match(html, /actual!==parsed\.integrity\.checksum_sha256/, 'restore must reject modified or damaged backups');
assert.match(html, /parsed\.branch_id!==activeBranchId/, 'restore must reject a backup from another branch');
assert.match(html, /row\.branch_id!==activeBranchId/, 'every restored row must belong to the selected branch');
assert.match(html, /file\.size>50\*1024\*1024/, 'restore must reject oversized files');
assert.match(html, /Existing records with matching IDs may be updated\. No database records will be deleted\./, 'restore must explicitly confirm non-destructive behavior');
assert.match(html, /\.upsert\(data\.map\(row=>\(\{\.\.\.row\}\)\),\{onConflict:'id'\}\)/, 'restore must upsert by original record ID');
assert.match(html, /loadBackupHistory\(\)/, 'backup history must be loaded in the UI');
assert.match(html, /db\.from\('backup_history'\)\.select/, 'backup history must come from persistent database metadata');
assert.match(html, /action_type:'backup'/, 'backup creation must be recorded in history');
assert.match(html, /action_type:'restore'/, 'restore completion must be recorded in history');
assert.match(html, /const names=\['customers','bookings','umrah_cases','tickets','visas'\]/, 'operational branch records must be included');
assert.match(html, /names\.push\('transactions','vouchers','suppliers','invoices','customer_payments','customer_refunds','supplier_bills','supplier_payments','cashbook_transfers'\)/, 'owner backup must include financial, voucher, refund and cashbook records');
assert.match(html, /Legacy V11 file • no checksum/, 'legacy V11 backups must remain restorable with an explicit warning');
assert.match(html, /Restore stopped before writing: permission missing/, 'restore must preflight role permissions');
assert.match(migration, /enable row level security/i, 'backup history table must have RLS enabled');
assert.match(migration, /public\.is_owner\(\)/, 'backup history must be owner-only');
assert.match(migration, /grant select, insert on public\.backup_history to authenticated/i, 'history should be append-only for authenticated clients');
assert.match(migration, /revoke all on public\.backup_history from anon, authenticated/i, 'history must not be publicly accessible');

console.log('Complete backup, checksum, branch validation, non-destructive restore and owner-only history checks passed.');
