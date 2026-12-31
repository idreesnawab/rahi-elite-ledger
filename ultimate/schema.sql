PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS schema_migrations (
  version TEXT PRIMARY KEY,
  applied_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE IF NOT EXISTS branches (
  id TEXT PRIMARY KEY,
  code TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL,
  is_main INTEGER NOT NULL DEFAULT 0 CHECK (is_main IN (0,1)),
  is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0,1)),
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  updated_at TEXT NOT NULL DEFAULT (datetime('now')),
  deleted_at TEXT
);

CREATE TABLE IF NOT EXISTS users (
  id TEXT PRIMARY KEY,
  full_name TEXT NOT NULL,
  email TEXT NOT NULL COLLATE NOCASE UNIQUE,
  password_hash TEXT NOT NULL,
  role TEXT NOT NULL CHECK (role IN ('owner','manager','accountant','agent','staff')),
  branch_id TEXT REFERENCES branches(id),
  is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0,1)),
  must_change_password INTEGER NOT NULL DEFAULT 0 CHECK (must_change_password IN (0,1)),
  last_login_at TEXT,
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  updated_at TEXT NOT NULL DEFAULT (datetime('now')),
  deleted_at TEXT
);
CREATE INDEX IF NOT EXISTS idx_users_branch_role ON users(branch_id, role);

CREATE TABLE IF NOT EXISTS role_permissions (
  role TEXT NOT NULL CHECK (role IN ('owner','manager','accountant','agent','staff')),
  permission TEXT NOT NULL,
  allowed INTEGER NOT NULL DEFAULT 0 CHECK (allowed IN (0,1)),
  updated_at TEXT NOT NULL DEFAULT (datetime('now')),
  PRIMARY KEY (role, permission)
);

CREATE TABLE IF NOT EXISTS audit_logs (
  id TEXT PRIMARY KEY,
  actor_user_id TEXT REFERENCES users(id),
  event_type TEXT NOT NULL,
  target_type TEXT,
  target_id TEXT,
  branch_id TEXT REFERENCES branches(id),
  ip_hash TEXT,
  details_json TEXT NOT NULL DEFAULT '{}',
  created_at TEXT NOT NULL DEFAULT (datetime('now'))
);
CREATE INDEX IF NOT EXISTS idx_audit_created ON audit_logs(created_at);
CREATE INDEX IF NOT EXISTS idx_audit_actor ON audit_logs(actor_user_id, created_at);

