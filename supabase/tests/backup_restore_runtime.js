const fs = require('node:fs');
const vm = require('node:vm');
const assert = require('node:assert/strict');

const html = fs.readFileSync('index.html', 'utf8');

function extractFunction(source, signature) {
  const start = source.indexOf(signature);
  assert.notEqual(start, -1, 'Application function not found: ' + signature);
  const open = source.indexOf('{', start);
  let depth = 0;
  let quote = null;
  let escaped = false;
  for (let i = open; i < source.length; i++) {
    const ch = source[i];
    if (quote) {
      if (escaped) escaped = false;
      else if (ch === '\\') escaped = true;
      else if (ch === quote) quote = null;
      continue;
    }
    if (ch === '"' || ch === "'" || ch === '\`') { quote = ch; continue; }
    if (ch === '{') depth++;
    if (ch === '}' && --depth === 0) return source.slice(start, i + 1);
  }
  throw new Error('Unclosed function body: ' + signature);
}

const restoreSource = extractFunction(html, 'async function restoreBackup()');
const downloadSource = extractFunction(html, 'async function downloadBackup()');

function makePayload(role = 'owner') {
  const names = role === 'staff'
    ? ['customers', 'bookings', 'umrah_groups', 'umrah_cases', 'umrah_pilgrims', 'umrah_arrangements', 'tickets', 'visas', 'travel_quotes', 'agency_documents', 'service_operations', 'crm_leads', 'crm_followups']
    : ['currency_exchange_rates', 'customers', 'suppliers', 'bookings', 'umrah_groups', 'invoices',
       'umrah_cases', 'umrah_pilgrims', 'umrah_arrangements', 'tickets', 'visas', 'travel_quotes', 'agency_documents', 'service_operations', 'crm_leads', 'crm_followups', 'cashbook_transfers',
       'transactions', 'customer_payments', 'supplier_bills', 'supplier_payments', 'staff_tasks',
       'vouchers', 'customer_refunds', 'staff_task_activity', 'branch_transfers'];
  const tables = Object.fromEntries(names.map(name => [name, [{ id: 'fixture-' + name }]]));
  return { branch_id: 'branch-A', branch_name: 'CI branch', tables, integrity: { checksum_sha256: 'fixture-checksum' } };
}

async function runRestore({ role = 'owner', failAt = null, denyModule = null, payload = makePayload(role) } = {}) {
  const calls = [];
  const messages = [];
  const history = [];
  let refreshed = 0;
  const sandbox = {
    restorePayload: payload,
    v11Role: role,
    activeBranchId: 'branch-A',
    v11User: { id: 'test-owner' },
    confirm: () => true,
    $: () => ({ disabled: false }),
    message: value => messages.push(value),
    refreshAll: async () => { refreshed++; },
    recordBackupHistory: async entry => { history.push(entry); return { error: null }; },
    loadBackupHistory: async () => {},
    v11ClientCan: (module, action) => !(denyModule === module && (action === 'add' || action === 'edit')),
    db: {
      from(table) {
        return {
          async upsert(rows, options) {
            calls.push({ kind: 'upsert', table, rows, options });
            return { error: failAt === table ? { message: 'injected failure' } : null };
          }
        };
      },
      async rpc(name, args) {
        calls.push({ kind: 'rpc', name, args });
        const table = name === 'restore_v11_branch_transfer_record' ? 'branch_transfers'
          : name === 'restore_v11_voucher_record' ? 'vouchers' : 'customer_refunds';
        return { error: failAt === table ? { message: 'injected failure' } : null };
      }
    }
  };
  vm.runInNewContext(restoreSource, sandbox, { timeout: 1000 });
  await vm.runInNewContext('restoreBackup()', sandbox, { timeout: 5000 });
  return { calls, messages, history, refreshed };
}


