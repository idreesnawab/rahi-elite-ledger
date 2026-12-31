const fs = require('node:fs');
const assert = require('node:assert/strict');
const html = fs.readFileSync('index.html', 'utf8');
const migration = fs.readFileSync('supabase/migrations/20261225190000_v11_backup_history.sql', 'utf8');
const transferMigration = fs.readFileSync('supabase/migrations/20261225191000_v11_branch_transfer_restore.sql', 'utf8');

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
assert.match(html, /const names=\['customers','bookings','umrah_groups','umrah_cases','umrah_pilgrims','umrah_arrangements','tickets','visas'\]/, 'Umrah groups, cases, pilgrims and arrangements must be included in backups');
assert.match(html, /const optionalTables=\['currency_exchange_rates','umrah_groups','umrah_pilgrims','umrah_arrangements','staff_tasks','staff_task_activity','service_operations','travel_quotes','agency_documents','crm_leads','crm_followups'\]/, 'Phase C–F operational tables must remain optional for legacy backup compatibility');
assert.match(html, /const baseTables=\['customers','bookings','umrah_cases','tickets','visas'\]/, 'legacy V11 base tables remain required');
assert.match(html, /names\.push\('staff_tasks','transactions','vouchers','suppliers','invoices','customer_payments','customer_refunds','supplier_bills','supplier_payments','cashbook_transfers'\)/, 'owner backup must include financial, voucher, refund and cashbook records');
assert.match(html, /v11ClientCan\('currency_rates','view'\)\)names\.push\('currency_exchange_rates'\)/, 'backup must include exchange rates only when the user has currency-rate view permission');
assert.match(html, /if\(v11Role==='owner'\)names\.push\('staff_task_activity','branch_transfers'\)/, 'owner backup must include inter-branch transfer records');
assert.match(html, /name==='branch_transfers'\?db\.from\(name\)\.select\('\*'\)\.or\(/, 'branch transfers must be selected by either side of the active branch');
assert.match(html, /row\.from_branch_id!==activeBranchId&&row\.to_branch_id!==activeBranchId/, 'restore must reject inter-branch transfers unrelated to the active branch');
assert.match(html, /db\.rpc\('restore_v11_branch_transfer_record'/, 'branch transfer restore must use the owner-checked RPC');
assert.match(transferMigration, /restore_v11_branch_transfer_record/, 'branch transfer restore RPC migration must be present');
assert.match(html, /Legacy V11 file • no checksum/, 'legacy V11 backups must remain restorable with an explicit warning');
assert.match(html, /Restore stopped before writing: permission missing/, 'restore must preflight role permissions');
assert.match(migration, /enable row level security/i, 'backup history table must have RLS enabled');
assert.match(migration, /public\.is_owner\(\)/, 'backup history must be owner-only');
assert.match(migration, /grant select, insert on public\.backup_history to authenticated/i, 'history should be append-only for authenticated clients');
assert.match(migration, /revoke all on public\.backup_history from anon, authenticated/i, 'history must not be publicly accessible');
assert.match(transferMigration, /public\.is_owner\(\)/, 'branch transfer restore must require the owner');
assert.match(transferMigration, /revoke all on function public\.restore_v11_branch_transfer_record\(jsonb,uuid\) from public,anon/i, 'branch transfer restore must not be executable by anon or PUBLIC');


assert.match(html, /cacheCoverage\(activeBranchId,names\)/, 'backup must verify cache completeness even when navigator.onLine is true but fetch falls back to IndexedDB');
assert.match(html, /const allPending=window\.RahiOfflineDB\?await window\.RahiOfflineDB\.pending\(\):\[\]/, 'backup must inspect queued offline operations');
assert.match(html, /m\.branch_id===activeBranchId\|\|Array\.isArray\(m\.branch_ids\)&&m\.branch_ids\.length===1&&m\.branch_ids\[0\]===activeBranchId/, 'single-branch backup must exclude unrelated and cross-branch pending operations');
assert.match(html, /Cross-branch queued operations are intentionally excluded from this single-branch backup/, 'backup must disclose when cross-branch queued operations are omitted from the branch snapshot');
assert.match(html, /Complete backup stopped: verified branch cache is missing/, 'incomplete local fallback must never be exported as a complete backup');
assert.match(html, /else if\(navigator\.onLine===false\)throw new Error\('Offline backup stopped: local cache verification is unavailable/, 'offline backup must fail closed when cache verification is unavailable');

console.log('Complete backup, checksum, branch validation, non-destructive restore, branch-scoped outbox export and cache completeness checks passed.');