CREATE TABLE IF NOT EXISTS app_settings (
  key TEXT PRIMARY KEY,
  value_json TEXT NOT NULL,
  updated_by TEXT REFERENCES users(id),
  updated_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE IF NOT EXISTS sessions (
  sid TEXT PRIMARY KEY,
  sess TEXT NOT NULL,
  expired INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_sessions_expire ON sessions(expired);

INSERT OR IGNORE INTO schema_migrations(version) VALUES ('0001_foundation');

CREATE TABLE IF NOT EXISTS travel_cases (
  id TEXT PRIMARY KEY,
  branch_id TEXT NOT NULL REFERENCES branches(id),
  service_type TEXT NOT NULL CHECK (service_type IN ('umrah','hajj','visa','ticket','hotel','transport','tour')),
  customer_name TEXT NOT NULL,
  customer_phone TEXT NOT NULL DEFAULT '',
  reference_no TEXT NOT NULL DEFAULT '',
  provider_name TEXT NOT NULL DEFAULT '',
  origin TEXT NOT NULL DEFAULT '',
  destination TEXT NOT NULL DEFAULT '',
  start_date TEXT,
  end_date TEXT,
  passenger_count INTEGER NOT NULL DEFAULT 1 CHECK (passenger_count BETWEEN 1 AND 500),
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','processing','confirmed','completed','cancelled','on_hold')),
  details TEXT NOT NULL DEFAULT '',
  internal_notes TEXT NOT NULL DEFAULT '',
  created_by TEXT REFERENCES users(id),
  updated_by TEXT REFERENCES users(id),
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  updated_at TEXT NOT NULL DEFAULT (datetime('now')),
  deleted_at TEXT,
  CHECK (start_date IS NULL OR end_date IS NULL OR end_date >= start_date)
);
CREATE INDEX IF NOT EXISTS idx_travel_branch_type_date ON travel_cases(branch_id,service_type,start_date);
CREATE INDEX IF NOT EXISTS idx_travel_customer ON travel_cases(customer_name);
INSERT OR IGNORE INTO schema_migrations(version) VALUES ('0003_travel_operations');

CREATE TABLE IF NOT EXISTS umrah_hajj_cases (
 id TEXT PRIMARY KEY, branch_id TEXT NOT NULL REFERENCES branches(id),
 service_type TEXT NOT NULL CHECK(service_type IN ('umrah','hajj')),
 booking_mode TEXT NOT NULL CHECK(booking_mode IN ('individual','group')),
 group_name TEXT NOT NULL DEFAULT '', customer_name TEXT NOT NULL, customer_phone TEXT NOT NULL DEFAULT '',
 package_name TEXT NOT NULL, reference_no TEXT NOT NULL DEFAULT '', departure_date TEXT, return_date TEXT,
 travelers_count INTEGER NOT NULL DEFAULT 1 CHECK(travelers_count BETWEEN 1 AND 500),
 visa_status TEXT NOT NULL DEFAULT 'pending' CHECK(visa_status IN ('pending','submitted','approved','rejected','issued','not_required')),
 booking_status TEXT NOT NULL DEFAULT 'pending' CHECK(booking_status IN ('pending','processing','confirmed','completed','cancelled','on_hold')),
 makkah_hotel TEXT NOT NULL DEFAULT '', makkah_room TEXT NOT NULL DEFAULT '', madinah_hotel TEXT NOT NULL DEFAULT '', madinah_room TEXT NOT NULL DEFAULT '',
 transport_details TEXT NOT NULL DEFAULT '', ziyarat_details TEXT NOT NULL DEFAULT '', airline TEXT NOT NULL DEFAULT '', flight_details TEXT NOT NULL DEFAULT '',
 currency TEXT NOT NULL DEFAULT 'PKR' CHECK(currency IN ('PKR','SAR','USD')),
 package_price REAL NOT NULL DEFAULT 0 CHECK(package_price>=0), estimated_cost REAL NOT NULL DEFAULT 0 CHECK(estimated_cost>=0),
 notes TEXT NOT NULL DEFAULT '', created_by TEXT REFERENCES users(id), updated_by TEXT REFERENCES users(id),
 created_at TEXT NOT NULL DEFAULT(datetime('now')), updated_at TEXT NOT NULL DEFAULT(datetime('now')), deleted_at TEXT,
 CHECK(departure_date IS NULL OR return_date IS NULL OR return_date>=departure_date)
);
CREATE INDEX IF NOT EXISTS idx_umrah_branch_dates ON umrah_hajj_cases(branch_id,service_type,departure_date);
CREATE INDEX IF NOT EXISTS idx_umrah_customer ON umrah_hajj_cases(customer_name);
CREATE TABLE IF NOT EXISTS umrah_hajj_travelers (
 id TEXT PRIMARY KEY, case_id TEXT NOT NULL REFERENCES umrah_hajj_cases(id), full_name TEXT NOT NULL,
 phone TEXT NOT NULL DEFAULT '', passport_last4 TEXT NOT NULL DEFAULT '', created_at TEXT NOT NULL DEFAULT(datetime('now'))
);
CREATE INDEX IF NOT EXISTS idx_umrah_travelers_case ON umrah_hajj_travelers(case_id);
CREATE TABLE IF NOT EXISTS umrah_hajj_documents (
 id TEXT PRIMARY KEY, case_id TEXT NOT NULL REFERENCES umrah_hajj_cases(id), doc_type TEXT NOT NULL CHECK(doc_type IN ('invoice','receipt')),
 document_no TEXT NOT NULL UNIQUE, amount REAL NOT NULL CHECK(amount>=0), currency TEXT NOT NULL CHECK(currency IN ('PKR','SAR','USD')),
 notes TEXT NOT NULL DEFAULT '', issued_by TEXT REFERENCES users(id), created_at TEXT NOT NULL DEFAULT(datetime('now'))
);
CREATE INDEX IF NOT EXISTS idx_umrah_docs_case ON umrah_hajj_documents(case_id,created_at);
INSERT OR IGNORE INTO schema_migrations(version) VALUES ('0004_umrah_hajj_management');

CREATE TABLE IF NOT EXISTS business_documents (
 id TEXT PRIMARY KEY, branch_id TEXT NOT NULL REFERENCES branches(id),
 document_type TEXT NOT NULL CHECK(document_type IN ('quotation','invoice','receipt')),
 document_no TEXT NOT NULL UNIQUE, customer_name TEXT NOT NULL, customer_phone TEXT NOT NULL DEFAULT '',
 customer_email TEXT NOT NULL DEFAULT '', issue_date TEXT NOT NULL, due_date TEXT,
 currency TEXT NOT NULL CHECK(currency IN ('PKR','SAR','USD')),
 items_json TEXT NOT NULL, subtotal REAL NOT NULL CHECK(subtotal>=0),
 discount REAL NOT NULL DEFAULT 0 CHECK(discount>=0), total REAL NOT NULL CHECK(total>=0),
 paid_amount REAL NOT NULL DEFAULT 0 CHECK(paid_amount>=0 AND paid_amount<=total),
 status TEXT NOT NULL DEFAULT 'draft' CHECK(status IN ('draft','sent','accepted','paid','partially_paid','void')),
 subject TEXT NOT NULL DEFAULT '', notes TEXT NOT NULL DEFAULT '', terms TEXT NOT NULL DEFAULT '',
 created_by TEXT REFERENCES users(id), updated_by TEXT REFERENCES users(id),
 created_at TEXT NOT NULL DEFAULT(datetime('now')), updated_at TEXT NOT NULL DEFAULT(datetime('now')), deleted_at TEXT,
 CHECK(due_date IS NULL OR due_date>=issue_date), CHECK(discount<=subtotal), CHECK(abs(total-(subtotal-discount))<0.01)
);
CREATE INDEX IF NOT EXISTS idx_business_docs_branch_date ON business_documents(branch_id,issue_date,document_type);
CREATE INDEX IF NOT EXISTS idx_business_docs_customer ON business_documents(customer_name);
INSERT OR IGNORE INTO schema_migrations(version) VALUES ('0005_document_center');

CREATE INDEX IF NOT EXISTS idx_users_branch_active ON users(branch_id,is_active,deleted_at);
INSERT OR IGNORE INTO schema_migrations(version) VALUES ('0006_staff_branch_access');

CREATE TABLE IF NOT EXISTS portal_customers (
 id TEXT PRIMARY KEY, full_name TEXT NOT NULL, email TEXT NOT NULL COLLATE NOCASE UNIQUE,
 phone TEXT NOT NULL, password_hash TEXT NOT NULL, is_active INTEGER NOT NULL DEFAULT 1 CHECK(is_active IN (0,1)),
 must_change_password INTEGER NOT NULL DEFAULT 1 CHECK(must_change_password IN (0,1)),
 last_login_at TEXT, created_by TEXT REFERENCES users(id), created_at TEXT NOT NULL DEFAULT(datetime('now')),
 updated_at TEXT NOT NULL DEFAULT(datetime('now'))
);
CREATE INDEX IF NOT EXISTS idx_portal_customers_phone ON portal_customers(phone,is_active);
CREATE TABLE IF NOT EXISTS portal_requests (
 id TEXT PRIMARY KEY, portal_customer_id TEXT NOT NULL REFERENCES portal_customers(id),
 request_type TEXT NOT NULL CHECK(request_type IN ('booking','support','complaint')),
 service_type TEXT CHECK(service_type IS NULL OR service_type IN ('umrah','hajj','visa','ticket','hotel','transport','tour')),
 message TEXT NOT NULL, preferred_date TEXT,
 status TEXT NOT NULL DEFAULT 'pending' CHECK(status IN ('pending','in_progress','resolved','rejected')),
 created_at TEXT NOT NULL DEFAULT(datetime('now')), updated_at TEXT NOT NULL DEFAULT(datetime('now'))
);
CREATE INDEX IF NOT EXISTS idx_portal_requests_status ON portal_requests(status,created_at);
CREATE INDEX IF NOT EXISTS idx_portal_requests_customer ON portal_requests(portal_customer_id,created_at);
INSERT OR IGNORE INTO schema_migrations(version) VALUES ('0007_customer_portal');


CREATE TABLE IF NOT EXISTS idempotency_records (
 actor_id TEXT NOT NULL,
 idempotency_key TEXT NOT NULL,
 request_hash TEXT NOT NULL,
 status_code INTEGER,
 response_json TEXT,
 created_at TEXT NOT NULL DEFAULT(datetime('now')),
 PRIMARY KEY(actor_id,idempotency_key)
);
CREATE INDEX IF NOT EXISTS idx_idempotency_created ON idempotency_records(created_at);
INSERT OR IGNORE INTO schema_migrations(version) VALUES ('0008_offline_sync');
\nINSERT OR IGNORE INTO schema_migrations(version) VALUES ('0009_backup_recovery');\n