async function runRestoreThenBackupComparison() {
  const original = makePayload('owner');
  original.app = 'RAHI ELITE LEDGER';
  original.version = 11;
  original.schema_version = 2;
  original.backup_type = 'branch-data-v11';
  original.created_at = '2026-12-26T00:00:00.000Z';
  original.record_counts = Object.fromEntries(Object.entries(original.tables).map(([name, rows]) => [name, rows.length]));
  const store = {};
  const rpcCalls = [];
  const messages = [];
  let downloaded = null;
  const queryResult = (table) => ({
    select() { return this; },
    eq() { return this; },
    or() { return this; },
    then(resolve, reject) { return Promise.resolve({ data: store[table] || [], error: null }).then(resolve, reject); }
  });
  const sandbox = {
    restorePayload: original,
    v11Role: 'owner',
    activeBranchId: 'branch-A',
    v11User: { id: 'test-owner' },
    v11Branches: [{ id: 'branch-A', branch_name: 'CI branch' }],
    navigator: { onLine: true },
    confirm: () => true,
    message: value => messages.push(value),
    refreshAll: async () => {},
    recordBackupHistory: async () => ({ error: null }),
    loadBackupHistory: async () => {},
    v11ClientCan: () => true,
    backupSha256: async value => require('node:crypto').createHash('sha256').update(value).digest('hex'),
    window: { crypto: require('node:crypto').webcrypto },
    TextEncoder,
    Blob: class CapturedBlob {
      constructor(parts, options) { this.content = parts.join(''); this.type = options?.type; this.size = Buffer.byteLength(this.content); downloaded = this; }
      async text() { return this.content; }
    },
    URL: { createObjectURL: blob => { downloaded = blob; return 'blob:test'; }, revokeObjectURL: () => {} },
    setTimeout: () => 0,
    document: {
      createElement: () => ({ click() {}, remove() {}, href: '', download: '' }),
      body: { appendChild() {} }
    },
    $: id => ({ disabled: false, textContent: '' }),
    db: {
      from(table) {
        return {
          upsert(rows) {
            store[table] = [...(store[table] || [])];
            for (const row of rows) {
              const index = store[table].findIndex(existing => existing.id === row.id);
              if (index < 0) store[table].push({ ...row }); else store[table][index] = { ...row };
            }
            return Promise.resolve({ error: null });
          },
          insert() { return Promise.resolve({ error: null }); },
          ...queryResult(table)
        };
      },
      async rpc(name, args) {
        rpcCalls.push(name);
        const table = name === 'restore_v11_branch_transfer_record' ? 'branch_transfers'
          : name === 'restore_v11_voucher_record' ? 'vouchers' : 'customer_refunds';
        const row = args.p_record || args.p_record;
        store[table] = [...(store[table] || [])];
        const index = store[table].findIndex(existing => existing.id === row.id);
        if (index < 0) store[table].push({ ...row }); else store[table][index] = { ...row };
        return { error: null };
      }
    }
  };
  vm.runInNewContext(restoreSource, sandbox, { timeout: 1000 });
  vm.runInNewContext(downloadSource, sandbox, { timeout: 1000 });
  await vm.runInNewContext('restoreBackup()', sandbox, { timeout: 5000 });
  assert.match(messages.at(-1), /Safe restore completed/);
  await vm.runInNewContext('downloadBackup()', sandbox, { timeout: 5000 });
  assert.ok(downloaded, 'a fresh backup JSON must be generated after restore');
  const exported = JSON.parse(await downloaded.text());
  assert.equal(exported.app, original.app);
  assert.equal(exported.version, original.version);
  assert.equal(exported.schema_version, original.schema_version);
  assert.equal(exported.backup_type, original.backup_type);
  assert.equal(exported.branch_id, original.branch_id);
  assert.deepEqual(Object.keys(exported.tables).sort(), Object.keys(original.tables).sort());
  for (const table of Object.keys(original.tables)) {
    assert.deepEqual(JSON.parse(JSON.stringify(exported.tables[table])), JSON.parse(JSON.stringify(original.tables[table])),
      'restored and re-exported records must match for table ' + table);
    assert.equal(exported.record_counts[table], original.tables[table].length,
      'record count must match for table ' + table);
  }
  const checksumInput = { ...exported };
  delete checksumInput.integrity;
  const checksum = require('node:crypto').createHash('sha256')
    .update(JSON.stringify(checksumInput)).digest('hex');
  assert.equal(exported.integrity.checksum_sha256, checksum, 're-exported backup checksum must validate');
  return { tableCount: Object.keys(exported.tables).length,
    recordCount: Object.values(exported.record_counts).reduce((sum, count) => sum + count, 0),
    rpcCalls };
}


