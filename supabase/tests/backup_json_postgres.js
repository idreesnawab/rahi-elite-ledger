const crypto = require('node:crypto');
const { spawnSync } = require('node:child_process');

const raw = process.env.RAHI_BACKUP_JSON;
if (!raw) {
  console.log('SKIP: RAHI_BACKUP_JSON repository secret is not configured; no backup data was tested.');
  process.exit(0);
}
const backup = JSON.parse(raw);
if (backup.app !== 'RAHI ELITE LEDGER' || backup.version !== 11 ||
    backup.schema_version !== 2 || backup.backup_type !== 'branch-data-v11') {
  throw new Error('Backup identity/schema metadata is not supported.');
}
if (!backup.branch_id || !backup.tables || typeof backup.tables !== 'object') {
  throw new Error('Backup branch_id or tables object is missing.');
}
const checksumInput = { ...backup };
delete checksumInput.integrity;
const actualChecksum = crypto.createHash('sha256')
  .update(JSON.stringify(checksumInput)).digest('hex');
if (actualChecksum !== backup.integrity?.checksum_sha256) {
  throw new Error('SHA-256 checksum mismatch.');
}
const expectedTables = [
  'currency_exchange_rates','customers','suppliers','bookings','umrah_groups','invoices',
  'umrah_cases','umrah_pilgrims','umrah_arrangements','tickets','visas','cashbook_transfers',
  'transactions','customer_payments','supplier_bills','supplier_payments','vouchers',
  'customer_refunds','branch_transfers'
];
const actualTables = Object.keys(backup.tables).sort();
if (JSON.stringify(actualTables) !== JSON.stringify(expectedTables.slice().sort())) {
  throw new Error('Backup table list does not match V11 schema.');
}
let total = 0;
const seen = new Set();
for (const [table, rows] of Object.entries(backup.tables)) {
  if (!Array.isArray(rows)) throw new Error('Table payload is not an array: ' + table);
  for (const row of rows) {
    if (!row || typeof row !== 'object' || !row.id) throw new Error('Missing record ID in ' + table);
    const key = table + ':' + row.id;
    if (seen.has(key)) throw new Error('Duplicate record ID in ' + table);
    seen.add(key);
    if (table !== 'branch_transfers' && row.branch_id !== backup.branch_id) {
      throw new Error('Branch mismatch in ' + table + ' record ' + row.id);
    }
    if (table === 'branch_transfers' &&
        row.from_branch_id !== backup.branch_id && row.to_branch_id !== backup.branch_id) {
      throw new Error('Unrelated branch transfer in backup.');
    }
    total++;
  }
}
if (backup.record_counts) {
  for (const [table, rows] of Object.entries(backup.tables)) {
    if (backup.record_counts[table] !== rows.length) throw new Error('Record count mismatch: ' + table);
  }
}
const sql = [
  'BEGIN;',
  'CREATE TEMP TABLE restore_expected (table_name text NOT NULL, record jsonb NOT NULL);'
];
// Branch rows are synthetic and exist only in this ephemeral PostgreSQL service.
const restoreActorId = crypto.randomUUID();
const branchIds = new Set([backup.branch_id]);
for (const row of backup.tables.branch_transfers || []) {
  if (row.from_branch_id) branchIds.add(row.from_branch_id);
  if (row.to_branch_id) branchIds.add(row.to_branch_id);
}
for (const id of branchIds) {
  const b64 = Buffer.from(JSON.stringify({ id, branch_name: 'Isolated backup restore test branch', is_active: true })).toString('base64');
  sql.push(`INSERT INTO public.branches(id,branch_name,is_active) SELECT x.id,x.branch_name,x.is_active FROM jsonb_populate_record(NULL::public.branches,convert_from(decode(${quote(b64)},'base64'),'UTF8')::jsonb) x;`);
}
const referencedUserIds = new Set([restoreActorId]);
for (const rows of Object.values(backup.tables)) {
  for (const row of rows) {
    for (const key of ['created_by','updated_by','requested_by','approved_by','completed_by','user_id']) {
      if (row[key]) referencedUserIds.add(row[key]);
    }
  }
}
for (const id of referencedUserIds) sql.push(`INSERT INTO auth.users(id) VALUES (${quote(id)}::uuid) ON CONFLICT DO NOTHING;`);
// Run the isolated restore as a synthetic owner so production branch-access triggers
// exercise their real owner path instead of failing due to an absent JWT/profile.
sql.push(`INSERT INTO public.profiles(id,full_name,role) VALUES (${quote(restoreActorId)}::uuid,'Isolated restore test owner','owner') ON CONFLICT (id) DO UPDATE SET role='owner';`);
sql.push(`SELECT set_config('request.jwt.claim.sub',${quote(restoreActorId)},true);`);
const restoreOrder = [
  'customers','suppliers','bookings','umrah_groups','invoices','umrah_cases',
  'umrah_pilgrims','umrah_arrangements','tickets','visas','cashbook_transfers',
  'branch_transfers','currency_exchange_rates','transactions','customer_payments',
  'supplier_bills','supplier_payments','vouchers','customer_refunds'
];
for (const table of restoreOrder) {
  for (const row of backup.tables[table] || []) {
    const b64 = Buffer.from(JSON.stringify(row)).toString('base64');
    sql.push(`INSERT INTO restore_expected(table_name,record) VALUES (${quote(table)},convert_from(decode(${quote(b64)},'base64'),'UTF8')::jsonb);`);
    sql.push(`INSERT INTO public.${table} SELECT (jsonb_populate_record(NULL::public.${table},convert_from(decode(${quote(b64)},'base64'),'UTF8')::jsonb)).*;`);
  }
}
sql.push(`
DO $restore_verify$
DECLARE r record; actual jsonb; n bigint;
BEGIN
  FOR r IN SELECT table_name,record FROM restore_expected LOOP
    EXECUTE format('SELECT to_jsonb(t) FROM public.%I t WHERE id = $1',r.table_name)
      INTO actual USING (r.record->>'id')::uuid;
    IF actual IS NULL OR NOT (actual @> r.record) THEN
      RAISE EXCEPTION 'Relational restore read-back mismatch in % record %',r.table_name,r.record->>'id';
    END IF;
  END LOOP;
  SELECT count(*) INTO n FROM restore_expected;
  IF n <> ${total} THEN RAISE EXCEPTION 'Expected restore row count mismatch: %',n; END IF;
END
$restore_verify$;
COMMIT;
SELECT table_name,count(*)::int AS restored_rows FROM restore_expected GROUP BY table_name ORDER BY table_name;
`);
const run = spawnSync('psql', [process.env.DATABASE_URL, '-X', '-v', 'ON_ERROR_STOP=1'], {
  input: sql.join('\n'), encoding: 'utf8'
});
if (run.status !== 0) {
  process.stderr.write(run.stderr || 'Relational PostgreSQL restore failed\n');
  process.exit(run.status || 1);
}
console.log(run.stdout);
console.log('PASS: verified V11 metadata and SHA-256; inserted ' + total + ' actual backup records into 19 typed relational tables with live-schema constraints; each record passed PostgreSQL read-back comparison.');
console.log('SCOPE: isolated PostgreSQL only; no production Supabase rows or schema were changed.');

function quote(value) { return "'" + String(value).replace(/'/g, "''") + "'"; }
