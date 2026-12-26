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
  'CREATE TABLE restore_stage (table_name text NOT NULL, record_id uuid NOT NULL, branch_id uuid, record jsonb NOT NULL, PRIMARY KEY(table_name, record_id));'
];
for (const [table, rows] of Object.entries(backup.tables)) {
  for (const row of rows) {
    const b64 = Buffer.from(JSON.stringify(row)).toString('base64');
    const branch = row.branch_id || null;
    sql.push(`INSERT INTO restore_stage(table_name,record_id,branch_id,record) VALUES (${quote(table)}, ${quote(row.id)}::uuid, ${branch ? quote(branch) + '::uuid' : 'NULL'}, convert_from(decode(${quote(b64)},'base64'),'UTF8')::jsonb);`);
  }
}
sql.push('DO $$ DECLARE n bigint; BEGIN SELECT count(*) INTO n FROM restore_stage; IF n <> ' + total + ' THEN RAISE EXCEPTION \'restored row count mismatch: %\', n; END IF; END $$;');
sql.push('SELECT table_name, count(*)::int AS restored_rows FROM restore_stage GROUP BY table_name ORDER BY table_name;');
const run = spawnSync('psql', [process.env.DATABASE_URL, '-X', '-v', 'ON_ERROR_STOP=1'], {
  input: sql.join('\n'), encoding: 'utf8'
});
if (run.status !== 0) {
  process.stderr.write(run.stderr || 'psql restore failed\n');
  process.exit(run.status || 1);
}
const verifySql = 'SELECT table_name || \'|\' || record_id::text || \'|\' || record::text FROM restore_stage ORDER BY table_name,record_id;';
const verify = spawnSync('psql', [process.env.DATABASE_URL, '-X', '-A', '-t', '-v', 'ON_ERROR_STOP=1', '-c', verifySql], { encoding: 'utf8' });
if (verify.status !== 0) throw new Error(verify.stderr || 'PostgreSQL read-back failed.');
const rows = verify.stdout.trim() ? verify.stdout.trim().split('\n') : [];
if (rows.length !== total) throw new Error('PostgreSQL read-back count differs from source.');
console.log('PASS: verified V11 metadata and SHA-256; restored ' + total + ' actual backup records from ' + actualTables.length + ' tables into isolated PostgreSQL JSONB staging; read-back count matches.');
console.log('SCOPE: this is a real PostgreSQL staging restore/read-back, not a restore into the full application schema or production Supabase.');
function quote(value) { return "'" + String(value).replace(/'/g, "''") + "'"; }