async function runInterruptedRestoreRecovery() {
  const payload = makePayload('owner');
  const store = {};
  const calls = [];
  const messages = [];
  const history = [];
  let failTable = 'bookings';
  const sandbox = {
    restorePayload: payload,
    v11Role: 'owner',
    activeBranchId: 'branch-A',
    v11User: { id: 'recovery-test-owner' },
    confirm: () => true,
    $: () => ({ disabled: false }),
    message: value => messages.push(value),
    refreshAll: async () => {},
    recordBackupHistory: async entry => { history.push(entry); return { error: null }; },
    loadBackupHistory: async () => {},
    v11ClientCan: () => true,
    db: {
      from(table) {
        return {
          async upsert(rows) {
            calls.push({ kind: 'upsert', table });
            if (failTable === table) return { error: { message: 'simulated interruption' } };
            store[table] = [...(store[table] || [])];
            for (const row of rows) {
              const index = store[table].findIndex(existing => existing.id === row.id);
              if (index < 0) store[table].push({ ...row });
              else store[table][index] = { ...row };
            }
            return { error: null };
          }
        };
      },
      async rpc(name, args) {
        const table = name === 'restore_v11_branch_transfer_record' ? 'branch_transfers'
          : name === 'restore_v11_voucher_record' ? 'vouchers' : 'customer_refunds';
        calls.push({ kind: 'rpc', table });
        if (failTable === table) return { error: { message: 'simulated interruption' } };
        const row = args.p_record;
        store[table] = [...(store[table] || [])];
        const index = store[table].findIndex(existing => existing.id === row.id);
        if (index < 0) store[table].push({ ...row });
        else store[table][index] = { ...row };
        return { error: null };
      }
    }
  };
  vm.runInNewContext(restoreSource, sandbox, { timeout: 1000 });

  await vm.runInNewContext('restoreBackup()', sandbox, { timeout: 5000 });
  assert.equal(history.at(-1).status, 'partial', 'interrupted restore must be recorded as partial');
  assert.match(messages.at(-1), /stopped at the first error/, 'interrupted restore must report its stop');
  assert.deepEqual(Object.keys(store).sort(), ['branch_transfers', 'currency_exchange_rates', 'customers', 'suppliers'].sort(),
    'only completed tables before the injected failure should have been written');

  const firstPassRows = Object.values(store).reduce((sum, rows) => sum + rows.length, 0);
  assert.equal(firstPassRows, 4, 'partial restore must retain successful branch-transfer and table writes for safe retry');

  failTable = null;
  await vm.runInNewContext('restoreBackup()', sandbox, { timeout: 5000 });
  assert.equal(history.at(-1).status, 'completed', 'retry must be recorded as completed');
  assert.match(messages.at(-1), /Safe restore completed/, 'retry must complete successfully');

  const expectedTables = Object.keys(payload.tables).filter(table => payload.tables[table].length > 0).sort();
  assert.deepEqual(Object.keys(store).filter(table => store[table].length).sort(), expectedTables,
    'retry must recover every non-empty backup table');
  for (const table of expectedTables) {
    assert.deepEqual(JSON.parse(JSON.stringify(store[table])), JSON.parse(JSON.stringify(payload.tables[table])),
      'recovery must produce exact records without duplicates in ' + table);
    assert.equal(new Set(store[table].map(row => row.id)).size, store[table].length,
      'recovery must not duplicate record IDs in ' + table);
  }
  assert.equal(history.length, 2, 'partial attempt and successful recovery must both be recorded');
  return { firstPassRows, recoveredTables: expectedTables.length,
    recoveredRows: expectedTables.reduce((sum, table) => sum + store[table].length, 0) };
}


async function runOfflineBackupChecks(cacheComplete = true) {
  const html = fs.readFileSync('index.html', 'utf8');
  const downloadSource = extractFunction(html, 'async function downloadBackup()');
  let downloaded = null;
  const messages = [];
  let coverageTables = [];
  const pending = [
    { mutation_id: 'branch-A-change', branch_id: 'branch-A', payload: { id: 'a' } },
    { mutation_id: 'branch-B-change', branch_id: 'branch-B', payload: { id: 'b' } },
    { mutation_id: 'cross-branch-change', branch_ids: ['branch-A', 'branch-B'], payload: { id: 'cross' } }
  ];
  const sandbox = {
    activeBranchId: 'branch-A', v11Role: 'owner', v11User: { id: 'owner-A' },
    v11Branches: [{ id: 'branch-A', branch_name: 'Branch A' }],
    navigator: { onLine: false },
    window: { RahiOfflineDB: {
      async cacheCoverage(branchId, tables) {
        coverageTables = tables;
        return { complete: cacheComplete, tables: tables.map(table => ({ table, complete: cacheComplete })) };
      },
      async pending() { return pending; }
    } },
    v11ClientCan: () => true,
    backupSha256: async () => 'offline-checksum',
    recordBackupHistory: async () => ({ error: null }),
    loadBackupHistory: async () => {},
    message: value => messages.push(value),
    $: () => ({ disabled: false, textContent: '' }),
    db: { from(table) {
      return {
        select() { return this; }, eq() { return this; }, or() { return this; },
        then(resolve, reject) { return Promise.resolve({ data: [], error: null }).then(resolve, reject); }
      };
    } },
    Blob: class CapturedBlob {
      constructor(parts, options) { this.content = parts.join(''); this.type = options?.type; this.size = Buffer.byteLength(this.content); downloaded = this; }
      async text() { return this.content; }
    },
    URL: { createObjectURL: () => 'blob:offline-test', revokeObjectURL: () => {} },
    setTimeout: () => 0,
    document: { createElement: () => ({ click() {}, remove() {}, href: '', download: '' }), body: { appendChild() {} } }
  };
  vm.runInNewContext(downloadSource, sandbox, { timeout: 1000 });
  await vm.runInNewContext('downloadBackup()', sandbox, { timeout: 5000 });
  if (cacheComplete) {
    assert.ok(downloaded, 'verified offline cache must produce a backup JSON');
    const payload = JSON.parse(await downloaded.text());
    assert.equal(payload.snapshot_source, 'verified-offline-local-cache');
    assert.equal(payload.pending_local_changes, 1, 'only the active branch queue should be included');
    assert.deepEqual(payload.pending_operations.map(x => x.mutation_id), ['branch-A-change']);
    assert.match(payload.pending_sync_notice, /Cross-branch queued operations are intentionally excluded/);
    assert.ok(coverageTables.length > 0);
  } else {
    assert.equal(downloaded, null, 'incomplete cache must not produce a backup file');
    assert.match(messages.at(-1), /Complete backup stopped: verified branch cache is missing/);
  }
}

