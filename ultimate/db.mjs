import Database from 'better-sqlite3';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { randomUUID } from 'node:crypto';

const here = path.dirname(fileURLToPath(import.meta.url));
const dataDir = process.env.DATA_DIR || path.join(here, 'data');
fs.mkdirSync(dataDir, { recursive: true });
const dbPath = process.env.DATABASE_PATH || path.join(dataDir, 'ultimate.sqlite');
export const db = new Database(dbPath);
db.pragma('journal_mode = WAL');
db.pragma('foreign_keys = ON');
db.pragma('busy_timeout = 5000');
const schema = fs.readFileSync(path.join(here, 'schema.sql'), 'utf8');
db.exec(schema);

export function audit({ actorUserId = null, eventType, targetType = null, targetId = null, branchId = null, ipHash = null, details = {} }) {
  db.prepare(`INSERT INTO audit_logs
    (id, actor_user_id, event_type, target_type, target_id, branch_id, ip_hash, details_json)
    VALUES (?, ?, ?, ?, ?, ?, ?, ?)`)
    .run(randomUUID(), actorUserId, eventType, targetType, targetId, branchId, ipHash, JSON.stringify(details));
}

export function seedDefaultPermissions() {
  const permissions = [
    'dashboard.read','customers.read','customers.write','bookings.read','bookings.write',
    'finance.read','finance.write','reports.read','staff.read','staff.manage',
    'branches.read','branches.manage','settings.manage','audit.read'
  ];
  const defaults = {
    owner: permissions,
    manager: ['dashboard.read','customers.read','customers.write','bookings.read','bookings.write','finance.read','reports.read','staff.read'],
    accountant: ['dashboard.read','customers.read','bookings.read','finance.read','finance.write','reports.read'],
    agent: ['dashboard.read','customers.read','customers.write','bookings.read','bookings.write'],
    staff: ['dashboard.read','customers.read','bookings.read']
  };
  const put = db.prepare('INSERT OR IGNORE INTO role_permissions(role,permission,allowed) VALUES (?,?,?)');
  const tx = db.transaction(() => {
    for (const role of Object.keys(defaults)) for (const permission of permissions) put.run(role, permission, defaults[role].includes(permission) ? 1 : 0);
  });
  tx();
}
seedDefaultPermissions();