(async () => {
  await runOfflineBackupChecks(true);
  await runOfflineBackupChecks(false);
  console.log('Offline backup runtime checks passed: complete local snapshot, branch-isolated outbox, cross-branch exclusion and incomplete-cache refusal.');
  const recovery = await runInterruptedRestoreRecovery();
  assert.equal(recovery.recoveredTables, 26);
  assert.equal(recovery.recoveredRows, 26);
  console.log('Interrupted restore recovery passed: '+recovery.firstPassRows+' partial writes safely retried; '+recovery.recoveredRows+' records recovered across '+recovery.recoveredTables+' tables without duplicate IDs.');
  const roundtrip = await runRestoreThenBackupComparison();
  assert.equal(roundtrip.tableCount, 26);
  assert.equal(roundtrip.recordCount, 26);
  console.log('Restore → fresh backup → table-by-table comparison passed for '+roundtrip.recordCount+' fixture records across '+roundtrip.tableCount+' tables.');
  const complete = await runRestore();
  const expectedUpserts = ['currency_exchange_rates','customers','suppliers','bookings','umrah_groups','invoices',
    'umrah_cases','umrah_pilgrims','umrah_arrangements','tickets','visas','travel_quotes','agency_documents','service_operations','crm_leads','crm_followups','cashbook_transfers',
    'transactions','customer_payments','supplier_bills','supplier_payments','staff_tasks','staff_task_activity'];
  assert.deepEqual(complete.calls.filter(x => x.kind === 'upsert').map(x => x.table), expectedUpserts);
  assert.deepEqual(complete.calls.filter(x => x.kind === 'rpc').map(x => x.name), [
    'restore_v11_branch_transfer_record','restore_v11_voucher_record','restore_customer_refund_record'
  ]);
  assert.equal(complete.history[0].status, 'completed');
  assert.match(complete.messages.at(-1), /Safe restore completed/);
  assert.equal(complete.refreshed, 1);
  assert.equal(complete.calls.some(x => x.kind === 'delete'), false);

  const tableFailure = await runRestore({ failAt: 'suppliers' });
  assert.deepEqual(tableFailure.calls.filter(x => x.kind === 'upsert').map(x => x.table),
    ['currency_exchange_rates','customers','suppliers']);
  assert.equal(tableFailure.calls.some(x => x.kind === 'rpc' && x.name !== 'restore_v11_branch_transfer_record'), false);
  assert.equal(tableFailure.history[0].status, 'partial');
  assert.match(tableFailure.messages.at(-1), /stopped at the first error/);

  const transferFailure = await runRestore({ failAt: 'branch_transfers' });
  assert.equal(transferFailure.calls.length, 1);
  assert.equal(transferFailure.calls[0].name, 'restore_v11_branch_transfer_record');

  const voucherFailure = await runRestore({ failAt: 'vouchers' });
  assert.equal(voucherFailure.calls.at(-1).name, 'restore_v11_voucher_record');
  assert.equal(voucherFailure.calls.some(x => x.name === 'restore_customer_refund_record'), false);

  const permissionFailure = await runRestore({ role: 'manager', denyModule: 'currency_rates' });
  assert.equal(permissionFailure.calls.length, 0);
  assert.equal(permissionFailure.history.length, 0);
  assert.match(permissionFailure.messages[0], /permission missing/);

  const staff = await runRestore({ role: 'staff', payload: makePayload('staff') });
  assert.deepEqual(staff.calls.filter(x => x.kind === 'upsert').map(x => x.table),
    ['customers','bookings','umrah_groups','umrah_cases','umrah_pilgrims','umrah_arrangements','tickets','visas','travel_quotes','agency_documents','service_operations','crm_leads','crm_followups']);
  assert.equal(staff.calls.some(x => x.kind === 'rpc'), false);

  console.log('Backup restore runtime roundtrip checks passed: owner full restore, first-error stops, permission preflight, no-delete behavior, and staff scope.');
})().catch(error => { console.error(error); process.exitCode = 1; });
