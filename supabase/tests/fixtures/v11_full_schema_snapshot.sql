-- RAHI ELITE V11 isolated restore-test schema snapshot
-- Generated from read-only PostgreSQL catalog metadata on 2026-12-26.
-- Includes all 25 public base-table columns/defaults and PK/unique/FK/check constraints.
-- Excludes production rows, auth internals, functions, triggers, views and RLS policies.
create extension if not exists pgcrypto;
create schema if not exists auth;
create table if not exists auth.users(id uuid primary key);
create table public.agency_data (
  user_id uuid not null,
  data jsonb not null default '{}'::jsonb,
  updated_at timestamp with time zone default now()
);

create table public.backup_history (
  id uuid not null default gen_random_uuid(),
  branch_id uuid not null,
  action_type text not null default 'backup'::text,
  file_name text not null,
  file_size_bytes bigint not null default 0,
  record_count integer not null default 0,
  table_counts jsonb not null default '{}'::jsonb,
  checksum_sha256 text,
  status text not null default 'completed'::text,
  created_by uuid not null,
  created_at timestamp with time zone not null default now()
);

create table public.bookings (
  id uuid not null default gen_random_uuid(),
  customer_id uuid,
  service text,
  destination text,
  travel_date date,
  return_date date,
  status text default 'Pending'::text,
  total numeric(12,2) default 0,
  paid numeric(12,2) default 0,
  notes text,
  created_at timestamp with time zone not null default now(),
  booking_type text not null,
  branch_id uuid not null
);

create table public.branch_member_permissions (
  id uuid not null default gen_random_uuid(),
  branch_id uuid not null,
  user_id uuid not null,
  permissions jsonb not null default '{}'::jsonb,
  updated_by uuid,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now()
);

create table public.branch_memberships (
  id uuid not null default gen_random_uuid(),
  branch_id uuid not null,
  user_id uuid not null,
  role text not null,
  is_active boolean not null default true,
  created_at timestamp with time zone not null default now()
);

create table public.branch_transfers (
  id uuid not null default gen_random_uuid(),
  from_branch_id uuid not null,
  to_branch_id uuid not null,
  amount numeric(14,2) not null,
  currency text not null,
  transfer_date date not null default CURRENT_DATE,
  status text not null default 'pending'::text,
  notes text,
  requested_by uuid,
  approved_by uuid,
  completed_by uuid,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now()
);

create table public.branches (
  id uuid not null default gen_random_uuid(),
  branch_name text not null,
  branch_code text,
  address text,
  phone text,
  is_main boolean not null default false,
  is_active boolean not null default true,
  created_at timestamp with time zone not null default now()
);

create table public.cashbook_transfers (
  id uuid not null default gen_random_uuid(),
  branch_id uuid not null,
  transfer_date date not null default CURRENT_DATE,
  amount numeric not null,
  currency text not null default 'PKR'::text,
  from_account_type text not null,
  from_account_name text not null,
  to_account_type text not null,
  to_account_name text not null,
  reference text,
  notes text,
  created_by uuid,
  created_at timestamp with time zone not null default now()
);

create table public.currency_exchange_rates (
  id uuid not null default gen_random_uuid(),
  branch_id uuid not null,
  from_currency text not null,
  to_currency text not null,
  rate numeric(20,8) not null,
  effective_date date not null default CURRENT_DATE,
  notes text,
  created_by uuid,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now()
);

create table public.customer_payments (
  id uuid not null default gen_random_uuid(),
  customer_id uuid not null,
  invoice_id uuid,
  amount numeric(12,2) not null,
  currency text default 'PKR'::text,
  payment_date date default CURRENT_DATE,
  payment_method text,
  reference text,
  notes text,
  transaction_id uuid,
  created_at timestamp with time zone default now(),
  created_by uuid,
  branch_id uuid not null,
  idempotency_key uuid
);

create table public.customer_refunds (
  id uuid not null default gen_random_uuid(),
  customer_id uuid not null,
  invoice_id uuid not null,
  payment_id uuid not null,
  amount numeric(14,2) not null,
  currency text not null,
  refund_date date not null default CURRENT_DATE,
  payment_method text,
  reference text,
  notes text,
  transaction_id uuid not null,
  idempotency_key uuid not null,
  branch_id uuid not null,
  created_by uuid,
  created_at timestamp with time zone not null default now()
);

create table public.customers (
  id uuid not null default gen_random_uuid(),
  name text not null,
  phone text,
  email text,
  passport text,
  cnic text,
  address text,
  notes text,
  created_at timestamp with time zone not null default now(),
  branch_id uuid not null
);

create table public.invoices (
  id uuid not null default gen_random_uuid(),
  invoice_no text not null,
  customer_id uuid,
  booking_id uuid,
  amount numeric(12,2) default 0,
  paid numeric(12,2) default 0,
  status text default 'Unpaid'::text,
  issue_date date default CURRENT_DATE,
  notes text,
  created_at timestamp with time zone not null default now(),
  currency text not null default 'PKR'::text,
  service_type text,
  branch_id uuid not null
);

create table public.profiles (
  id uuid not null,
  full_name text not null,
  role text not null default 'staff'::text,
  created_at timestamp with time zone default now()
);

create table public.supplier_bills (
  id uuid not null default gen_random_uuid(),
  supplier_id uuid not null,
  bill_no text,
  bill_type text not null default 'regular'::text,
  bill_date date not null default CURRENT_DATE,
  total_amount numeric(12,2) not null,
  paid_amount numeric(12,2) not null default 0,
  currency text not null default 'PKR'::text,
  status text not null default 'Pending'::text,
  notes text,
  created_at timestamp with time zone default now(),
  created_by uuid,
  branch_id uuid not null
);

create table public.supplier_payments (
  id uuid not null default gen_random_uuid(),
  supplier_id uuid not null,
  bill_id uuid not null,
  amount numeric(12,2) not null,
  currency text not null default 'PKR'::text,
  payment_date date not null default CURRENT_DATE,
  payment_method text,
  reference text,
  notes text,
  transaction_id uuid,
  created_at timestamp with time zone default now(),
  created_by uuid,
  idempotency_key uuid,
  branch_id uuid not null
);

create table public.suppliers (
  id uuid not null default gen_random_uuid(),
  name text not null,
  phone text,
  email text,
  service text,
  balance numeric(12,2) default 0,
  notes text,
  created_at timestamp with time zone not null default now(),
  branch_id uuid not null
);

create table public.tickets (
  id uuid not null default gen_random_uuid(),
  customer_id uuid,
  booking_id uuid,
  airline text,
  pnr text,
  ticket_no text,
  from_city text,
  to_city text,
  departure_date timestamp with time zone,
  return_date timestamp with time zone,
  status text default 'Booked'::text,
  notes text,
  created_at timestamp with time zone not null default now(),
  branch_id uuid not null,
  passenger_name text,
  passenger_passport text,
  passenger_phone text,
  ticket_price numeric(14,2) not null default 0,
  commission_amount numeric(14,2) not null default 0,
  airline_cost numeric(14,2) not null default 0,
  currency text not null default 'PKR'::text,
  invoice_id uuid
);

create table public.transactions (
  id uuid not null default gen_random_uuid(),
  type text not null,
  category text,
  description text,
  amount numeric(12,2) not null default 0,
  customer_id uuid,
  booking_id uuid,
  transaction_date date not null default CURRENT_DATE,
  created_at timestamp with time zone not null default now(),
  currency text not null default 'PKR'::text,
  branch_id uuid not null,
  transfer_id uuid,
  account_type text not null default 'cash'::text,
  account_name text,
  payment_method text,
  reference text,
  cashbook_transfer_id uuid
);

create table public.umrah_arrangements (
  id uuid not null default gen_random_uuid(),
  branch_id uuid not null,
  umrah_case_id uuid not null,
  arrangement_type text not null,
  provider text,
  city text,
  hotel_name text,
  check_in date,
  check_out date,
  room_details text,
  transport_mode text,
  pickup_location text,
  dropoff_location text,
  airline text,
  flight_number text,
  pnr text,
  departure_at timestamp with time zone,
  arrival_at timestamp with time zone,
  amount numeric(14,2) not null default 0,
  currency text not null default 'PKR'::text,
  reference text,
  notes text,
  created_by uuid,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now()
);

create table public.umrah_cases (
  id uuid not null default gen_random_uuid(),
  branch_id uuid not null,
  customer_id uuid,
  case_no text,
  package_name text,
  package_type text,
  pilgrims_count integer not null default 1,
  departure_date date,
  return_date date,
  amount numeric(14,2) not null default 0,
  paid numeric(14,2) not null default 0,
  currency text not null default 'PKR'::text,
  status text not null default 'processing'::text,
  notes text,
  created_by uuid,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now(),
  group_id uuid,
  invoice_id uuid
);

create table public.umrah_groups (
  id uuid not null default gen_random_uuid(),
  branch_id uuid not null,
  group_no text not null,
  group_name text not null,
  departure_date date,
  return_date date,
  package_name text,
  status text not null default 'planning'::text,
  notes text,
  created_by uuid,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now()
);

create table public.umrah_pilgrims (
  id uuid not null default gen_random_uuid(),
  branch_id uuid not null,
  umrah_case_id uuid not null,
  full_name text not null,
  passport_number text,
  passport_expiry date,
  date_of_birth date,
  gender text,
  nationality text,
  phone text,
  is_lead_pilgrim boolean not null default false,
  notes text,
  created_at timestamp with time zone not null default now()
);

create table public.visas (
  id uuid not null default gen_random_uuid(),
  customer_id uuid,
  country text,
  visa_type text,
  application_no text,
  application_date date,
  expiry_date date,
  status text default 'Processing'::text,
  notes text,
  created_at timestamp with time zone not null default now(),
  branch_id uuid not null,
  applicant_name text,
  applicant_passport text,
  applicant_phone text,
  visa_fee numeric(14,2) not null default 0,
  service_charge numeric(14,2) not null default 0,
  currency text not null default 'PKR'::text,
  invoice_id uuid
);

create table public.vouchers (
  id uuid not null default gen_random_uuid(),
  branch_id uuid not null,
  voucher_no text not null,
  voucher_type text not null,
  voucher_date date not null default CURRENT_DATE,
  amount numeric(14,2) not null,
  currency text not null default 'PKR'::text,
  party_name text,
  narration text not null,
  debit_account text,
  credit_account text,
  payment_method text,
  reference text,
  transaction_id uuid,
  created_by uuid,
  created_at timestamp with time zone not null default now()
);

alter table public.agency_data add constraint agency_data_pkey PRIMARY KEY (user_id);
alter table public.backup_history add constraint backup_history_pkey PRIMARY KEY (id);
alter table public.bookings add constraint bookings_pkey PRIMARY KEY (id);
alter table public.branch_member_permissions add constraint branch_member_permissions_pkey PRIMARY KEY (id);
alter table public.branch_memberships add constraint branch_memberships_pkey PRIMARY KEY (id);
alter table public.branch_transfers add constraint branch_transfers_pkey PRIMARY KEY (id);
alter table public.branches add constraint branches_pkey PRIMARY KEY (id);
alter table public.cashbook_transfers add constraint cashbook_transfers_pkey PRIMARY KEY (id);
alter table public.currency_exchange_rates add constraint currency_exchange_rates_pkey PRIMARY KEY (id);
alter table public.customer_payments add constraint customer_payments_pkey PRIMARY KEY (id);
alter table public.customer_refunds add constraint customer_refunds_pkey PRIMARY KEY (id);
alter table public.customers add constraint customers_pkey PRIMARY KEY (id);
alter table public.invoices add constraint invoices_pkey PRIMARY KEY (id);
alter table public.profiles add constraint profiles_pkey PRIMARY KEY (id);
alter table public.supplier_bills add constraint supplier_bills_pkey PRIMARY KEY (id);
alter table public.supplier_payments add constraint supplier_payments_pkey PRIMARY KEY (id);
alter table public.suppliers add constraint suppliers_pkey PRIMARY KEY (id);
alter table public.tickets add constraint tickets_pkey PRIMARY KEY (id);
alter table public.transactions add constraint transactions_pkey PRIMARY KEY (id);
alter table public.umrah_arrangements add constraint umrah_arrangements_pkey PRIMARY KEY (id);
alter table public.umrah_cases add constraint umrah_cases_pkey PRIMARY KEY (id);
alter table public.umrah_groups add constraint umrah_groups_pkey PRIMARY KEY (id);
alter table public.umrah_pilgrims add constraint umrah_pilgrims_pkey PRIMARY KEY (id);
alter table public.visas add constraint visas_pkey PRIMARY KEY (id);
alter table public.vouchers add constraint vouchers_pkey PRIMARY KEY (id);
alter table public.branch_member_permissions add constraint branch_member_permissions_unique UNIQUE (branch_id, user_id);
alter table public.branch_memberships add constraint branch_memberships_branch_id_user_id_key UNIQUE (branch_id, user_id);
alter table public.branches add constraint branches_branch_code_key UNIQUE (branch_code);
alter table public.branches add constraint branches_branch_name_key UNIQUE (branch_name);
alter table public.currency_exchange_rates add constraint currency_exchange_rates_branch_pair_date_unique UNIQUE (branch_id, from_currency, to_currency, effective_date);
alter table public.customer_refunds add constraint customer_refunds_idempotency_key_key UNIQUE (idempotency_key);
alter table public.invoices add constraint invoices_id_branch_unique UNIQUE (id, branch_id);
alter table public.invoices add constraint invoices_invoice_no_key UNIQUE (invoice_no);
alter table public.supplier_payments add constraint supplier_payments_idempotency_key_key UNIQUE (idempotency_key);
alter table public.supplier_payments add constraint supplier_payments_transaction_id_key UNIQUE (transaction_id);
alter table public.umrah_cases add constraint umrah_cases_case_no_key UNIQUE (case_no);
alter table public.umrah_cases add constraint umrah_cases_id_branch_unique UNIQUE (id, branch_id);
alter table public.umrah_groups add constraint umrah_groups_branch_no_unique UNIQUE (branch_id, group_no);
alter table public.umrah_groups add constraint umrah_groups_id_branch_unique UNIQUE (id, branch_id);
alter table public.vouchers add constraint vouchers_branch_id_voucher_no_key UNIQUE (branch_id, voucher_no);
alter table public.vouchers add constraint vouchers_transaction_id_key UNIQUE (transaction_id);
alter table public.backup_history add constraint backup_history_action_type_check CHECK ((action_type = ANY (ARRAY['backup'::text, 'restore'::text])));
alter table public.backup_history add constraint backup_history_checksum_format CHECK (((checksum_sha256 IS NULL) OR (checksum_sha256 ~ '^[0-9a-f]{64}$'::text)));
alter table public.backup_history add constraint backup_history_file_size_bytes_check CHECK ((file_size_bytes >= 0));
alter table public.backup_history add constraint backup_history_record_count_check CHECK ((record_count >= 0));
alter table public.backup_history add constraint backup_history_status_check CHECK ((status = ANY (ARRAY['completed'::text, 'partial'::text])));
alter table public.backup_history add constraint backup_history_table_counts_check CHECK ((jsonb_typeof(table_counts) = 'object'::text));
alter table public.branch_member_permissions add constraint branch_member_permissions_object CHECK ((jsonb_typeof(permissions) = 'object'::text));
alter table public.branch_memberships add constraint branch_memberships_role_check CHECK ((role = ANY (ARRAY['owner'::text, 'manager'::text, 'staff'::text])));
alter table public.branch_transfers add constraint branch_transfers_amount_check CHECK ((amount > (0)::numeric));
alter table public.branch_transfers add constraint branch_transfers_check CHECK ((from_branch_id <> to_branch_id));
alter table public.branch_transfers add constraint branch_transfers_currency_check CHECK ((currency = ANY (ARRAY['PKR'::text, 'SAR'::text, 'USD'::text])));
alter table public.branch_transfers add constraint branch_transfers_status_check CHECK ((status = ANY (ARRAY['pending'::text, 'approved'::text, 'rejected'::text, 'completed'::text, 'cancelled'::text])));
alter table public.cashbook_transfers add constraint cashbook_transfer_distinct_accounts CHECK (((from_account_type <> to_account_type) OR (lower(from_account_name) <> lower(to_account_name))));
alter table public.cashbook_transfers add constraint cashbook_transfers_amount_check CHECK ((amount > (0)::numeric));
alter table public.cashbook_transfers add constraint cashbook_transfers_currency_check CHECK ((currency = ANY (ARRAY['PKR'::text, 'SAR'::text, 'USD'::text])));
alter table public.cashbook_transfers add constraint cashbook_transfers_from_account_type_check CHECK ((from_account_type = ANY (ARRAY['cash'::text, 'bank'::text])));
alter table public.cashbook_transfers add constraint cashbook_transfers_to_account_type_check CHECK ((to_account_type = ANY (ARRAY['cash'::text, 'bank'::text])));
alter table public.currency_exchange_rates add constraint currency_exchange_rates_from_currency_check CHECK ((from_currency = ANY (ARRAY['PKR'::text, 'SAR'::text, 'USD'::text])));
alter table public.currency_exchange_rates add constraint currency_exchange_rates_pair_check CHECK ((from_currency <> to_currency));
alter table public.currency_exchange_rates add constraint currency_exchange_rates_rate_check CHECK ((rate > (0)::numeric));
alter table public.currency_exchange_rates add constraint currency_exchange_rates_to_currency_check CHECK ((to_currency = ANY (ARRAY['PKR'::text, 'SAR'::text, 'USD'::text])));
alter table public.customer_refunds add constraint customer_refunds_amount_check CHECK ((amount > (0)::numeric));
alter table public.customer_refunds add constraint customer_refunds_currency_check CHECK ((currency = ANY (ARRAY['PKR'::text, 'SAR'::text, 'USD'::text])));
alter table public.profiles add constraint profiles_role_check CHECK ((role = ANY (ARRAY['owner'::text, 'manager'::text, 'staff'::text])));
alter table public.supplier_bills add constraint supplier_bills_bill_type_check CHECK ((bill_type = ANY (ARRAY['regular'::text, 'opening_balance'::text])));
alter table public.supplier_bills add constraint supplier_bills_check CHECK (((paid_amount >= (0)::numeric) AND (paid_amount <= total_amount)));
alter table public.supplier_bills add constraint supplier_bills_total_amount_check CHECK ((total_amount > (0)::numeric));
alter table public.supplier_payments add constraint supplier_payments_amount_check CHECK ((amount > (0)::numeric));
alter table public.tickets add constraint tickets_airline_cost_nonnegative CHECK ((airline_cost >= (0)::numeric));
alter table public.tickets add constraint tickets_commission_nonnegative CHECK ((commission_amount >= (0)::numeric));
alter table public.tickets add constraint tickets_currency_valid CHECK ((currency = ANY (ARRAY['PKR'::text, 'SAR'::text, 'USD'::text])));
alter table public.tickets add constraint tickets_ticket_price_nonnegative CHECK ((ticket_price >= (0)::numeric));
alter table public.transactions add constraint transactions_account_type_check CHECK ((account_type = ANY (ARRAY['cash'::text, 'bank'::text])));
alter table public.transactions add constraint transactions_type_check CHECK ((lower(type) = ANY (ARRAY['income'::text, 'expense'::text])));
alter table public.umrah_arrangements add constraint umrah_arrangements_amount_check CHECK ((amount >= (0)::numeric));
alter table public.umrah_arrangements add constraint umrah_arrangements_arrangement_type_check CHECK ((arrangement_type = ANY (ARRAY['hotel'::text, 'transport'::text, 'flight'::text])));
alter table public.umrah_arrangements add constraint umrah_arrangements_currency_check CHECK ((currency = ANY (ARRAY['PKR'::text, 'SAR'::text, 'USD'::text])));
alter table public.umrah_arrangements add constraint umrah_arrangements_dates_check CHECK (((check_out IS NULL) OR (check_in IS NULL) OR (check_out >= check_in)));
alter table public.umrah_cases add constraint umrah_cases_amount_check CHECK ((amount >= (0)::numeric));
alter table public.umrah_cases add constraint umrah_cases_check CHECK (((return_date IS NULL) OR (departure_date IS NULL) OR (return_date >= departure_date)));
alter table public.umrah_cases add constraint umrah_cases_currency_check CHECK ((currency = ANY (ARRAY['PKR'::text, 'SAR'::text, 'USD'::text])));
alter table public.umrah_cases add constraint umrah_cases_paid_check CHECK ((paid >= (0)::numeric));
alter table public.umrah_cases add constraint umrah_cases_pilgrims_count_check CHECK ((pilgrims_count > 0));
alter table public.umrah_cases add constraint umrah_cases_status_check CHECK ((status = ANY (ARRAY['processing'::text, 'documents_pending'::text, 'visa_applied'::text, 'visa_approved'::text, 'ticketed'::text, 'completed'::text, 'cancelled'::text])));
alter table public.umrah_groups add constraint umrah_groups_status_check CHECK ((status = ANY (ARRAY['planning'::text, 'documents_pending'::text, 'ready'::text, 'departed'::text, 'completed'::text, 'cancelled'::text])));
alter table public.umrah_pilgrims add constraint umrah_pilgrims_gender_check CHECK (((gender IS NULL) OR (gender = ANY (ARRAY['Male'::text, 'Female'::text, 'Other'::text]))));
alter table public.visas add constraint visas_currency_valid CHECK ((currency = ANY (ARRAY['PKR'::text, 'SAR'::text, 'USD'::text])));
alter table public.visas add constraint visas_service_charge_nonnegative CHECK ((service_charge >= (0)::numeric));
alter table public.visas add constraint visas_visa_fee_nonnegative CHECK ((visa_fee >= (0)::numeric));
alter table public.vouchers add constraint vouchers_amount_check CHECK ((amount > (0)::numeric));
alter table public.vouchers add constraint vouchers_currency_check CHECK ((currency = ANY (ARRAY['PKR'::text, 'SAR'::text, 'USD'::text])));
alter table public.vouchers add constraint vouchers_voucher_type_check CHECK ((voucher_type = ANY (ARRAY['Payment Voucher'::text, 'Receipt Voucher'::text, 'Journal Voucher'::text, 'Expense Voucher'::text])));
alter table public.agency_data add constraint agency_data_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table public.backup_history add constraint backup_history_branch_id_fkey FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE CASCADE;
alter table public.backup_history add constraint backup_history_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id) ON DELETE RESTRICT;
alter table public.bookings add constraint bookings_branch_id_fkey FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE RESTRICT;
alter table public.bookings add constraint bookings_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES customers(id) ON DELETE SET NULL;
alter table public.branch_member_permissions add constraint branch_member_permissions_branch_id_fkey FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE CASCADE;
alter table public.branch_member_permissions add constraint branch_member_permissions_updated_by_fkey FOREIGN KEY (updated_by) REFERENCES auth.users(id);
alter table public.branch_member_permissions add constraint branch_member_permissions_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table public.branch_memberships add constraint branch_memberships_branch_id_fkey FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE CASCADE;
alter table public.branch_memberships add constraint branch_memberships_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table public.branch_transfers add constraint branch_transfers_approved_by_fkey FOREIGN KEY (approved_by) REFERENCES auth.users(id);
alter table public.branch_transfers add constraint branch_transfers_completed_by_fkey FOREIGN KEY (completed_by) REFERENCES auth.users(id);
alter table public.branch_transfers add constraint branch_transfers_from_branch_id_fkey FOREIGN KEY (from_branch_id) REFERENCES branches(id) ON DELETE RESTRICT;
alter table public.branch_transfers add constraint branch_transfers_requested_by_fkey FOREIGN KEY (requested_by) REFERENCES auth.users(id);
alter table public.branch_transfers add constraint branch_transfers_to_branch_id_fkey FOREIGN KEY (to_branch_id) REFERENCES branches(id) ON DELETE RESTRICT;
alter table public.cashbook_transfers add constraint cashbook_transfers_branch_id_fkey FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE CASCADE;
alter table public.cashbook_transfers add constraint cashbook_transfers_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id);
alter table public.currency_exchange_rates add constraint currency_exchange_rates_branch_id_fkey FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE CASCADE;
alter table public.currency_exchange_rates add constraint currency_exchange_rates_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id);
alter table public.customer_payments add constraint customer_payments_branch_id_fkey FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE RESTRICT;
alter table public.customer_payments add constraint customer_payments_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id);
alter table public.customer_payments add constraint customer_payments_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES customers(id);
alter table public.customer_payments add constraint customer_payments_invoice_id_fkey FOREIGN KEY (invoice_id) REFERENCES invoices(id);
alter table public.customer_payments add constraint customer_payments_transaction_id_fkey FOREIGN KEY (transaction_id) REFERENCES transactions(id);
alter table public.customer_refunds add constraint customer_refunds_branch_id_fkey FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE RESTRICT;
alter table public.customer_refunds add constraint customer_refunds_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id) ON DELETE SET NULL;
alter table public.customer_refunds add constraint customer_refunds_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES customers(id) ON DELETE RESTRICT;
alter table public.customer_refunds add constraint customer_refunds_invoice_id_fkey FOREIGN KEY (invoice_id) REFERENCES invoices(id) ON DELETE RESTRICT;
alter table public.customer_refunds add constraint customer_refunds_payment_id_fkey FOREIGN KEY (payment_id) REFERENCES customer_payments(id) ON DELETE RESTRICT;
alter table public.customer_refunds add constraint customer_refunds_transaction_id_fkey FOREIGN KEY (transaction_id) REFERENCES transactions(id) ON DELETE RESTRICT;
alter table public.customers add constraint customers_branch_id_fkey FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE RESTRICT;
alter table public.invoices add constraint invoices_booking_id_fkey FOREIGN KEY (booking_id) REFERENCES bookings(id) ON DELETE SET NULL;
alter table public.invoices add constraint invoices_branch_id_fkey FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE RESTRICT;
alter table public.invoices add constraint invoices_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES customers(id) ON DELETE SET NULL;
alter table public.profiles add constraint profiles_id_fkey FOREIGN KEY (id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table public.supplier_bills add constraint supplier_bills_branch_id_fkey FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE RESTRICT;
alter table public.supplier_bills add constraint supplier_bills_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id);
alter table public.supplier_bills add constraint supplier_bills_supplier_id_fkey FOREIGN KEY (supplier_id) REFERENCES suppliers(id);
alter table public.supplier_payments add constraint supplier_payments_bill_id_fkey FOREIGN KEY (bill_id) REFERENCES supplier_bills(id);
alter table public.supplier_payments add constraint supplier_payments_branch_id_fkey FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE RESTRICT;
alter table public.supplier_payments add constraint supplier_payments_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id);
alter table public.supplier_payments add constraint supplier_payments_supplier_id_fkey FOREIGN KEY (supplier_id) REFERENCES suppliers(id);
alter table public.supplier_payments add constraint supplier_payments_transaction_id_fkey FOREIGN KEY (transaction_id) REFERENCES transactions(id);
alter table public.suppliers add constraint suppliers_branch_id_fkey FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE RESTRICT;
alter table public.tickets add constraint tickets_booking_id_fkey FOREIGN KEY (booking_id) REFERENCES bookings(id) ON DELETE SET NULL;
alter table public.tickets add constraint tickets_branch_id_fkey FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE RESTRICT;
alter table public.tickets add constraint tickets_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES customers(id) ON DELETE SET NULL;
alter table public.tickets add constraint tickets_invoice_id_fkey FOREIGN KEY (invoice_id) REFERENCES invoices(id) ON DELETE SET NULL;
alter table public.transactions add constraint transactions_booking_id_fkey FOREIGN KEY (booking_id) REFERENCES bookings(id) ON DELETE SET NULL;
alter table public.transactions add constraint transactions_branch_id_fkey FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE RESTRICT;
alter table public.transactions add constraint transactions_cashbook_transfer_id_fkey FOREIGN KEY (cashbook_transfer_id) REFERENCES cashbook_transfers(id) ON DELETE RESTRICT;
alter table public.transactions add constraint transactions_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES customers(id) ON DELETE SET NULL;
alter table public.transactions add constraint transactions_transfer_id_fkey FOREIGN KEY (transfer_id) REFERENCES branch_transfers(id) ON DELETE RESTRICT;
alter table public.umrah_arrangements add constraint umrah_arrangements_branch_id_fkey FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE CASCADE;
alter table public.umrah_arrangements add constraint umrah_arrangements_case_branch_fkey FOREIGN KEY (umrah_case_id, branch_id) REFERENCES umrah_cases(id, branch_id) ON DELETE CASCADE;
alter table public.umrah_arrangements add constraint umrah_arrangements_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id);
alter table public.umrah_arrangements add constraint umrah_arrangements_umrah_case_id_fkey FOREIGN KEY (umrah_case_id) REFERENCES umrah_cases(id) ON DELETE CASCADE;
alter table public.umrah_cases add constraint umrah_cases_branch_id_fkey FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE RESTRICT;
alter table public.umrah_cases add constraint umrah_cases_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id);
alter table public.umrah_cases add constraint umrah_cases_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES customers(id) ON DELETE SET NULL;
alter table public.umrah_cases add constraint umrah_cases_group_id_fkey FOREIGN KEY (group_id, branch_id) REFERENCES umrah_groups(id, branch_id) ON DELETE RESTRICT;
alter table public.umrah_cases add constraint umrah_cases_invoice_id_branch_fkey FOREIGN KEY (invoice_id, branch_id) REFERENCES invoices(id, branch_id) ON DELETE RESTRICT;
alter table public.umrah_groups add constraint umrah_groups_branch_id_fkey FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE CASCADE;
alter table public.umrah_groups add constraint umrah_groups_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id);
alter table public.umrah_pilgrims add constraint umrah_pilgrims_branch_id_fkey FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE CASCADE;
alter table public.umrah_pilgrims add constraint umrah_pilgrims_case_branch_fkey FOREIGN KEY (umrah_case_id, branch_id) REFERENCES umrah_cases(id, branch_id) ON DELETE CASCADE;
alter table public.umrah_pilgrims add constraint umrah_pilgrims_umrah_case_id_fkey FOREIGN KEY (umrah_case_id) REFERENCES umrah_cases(id) ON DELETE CASCADE;
alter table public.visas add constraint visas_branch_id_fkey FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE RESTRICT;
alter table public.visas add constraint visas_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES customers(id) ON DELETE SET NULL;
alter table public.visas add constraint visas_invoice_id_fkey FOREIGN KEY (invoice_id) REFERENCES invoices(id) ON DELETE SET NULL;
alter table public.vouchers add constraint vouchers_branch_id_fkey FOREIGN KEY (branch_id) REFERENCES branches(id);
alter table public.vouchers add constraint vouchers_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id);
alter table public.vouchers add constraint vouchers_transaction_id_fkey FOREIGN KEY (transaction_id) REFERENCES transactions(id);


-- Begin full catalog-derived V11 object layer
-- Full V11 public application schema objects captured read-only from live Supabase catalog on 2026-12-27.
-- No production rows, credentials, or auth user records are included.
CREATE ROLE anon NOLOGIN; CREATE ROLE authenticated NOLOGIN; CREATE ROLE service_role NOLOGIN;
CREATE OR REPLACE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE AS $function$ SELECT nullif(current_setting('request.jwt.claim.sub', true),'')::uuid $function$;
CREATE OR REPLACE FUNCTION auth.jwt() RETURNS jsonb LANGUAGE sql STABLE AS $function$ SELECT coalesce(nullif(current_setting('request.jwt.claims', true),''),'{}')::jsonb $function$;
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE OR REPLACE FUNCTION public.is_owner()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles
    WHERE id = auth.uid()
      AND role = 'owner'
  );
$function$
;

CREATE OR REPLACE FUNCTION public.is_staff()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1
    FROM public.branch_memberships bm
    WHERE bm.user_id = auth.uid()
      AND bm.role = 'staff'
      AND bm.is_active = true
  );
$function$
;

CREATE OR REPLACE FUNCTION public.protect_customer_refund_parent_links()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
begin
  if tg_table_name='invoices' then
    if tg_op='DELETE' and exists(select 1 from public.customer_refunds where invoice_id=old.id) then
      raise exception 'Cannot delete an invoice with refund history';
    end if;
    if tg_op='UPDATE' and (
      new.branch_id is distinct from old.branch_id or
      new.customer_id is distinct from old.customer_id
    ) and exists(select 1 from public.customer_refunds where invoice_id=old.id) then
      raise exception 'Cannot change invoice ownership after refunds are recorded';
    end if;
  elsif tg_table_name='customer_payments' then
    if tg_op='DELETE' and exists(select 1 from public.customer_refunds where payment_id=old.id) then
      raise exception 'Cannot delete a payment with refund history';
    end if;
    if tg_op='UPDATE' and (
      new.branch_id is distinct from old.branch_id or
      new.customer_id is distinct from old.customer_id or
      new.invoice_id is distinct from old.invoice_id or
      new.amount is distinct from old.amount
    ) and exists(select 1 from public.customer_refunds where payment_id=old.id) then
      raise exception 'Cannot modify a payment with refund history';
    end if;
  end if;
  if tg_op='DELETE' then return old; end if;
  return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.sync_cashbook_payment_account()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
declare
  v_method text := lower(coalesce(new.payment_method,'cash'));
  v_type text;
  v_name text;
begin
  if new.transaction_id is null then return new; end if;
  if v_method in ('bank transfer','cheque','card','jazzcash','easypaisa') then
    v_type := 'bank';
    v_name := case v_method
      when 'bank transfer' then 'Bank Transfer'
      when 'cheque' then 'Cheque Clearing'
      when 'card' then 'Card Settlement'
      when 'jazzcash' then 'JazzCash Wallet'
      when 'easypaisa' then 'EasyPaisa Wallet'
      else 'Bank'
    end;
  else
    v_type := 'cash';
    v_name := 'Cash in Hand';
  end if;
  update public.transactions
  set account_type=v_type,
      account_name=v_name,
      payment_method=new.payment_method,
      reference=coalesce(nullif(new.reference,''),reference)
  where id=new.transaction_id
    and branch_id=new.branch_id;
  return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.v11_assign_voucher_number()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'pg_catalog', 'public'
AS $function$
declare prefix text; next_no bigint;
begin
  if current_setting('app.voucher_restore', true) = 'on' then return new; end if;
  prefix := case new.voucher_type when 'Payment Voucher' then 'PV' when 'Receipt Voucher' then 'RV' when 'Journal Voucher' then 'JV' else 'EV' end || '-' || to_char(new.voucher_date, 'YYYY') || '-';
  perform pg_advisory_xact_lock(hashtextextended(new.branch_id::text || ':' || prefix, 0));
  select coalesce(max((substring(voucher_no from length(prefix)+1))::bigint),0)+1 into next_no
    from public.vouchers where branch_id=new.branch_id and voucher_no like prefix || '%';
  new.voucher_no := prefix || lpad(next_no::text,6,'0');
  return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.v11_is_manager_for_branch(p_branch_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1
    FROM public.branch_memberships bm
    WHERE bm.branch_id = p_branch_id
      AND bm.user_id = auth.uid()
      AND bm.role = 'manager'
      AND bm.is_active = true
  );
$function$
;

CREATE OR REPLACE FUNCTION public.v11_is_staff_for_branch(p_branch_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1
    FROM public.branch_memberships bm
    WHERE bm.branch_id = p_branch_id
      AND bm.user_id = auth.uid()
      AND bm.role = 'staff'
      AND bm.is_active = true
  );
$function$
;

CREATE OR REPLACE FUNCTION public.v11_prevent_accounting_history_delete()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
begin
  if tg_table_name = 'invoices' then
    if exists (select 1 from public.customer_payments p where p.invoice_id = old.id) then
      raise exception 'Cannot delete invoice: customer payment history exists'
        using errcode = '23503',
              hint = 'Keep the invoice to preserve payment and accounting history.';
    end if;

    if to_regclass('public.tickets') is not null
       and exists (select 1 from public.tickets t where t.invoice_id = old.id) then
      raise exception 'Cannot delete invoice: linked ticket record exists'
        using errcode = '23503';
    end if;

    if to_regclass('public.visas') is not null
       and exists (select 1 from public.visas v where v.invoice_id = old.id) then
      raise exception 'Cannot delete invoice: linked visa record exists'
        using errcode = '23503';
    end if;

    if to_regclass('public.umrah_cases') is not null
       and exists (select 1 from public.umrah_cases u where u.invoice_id = old.id) then
      raise exception 'Cannot delete invoice: linked Umrah case exists'
        using errcode = '23503';
    end if;

  elsif tg_table_name = 'customer_payments' then
    raise exception 'Cannot delete a posted customer payment; record a refund or correction instead'
      using errcode = '23503',
            hint = 'Posted payments are permanent audit records.';
  elsif tg_table_name = 'customer_refunds' then
    raise exception 'Cannot delete a posted customer refund; keep the audit record'
      using errcode = '23503',
            hint = 'Posted refunds are permanent audit records.';
  end if;

  return old;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.v11_prevent_customer_delete_with_history()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
declare
  v_table text;
  v_column text;
  v_linked boolean;
begin
  foreach v_table in array array[
    'customer_payments',
    'customer_refunds',
    'invoices',
    'transactions',
    'bookings',
    'tickets',
    'visas',
    'umrah_cases'
  ]
  loop
    if to_regclass(format('public.%I', v_table)) is null then
      continue;
    end if;

    v_column := case when v_table = 'customer_refunds' then 'customer_id' else 'customer_id' end;
    if not exists (
      select 1
      from information_schema.columns c
      where c.table_schema = 'public'
        and c.table_name = v_table
        and c.column_name = v_column
    ) then
      continue;
    end if;

    execute format(
      'select exists (select 1 from public.%I where %I = $1)',
      v_table,
      v_column
    ) into v_linked using old.id;

    if v_linked then
      raise exception 'Cannot delete customer: linked records exist in %.', v_table
        using errcode = '23503',
              hint = 'Keep the customer record so its financial and business history remains connected.';
    end if;
  end loop;

  return old;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.v11_prevent_supplier_voucher_delete()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
begin
  if tg_table_name = 'supplier_bills' then
    if exists (select 1 from public.supplier_payments p where p.bill_id = old.id) then
      raise exception 'Cannot delete supplier bill: payment history exists'
        using errcode = '23503',
              hint = 'Keep the bill and its payment trail for supplier reconciliation.';
    end if;
  elsif tg_table_name = 'supplier_payments' then
    raise exception 'Cannot delete a posted supplier payment; use a correction entry instead'
      using errcode = '23503',
            hint = 'Posted supplier payments are permanent audit records.';
  elsif tg_table_name = 'vouchers' then
    raise exception 'Cannot delete an issued voucher; retain it for audit and accounting history'
      using errcode = '23503',
            hint = 'Correct the accounting with a new adjustment voucher.';
  end if;
  return old;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.v11_protect_parent_branch_links()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
BEGIN

    IF TG_OP = 'DELETE' THEN

        IF TG_TABLE_NAME = 'customers' THEN
            IF EXISTS (
                SELECT 1 FROM public.bookings
                WHERE customer_id = OLD.id
            ) OR EXISTS (
                SELECT 1 FROM public.invoices
                WHERE customer_id = OLD.id
            ) OR EXISTS (
                SELECT 1 FROM public.customer_payments
                WHERE customer_id = OLD.id
            ) OR EXISTS (
                SELECT 1 FROM public.tickets
                WHERE customer_id = OLD.id
            ) OR EXISTS (
                SELECT 1 FROM public.visas
                WHERE customer_id = OLD.id
            ) OR EXISTS (
                SELECT 1 FROM public.umrah_cases
                WHERE customer_id = OLD.id
            ) THEN
                RAISE EXCEPTION
                'V11 SECURITY: Cannot delete customer with linked records.';
            END IF;

        ELSIF TG_TABLE_NAME = 'bookings' THEN

            IF EXISTS (
                SELECT 1 FROM public.invoices
                WHERE booking_id = OLD.id
            ) OR EXISTS (
                SELECT 1 FROM public.tickets
                WHERE booking_id = OLD.id
            ) OR EXISTS (
                SELECT 1 FROM public.transactions
                WHERE booking_id = OLD.id
            ) THEN
                RAISE EXCEPTION
                'V11 SECURITY: Cannot delete booking with linked records.';
            END IF;

        ELSIF TG_TABLE_NAME = 'suppliers' THEN

            IF EXISTS (
                SELECT 1 FROM public.supplier_bills
                WHERE supplier_id = OLD.id
            ) OR EXISTS (
                SELECT 1 FROM public.supplier_payments
                WHERE supplier_id = OLD.id
            ) THEN
                RAISE EXCEPTION
                'V11 SECURITY: Cannot delete supplier with linked records.';
            END IF;

        ELSIF TG_TABLE_NAME = 'supplier_bills' THEN

            IF EXISTS (
                SELECT 1 FROM public.supplier_payments
                WHERE bill_id = OLD.id
            ) THEN
                RAISE EXCEPTION
                'V11 SECURITY: Cannot delete bill with linked payments.';
            END IF;

        ELSIF TG_TABLE_NAME = 'invoices' THEN

            IF EXISTS (
                SELECT 1 FROM public.customer_payments
                WHERE invoice_id = OLD.id
            ) THEN
                RAISE EXCEPTION
                'V11 SECURITY: Cannot delete invoice with linked payments.';
            END IF;

        END IF;

        RETURN OLD;
    END IF;


    IF TG_OP = 'UPDATE' THEN

        IF NEW.branch_id IS DISTINCT FROM OLD.branch_id THEN

            IF TG_TABLE_NAME = 'customers' THEN
                IF EXISTS (
                    SELECT 1 FROM public.bookings WHERE customer_id = OLD.id
                ) OR EXISTS (
                    SELECT 1 FROM public.invoices WHERE customer_id = OLD.id
                ) OR EXISTS (
                    SELECT 1 FROM public.customer_payments WHERE customer_id = OLD.id
                ) OR EXISTS (
                    SELECT 1 FROM public.tickets WHERE customer_id = OLD.id
                ) OR EXISTS (
                    SELECT 1 FROM public.visas WHERE customer_id = OLD.id
                ) OR EXISTS (
                    SELECT 1 FROM public.umrah_cases WHERE customer_id = OLD.id
                ) THEN
                    RAISE EXCEPTION
                    'V11 SECURITY: Cannot change branch of customer with linked records.';
                END IF;

            ELSIF TG_TABLE_NAME = 'bookings' THEN
                IF EXISTS (
                    SELECT 1 FROM public.invoices WHERE booking_id = OLD.id
                ) OR EXISTS (
                    SELECT 1 FROM public.tickets WHERE booking_id = OLD.id
                ) OR EXISTS (
                    SELECT 1 FROM public.transactions WHERE booking_id = OLD.id
                ) THEN
                    RAISE EXCEPTION
                    'V11 SECURITY: Cannot change branch of linked booking.';
                END IF;

            ELSIF TG_TABLE_NAME = 'suppliers' THEN
                IF EXISTS (
                    SELECT 1 FROM public.supplier_bills WHERE supplier_id = OLD.id
                ) OR EXISTS (
                    SELECT 1 FROM public.supplier_payments WHERE supplier_id = OLD.id
                ) THEN
                    RAISE EXCEPTION
                    'V11 SECURITY: Cannot change branch of linked supplier.';
                END IF;

            ELSIF TG_TABLE_NAME = 'supplier_bills' THEN
                IF EXISTS (
                    SELECT 1 FROM public.supplier_payments WHERE bill_id = OLD.id
                ) THEN
                    RAISE EXCEPTION
                    'V11 SECURITY: Cannot change branch of bill with payments.';
                END IF;

            ELSIF TG_TABLE_NAME = 'invoices' THEN
                IF EXISTS (
                    SELECT 1 FROM public.customer_payments WHERE invoice_id = OLD.id
                ) THEN
                    RAISE EXCEPTION
                    'V11 SECURITY: Cannot change branch of invoice with payments.';
                END IF;
            END IF;
        END IF;

        RETURN NEW;
    END IF;

    RETURN NEW;
END;
$function$
;

CREATE OR REPLACE FUNCTION public.v11_validate_linked_branch_records()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE
    v_branch uuid;
    v_customer uuid;
    v_transfer_amount numeric;
    v_transfer_currency text;
BEGIN
    IF TG_TABLE_NAME = 'bookings' THEN
        IF NEW.customer_id IS NOT NULL THEN
            SELECT branch_id INTO v_branch FROM public.customers WHERE id = NEW.customer_id;
            IF FOUND AND NEW.branch_id IS DISTINCT FROM v_branch THEN
                RAISE EXCEPTION 'V11 SECURITY: Booking and customer must belong to the same branch.';
            END IF;
        END IF;
    ELSIF TG_TABLE_NAME = 'invoices' THEN
        IF NEW.customer_id IS NOT NULL THEN
            SELECT branch_id INTO v_branch FROM public.customers WHERE id = NEW.customer_id;
            IF FOUND AND NEW.branch_id IS DISTINCT FROM v_branch THEN
                RAISE EXCEPTION 'V11 SECURITY: Invoice and customer branch mismatch.';
            END IF;
        END IF;
        IF NEW.booking_id IS NOT NULL THEN
            SELECT branch_id, customer_id INTO v_branch, v_customer FROM public.bookings WHERE id = NEW.booking_id;
            IF FOUND THEN
                IF NEW.branch_id IS DISTINCT FROM v_branch THEN
                    RAISE EXCEPTION 'V11 SECURITY: Invoice and booking branch mismatch.';
                END IF;
                IF NEW.customer_id IS NOT NULL AND v_customer IS NOT NULL AND NEW.customer_id IS DISTINCT FROM v_customer THEN
                    RAISE EXCEPTION 'V11 SECURITY: Invoice customer does not match booking customer.';
                END IF;
            END IF;
        END IF;
    ELSIF TG_TABLE_NAME = 'tickets' THEN
        IF NEW.customer_id IS NOT NULL THEN
            SELECT branch_id INTO v_branch FROM public.customers WHERE id = NEW.customer_id;
            IF FOUND AND NEW.branch_id IS DISTINCT FROM v_branch THEN
                RAISE EXCEPTION 'V11 SECURITY: Ticket and customer branch mismatch.';
            END IF;
        END IF;
        IF NEW.booking_id IS NOT NULL THEN
            SELECT branch_id, customer_id INTO v_branch, v_customer FROM public.bookings WHERE id = NEW.booking_id;
            IF FOUND THEN
                IF NEW.branch_id IS DISTINCT FROM v_branch THEN
                    RAISE EXCEPTION 'V11 SECURITY: Ticket and booking branch mismatch.';
                END IF;
                IF NEW.customer_id IS NOT NULL AND v_customer IS NOT NULL AND NEW.customer_id IS DISTINCT FROM v_customer THEN
                    RAISE EXCEPTION 'V11 SECURITY: Ticket customer does not match booking customer.';
                END IF;
            END IF;
        END IF;
    ELSIF TG_TABLE_NAME = 'visas' THEN
        IF NEW.customer_id IS NOT NULL THEN
            SELECT branch_id INTO v_branch FROM public.customers WHERE id = NEW.customer_id;
            IF FOUND AND NEW.branch_id IS DISTINCT FROM v_branch THEN
                RAISE EXCEPTION 'V11 SECURITY: Visa and customer branch mismatch.';
            END IF;
        END IF;
    ELSIF TG_TABLE_NAME = 'supplier_bills' THEN
        SELECT branch_id INTO v_branch FROM public.suppliers WHERE id = NEW.supplier_id;
        IF FOUND AND NEW.branch_id IS DISTINCT FROM v_branch THEN
            RAISE EXCEPTION 'V11 SECURITY: Supplier bill and supplier branch mismatch.';
        END IF;
    ELSIF TG_TABLE_NAME = 'supplier_payments' THEN
        SELECT branch_id, supplier_id INTO v_branch, v_customer FROM public.supplier_bills WHERE id = NEW.bill_id;
        IF NEW.bill_id IS NOT NULL AND FOUND THEN
            IF NEW.branch_id IS DISTINCT FROM v_branch THEN
                RAISE EXCEPTION 'V11 SECURITY: Supplier payment and bill branch mismatch.';
            END IF;
            IF NEW.supplier_id IS DISTINCT FROM v_customer THEN
                RAISE EXCEPTION 'V11 SECURITY: Payment supplier does not match bill supplier.';
            END IF;
        END IF;
        SELECT branch_id INTO v_branch FROM public.suppliers WHERE id = NEW.supplier_id;
        IF FOUND AND NEW.branch_id IS DISTINCT FROM v_branch THEN
            RAISE EXCEPTION 'V11 SECURITY: Supplier payment and supplier branch mismatch.';
        END IF;
    ELSIF TG_TABLE_NAME = 'customer_payments' THEN
        IF NEW.invoice_id IS NOT NULL THEN
            SELECT branch_id, customer_id INTO v_branch, v_customer FROM public.invoices WHERE id = NEW.invoice_id;
            IF FOUND THEN
                IF NEW.branch_id IS DISTINCT FROM v_branch THEN
                    RAISE EXCEPTION 'V11 SECURITY: Customer payment and invoice branch mismatch.';
                END IF;
                IF NEW.customer_id IS NOT NULL AND v_customer IS NOT NULL AND NEW.customer_id IS DISTINCT FROM v_customer THEN
                    RAISE EXCEPTION 'V11 SECURITY: Payment customer does not match invoice customer.';
                END IF;
            END IF;
        END IF;
        IF NEW.customer_id IS NOT NULL THEN
            SELECT branch_id INTO v_branch FROM public.customers WHERE id = NEW.customer_id;
            IF FOUND AND NEW.branch_id IS DISTINCT FROM v_branch THEN
                RAISE EXCEPTION 'V11 SECURITY: Customer payment and customer branch mismatch.';
            END IF;
        END IF;
    ELSIF TG_TABLE_NAME = 'transactions' THEN
        IF NEW.customer_id IS NOT NULL THEN
            SELECT branch_id INTO v_branch FROM public.customers WHERE id = NEW.customer_id;
            IF FOUND AND NEW.branch_id IS DISTINCT FROM v_branch THEN
                RAISE EXCEPTION 'V11 SECURITY: Transaction and customer branch mismatch.';
            END IF;
        END IF;
        IF NEW.booking_id IS NOT NULL THEN
            SELECT branch_id, customer_id INTO v_branch, v_customer FROM public.bookings WHERE id = NEW.booking_id;
            IF FOUND THEN
                IF NEW.branch_id IS DISTINCT FROM v_branch THEN
                    RAISE EXCEPTION 'V11 SECURITY: Transaction and booking branch mismatch.';
                END IF;
                IF NEW.customer_id IS NOT NULL AND v_customer IS NOT NULL AND NEW.customer_id IS DISTINCT FROM v_customer THEN
                    RAISE EXCEPTION 'V11 SECURITY: Transaction customer does not match booking customer.';
                END IF;
            END IF;
        END IF;
        IF NEW.transfer_id IS NOT NULL THEN
            SELECT
                CASE
                    WHEN lower(NEW.type) = 'expense' THEN from_branch_id
                    WHEN lower(NEW.type) = 'income' THEN to_branch_id
                    ELSE NULL
                END,
                amount,
                currency
            INTO v_branch, v_transfer_amount, v_transfer_currency
            FROM public.branch_transfers
            WHERE id = NEW.transfer_id;
            IF FOUND THEN
                IF v_branch IS NULL OR NEW.branch_id IS DISTINCT FROM v_branch THEN
                    RAISE EXCEPTION 'V11 SECURITY: Transfer transaction has incorrect branch or type.';
                END IF;
                IF NEW.amount IS DISTINCT FROM v_transfer_amount THEN
                    RAISE EXCEPTION 'V11 SECURITY: Transfer transaction amount mismatch.';
                END IF;
                IF NEW.currency IS DISTINCT FROM v_transfer_currency THEN
                    RAISE EXCEPTION 'V11 SECURITY: Transfer transaction currency mismatch.';
                END IF;
            END IF;
        END IF;
    END IF;
    RETURN NEW;
END;
$function$
;

CREATE OR REPLACE FUNCTION public.v11_validate_umrah_customer()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'pg_catalog', 'public'
AS $function$
BEGIN
  IF NEW.customer_id IS NOT NULL AND NOT EXISTS (
    SELECT 1
    FROM public.customers c
    WHERE c.id = NEW.customer_id
      AND c.branch_id = NEW.branch_id
  ) THEN
    RAISE EXCEPTION 'Umrah customer must belong to the same branch';
  END IF;

  RETURN NEW;
END;
$function$
;

CREATE OR REPLACE FUNCTION public.has_branch_access(p_branch_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
  SELECT public.is_owner()
      OR EXISTS (
        SELECT 1
        FROM public.branch_memberships bm
        WHERE bm.branch_id = p_branch_id
          AND bm.user_id = auth.uid()
          AND bm.is_active = true
      );
$function$
;

CREATE OR REPLACE FUNCTION public.restore_v11_branch_transfer_record(p_record jsonb, p_active_branch_id uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
declare
  v_id uuid;
  v_from uuid;
  v_to uuid;
  v_requested_by uuid;
  v_approved_by uuid;
  v_completed_by uuid;
  v_amount numeric;
  v_currency text;
  v_status text;
  v_date date;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if not public.is_owner() then raise exception 'Owner permission required for branch transfer restore'; end if;
  if jsonb_typeof(p_record) <> 'object' then raise exception 'Invalid branch transfer backup record'; end if;
  v_id := (p_record->>'id')::uuid;
  v_from := (p_record->>'from_branch_id')::uuid;
  v_to := (p_record->>'to_branch_id')::uuid;
  v_amount := (p_record->>'amount')::numeric;
  v_currency := upper(coalesce(p_record->>'currency',''));
  v_status := p_record->>'status';
  v_date := (p_record->>'transfer_date')::date;
  v_requested_by := nullif(p_record->>'requested_by','')::uuid;
  v_approved_by := nullif(p_record->>'approved_by','')::uuid;
  v_completed_by := nullif(p_record->>'completed_by','')::uuid;
  if v_id is null or v_from is null or v_to is null or v_from=v_to then raise exception 'Invalid branch transfer identifiers'; end if;
  if p_active_branch_id is null or (v_from<>p_active_branch_id and v_to<>p_active_branch_id) then raise exception 'Transfer does not belong to the selected branch'; end if;
  if not exists(select 1 from public.branches where id=v_from) or not exists(select 1 from public.branches where id=v_to) then raise exception 'One or both transfer branches no longer exist'; end if;
  if v_amount is null or v_amount<=0 or v_currency not in ('PKR','SAR','USD') or v_status not in ('pending','approved','rejected','completed','cancelled') then raise exception 'Invalid branch transfer amount, currency or status'; end if;
  if v_date is null then raise exception 'Transfer date is required'; end if;
  if v_requested_by is null or not exists(select 1 from auth.users where id=v_requested_by) then v_requested_by:=auth.uid(); end if;
  if v_approved_by is not null and not exists(select 1 from auth.users where id=v_approved_by) then v_approved_by:=null; end if;
  if v_completed_by is not null and not exists(select 1 from auth.users where id=v_completed_by) then v_completed_by:=null; end if;
  insert into public.branch_transfers(id,from_branch_id,to_branch_id,amount,currency,transfer_date,status,notes,requested_by,approved_by,completed_by,created_at,updated_at)
  values(v_id,v_from,v_to,v_amount,v_currency,v_date,v_status,nullif(p_record->>'notes',''),v_requested_by,v_approved_by,v_completed_by,coalesce(nullif(p_record->>'created_at','')::timestamptz,now()),coalesce(nullif(p_record->>'updated_at','')::timestamptz,now()))
  on conflict(id) do update set from_branch_id=excluded.from_branch_id,to_branch_id=excluded.to_branch_id,amount=excluded.amount,currency=excluded.currency,transfer_date=excluded.transfer_date,status=excluded.status,notes=excluded.notes,requested_by=excluded.requested_by,approved_by=excluded.approved_by,completed_by=excluded.completed_by,updated_at=excluded.updated_at;
  return v_id;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.v11_approve_branch_transfer(p_transfer_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE
  v_transfer public.branch_transfers%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  SELECT * INTO v_transfer FROM public.branch_transfers WHERE id=p_transfer_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Transfer not found'; END IF;
  IF NOT public.is_owner() AND NOT public.v11_is_manager_for_branch(v_transfer.to_branch_id) THEN
    RAISE EXCEPTION 'Destination branch manager approval required';
  END IF;
  IF v_transfer.status <> 'pending' THEN
    RAISE EXCEPTION 'Only pending transfers can be approved';
  END IF;
  UPDATE public.branch_transfers
  SET status='approved', approved_by=auth.uid(), updated_at=now()
  WHERE id=p_transfer_id;
  RETURN jsonb_build_object('success',true,'transfer_id',p_transfer_id,'status','approved');
END;
$function$
;

CREATE OR REPLACE FUNCTION public.v11_can_manage_branch(p_branch_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
  SELECT public.is_owner()
      OR public.v11_is_manager_for_branch(p_branch_id);
$function$
;

CREATE OR REPLACE FUNCTION public.v11_complete_branch_transfer(p_transfer_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE
  v_transfer public.branch_transfers%ROWTYPE;
  v_expense_id uuid;
  v_income_id uuid;
  v_count integer;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  SELECT * INTO v_transfer FROM public.branch_transfers WHERE id=p_transfer_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Transfer not found'; END IF;
  IF NOT public.is_owner() AND NOT public.v11_is_manager_for_branch(v_transfer.from_branch_id) THEN
    RAISE EXCEPTION 'Source branch manager or owner required';
  END IF;
  IF v_transfer.status <> 'approved' THEN RAISE EXCEPTION 'Transfer must be approved first'; END IF;

  SELECT count(*) INTO v_count FROM public.transactions WHERE transfer_id=p_transfer_id;
  IF v_count <> 0 THEN RAISE EXCEPTION 'Transfer ledger entries already exist'; END IF;

  INSERT INTO public.transactions(
    type,category,description,amount,transaction_date,currency,branch_id,transfer_id
  )
  VALUES(
    'Expense','Branch Transfer','Transfer sent to branch '||v_transfer.to_branch_id::text,
    v_transfer.amount,v_transfer.transfer_date,v_transfer.currency,v_transfer.from_branch_id,p_transfer_id
  ) RETURNING id INTO v_expense_id;

  INSERT INTO public.transactions(
    type,category,description,amount,transaction_date,currency,branch_id,transfer_id
  )
  VALUES(
    'Income','Branch Transfer','Transfer received from branch '||v_transfer.from_branch_id::text,
    v_transfer.amount,v_transfer.transfer_date,v_transfer.currency,v_transfer.to_branch_id,p_transfer_id
  ) RETURNING id INTO v_income_id;

  UPDATE public.branch_transfers
  SET status='completed',completed_by=auth.uid(),updated_at=now()
  WHERE id=p_transfer_id;

  RETURN jsonb_build_object(
    'success',true,'transfer_id',p_transfer_id,
    'expense_transaction_id',v_expense_id,'income_transaction_id',v_income_id,'status','completed'
  );
END;
$function$
;

CREATE OR REPLACE FUNCTION public.v11_has_permission(p_branch_id uuid, p_module text, p_action text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
declare
  v_role text;
  v_value text;
begin
  if auth.uid() is null then return false; end if;
  if public.is_owner() then return true; end if;
  select bm.role into v_role
  from public.branch_memberships bm
  where bm.branch_id=p_branch_id and bm.user_id=auth.uid() and bm.is_active=true
  limit 1;
  if v_role is null then return false; end if;
  select bmp.permissions #>> array[p_module,p_action]
    into v_value
  from public.branch_member_permissions bmp
  where bmp.branch_id=p_branch_id and bmp.user_id=auth.uid()
  limit 1;
  if v_value is not null then return v_value = 'true'; end if;
  if v_role='manager' then return true; end if;
  if v_role='staff' then
    return p_module in ('customers','bookings','tickets','visas','umrah_cases')
      and p_action in ('view','add','edit');
  end if;
  return false;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.v11_protect_booking_financials()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
BEGIN
  IF public.v11_is_staff_for_branch(NEW.branch_id) THEN
    IF TG_OP = 'INSERT' THEN
      NEW.total := 0;
      NEW.paid := 0;
    ELSE
      IF NEW.total IS DISTINCT FROM OLD.total
         OR NEW.paid IS DISTINCT FROM OLD.paid THEN
        RAISE EXCEPTION 'Staff cannot change booking financial amounts';
      END IF;
    END IF;
  END IF;

  RETURN NEW;
END;
$function$
;

CREATE OR REPLACE FUNCTION public.v11_protect_umrah_financials()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
BEGIN
  IF public.v11_is_staff_for_branch(NEW.branch_id) THEN
    IF TG_OP = 'INSERT' THEN
      NEW.amount := 0;
      NEW.paid := 0;
    ELSE
      IF NEW.amount IS DISTINCT FROM OLD.amount
         OR NEW.paid IS DISTINCT FROM OLD.paid
         OR NEW.currency IS DISTINCT FROM OLD.currency THEN
        RAISE EXCEPTION 'Staff cannot change Umrah financial records';
      END IF;
    END IF;
  END IF;

  RETURN NEW;
END;
$function$
;

CREATE OR REPLACE FUNCTION public.create_cashbook_entry(p_branch_id uuid, p_entry_type text, p_amount numeric, p_currency text, p_date date, p_description text, p_category text, p_account_type text, p_account_name text, p_payment_method text, p_reference text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
declare v_id uuid;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if not public.v11_has_permission(p_branch_id,'cashbook','add') then raise exception 'Cashbook add permission required'; end if;
  if p_entry_type not in ('Income','Expense') then raise exception 'Invalid cashbook entry type'; end if;
  if p_amount is null or p_amount <= 0 then raise exception 'Amount must be greater than zero'; end if;
  if p_currency not in ('PKR','SAR','USD') then raise exception 'Invalid currency'; end if;
  if p_account_type not in ('cash','bank') then raise exception 'Invalid account type'; end if;
  if coalesce(trim(p_description),'') = '' then raise exception 'Description is required'; end if;
  if p_account_type='bank' and coalesce(trim(p_account_name),'')='' then raise exception 'Bank account name is required'; end if;
  insert into public.transactions(type,amount,currency,transaction_date,description,category,branch_id,account_type,account_name,payment_method,reference)
  values (p_entry_type,p_amount,p_currency,coalesce(p_date,current_date),trim(p_description),nullif(trim(p_category),''),p_branch_id,p_account_type,coalesce(nullif(trim(p_account_name),''),'Cash in Hand'),nullif(trim(p_payment_method),''),nullif(trim(p_reference),''))
  returning id into v_id;
  return v_id;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.create_cashbook_transfer(p_branch_id uuid, p_date date, p_amount numeric, p_currency text, p_from_type text, p_from_name text, p_to_type text, p_to_name text, p_reference text, p_notes text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
declare v_id uuid; v_from_name text; v_to_name text;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if not public.v11_has_permission(p_branch_id,'cashbook','add') then raise exception 'Cashbook add permission required'; end if;
  if p_amount is null or p_amount <= 0 then raise exception 'Amount must be greater than zero'; end if;
  if p_currency not in ('PKR','SAR','USD') then raise exception 'Invalid currency'; end if;
  if p_from_type not in ('cash','bank') or p_to_type not in ('cash','bank') then raise exception 'Invalid account type'; end if;
  v_from_name:=case when p_from_type='cash' then 'Cash in Hand' else nullif(trim(p_from_name),'') end;
  v_to_name:=case when p_to_type='cash' then 'Cash in Hand' else nullif(trim(p_to_name),'') end;
  if v_from_name is null or v_to_name is null then raise exception 'Bank account names are required'; end if;
  if p_from_type=p_to_type and lower(v_from_name)=lower(v_to_name) then raise exception 'Choose two different accounts'; end if;
  insert into public.cashbook_transfers(branch_id,transfer_date,amount,currency,from_account_type,from_account_name,to_account_type,to_account_name,reference,notes,created_by)
  values(p_branch_id,coalesce(p_date,current_date),p_amount,p_currency,p_from_type,v_from_name,p_to_type,v_to_name,nullif(trim(p_reference),''),nullif(trim(p_notes),''),auth.uid())
  returning id into v_id;
  insert into public.transactions(type,amount,currency,transaction_date,description,category,branch_id,account_type,account_name,reference,cashbook_transfer_id)
  values('Expense',p_amount,p_currency,coalesce(p_date,current_date),'Transfer to '||v_to_name,'Cash/Bank Transfer',p_branch_id,p_from_type,v_from_name,nullif(trim(p_reference),''),v_id);
  insert into public.transactions(type,amount,currency,transaction_date,description,category,branch_id,account_type,account_name,reference,cashbook_transfer_id)
  values('Income',p_amount,p_currency,coalesce(p_date,current_date),'Transfer from '||v_from_name,'Cash/Bank Transfer',p_branch_id,p_to_type,v_to_name,nullif(trim(p_reference),''),v_id);
  return v_id;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.create_supplier_bill(p_supplier_id uuid, p_bill_no text, p_bill_date date, p_amount numeric, p_currency text, p_notes text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE
  v_bill_id uuid;
  v_currency text;
  v_branch_id uuid;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  SELECT branch_id INTO v_branch_id
  FROM public.suppliers WHERE id = p_supplier_id;

  IF NOT FOUND THEN RAISE EXCEPTION 'Supplier not found'; END IF;
  IF NOT public.v11_has_permission(v_branch_id, 'supplier_bills', 'add') THEN
    RAISE EXCEPTION 'Manager or owner access required';
  END IF;
  IF p_amount IS NULL OR p_amount <= 0 THEN
    RAISE EXCEPTION 'Bill amount must be greater than zero';
  END IF;

  v_currency := upper(trim(COALESCE(p_currency, 'PKR')));
  IF v_currency NOT IN ('PKR','SAR','USD') THEN
    RAISE EXCEPTION 'Unsupported currency';
  END IF;

  INSERT INTO public.supplier_bills (
    supplier_id, branch_id, bill_no, bill_type, bill_date,
    total_amount, paid_amount, currency, status, notes, created_by
  )
  VALUES (
    p_supplier_id, v_branch_id, NULLIF(trim(p_bill_no), ''), 'regular',
    COALESCE(p_bill_date, CURRENT_DATE), p_amount, 0, v_currency,
    'Pending', NULLIF(trim(p_notes), ''), auth.uid()
  )
  RETURNING id INTO v_bill_id;

  RETURN jsonb_build_object('success', true, 'bill_id', v_bill_id, 'branch_id', v_branch_id);
END;
$function$
;

CREATE OR REPLACE FUNCTION public.create_v11_voucher(p_branch_id uuid, p_voucher_type text, p_voucher_date date, p_amount numeric, p_currency text, p_party_name text, p_narration text, p_debit_account text, p_credit_account text, p_payment_method text, p_reference text)
 RETURNS vouchers
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
declare
  v_row public.vouchers;
  v_tx_id uuid;
  v_tx_type text;
begin
  if auth.uid() is null then
    raise exception 'Authentication required';
  end if;
  if not public.v11_has_permission(p_branch_id, 'vouchers', 'add') then
    raise exception 'You do not have permission to create vouchers';
  end if;
  if p_voucher_type not in ('Payment Voucher','Receipt Voucher','Journal Voucher','Expense Voucher') then
    raise exception 'Invalid voucher type';
  end if;
  if p_amount is null or p_amount <= 0 then raise exception 'Amount must be greater than zero'; end if;
  if p_currency not in ('PKR','SAR','USD') then raise exception 'Invalid currency'; end if;
  if nullif(trim(p_narration),'') is null then raise exception 'Narration is required'; end if;
  if p_voucher_type = 'Journal Voucher' and (nullif(trim(p_debit_account),'') is null or nullif(trim(p_credit_account),'') is null or trim(p_debit_account)=trim(p_credit_account)) then
    raise exception 'Journal voucher requires different debit and credit accounts';
  end if;

  if p_voucher_type in ('Payment Voucher','Expense Voucher') then v_tx_type := 'Expense';
  elsif p_voucher_type = 'Receipt Voucher' then v_tx_type := 'Income';
  end if;

  if v_tx_type is not null then
    insert into public.transactions(type,category,description,amount,transaction_date,currency,branch_id)
    values (v_tx_type, p_voucher_type, coalesce(nullif(trim(p_party_name),'' ) || ' — ','') || trim(p_narration), p_amount, coalesce(p_voucher_date,current_date), p_currency, p_branch_id)
    returning id into v_tx_id;
  end if;

  insert into public.vouchers(branch_id,voucher_no,voucher_type,voucher_date,amount,currency,party_name,narration,debit_account,credit_account,payment_method,reference,transaction_id,created_by)
  values (p_branch_id,'PENDING',p_voucher_type,coalesce(p_voucher_date,current_date),p_amount,p_currency,nullif(trim(p_party_name),''),trim(p_narration),nullif(trim(p_debit_account),''),nullif(trim(p_credit_account),''),nullif(trim(p_payment_method),''),nullif(trim(p_reference),''),v_tx_id,auth.uid())
  returning * into v_row;
  return v_row;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.pay_supplier_bill(p_bill_id uuid, p_amount numeric, p_payment_date date, p_payment_method text, p_reference text, p_notes text, p_request_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE
  v_bill public.supplier_bills%ROWTYPE;
  v_existing public.supplier_payments%ROWTYPE;
  v_transaction_id uuid;
  v_payment_id uuid;
  v_balance numeric;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;
  IF p_request_id IS NULL THEN RAISE EXCEPTION 'Payment request ID required'; END IF;
  IF p_amount IS NULL OR p_amount <= 0 THEN
    RAISE EXCEPTION 'Payment amount must be greater than zero';
  END IF;

  PERFORM pg_advisory_xact_lock(hashtextextended(p_request_id::text, 0));
  SELECT * INTO v_existing FROM public.supplier_payments
  WHERE idempotency_key = p_request_id;

  IF FOUND THEN
    IF NOT public.v11_has_permission(v_existing.branch_id, 'supplier_payments', 'add') THEN
      RAISE EXCEPTION 'Branch access denied';
    END IF;
    RETURN jsonb_build_object(
      'payment_id', v_existing.id, 'transaction_id', v_existing.transaction_id, 'duplicate', true
    );
  END IF;

  SELECT * INTO v_bill FROM public.supplier_bills WHERE id = p_bill_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Supplier bill not found'; END IF;
  IF NOT public.v11_has_permission(v_bill.branch_id, 'supplier_payments', 'add') THEN
    RAISE EXCEPTION 'Manager or owner access required';
  END IF;
  IF upper(coalesce(v_bill.currency, '')) NOT IN ('PKR','SAR','USD') THEN
    RAISE EXCEPTION 'Unsupported bill currency';
  END IF;

  v_balance := v_bill.total_amount - v_bill.paid_amount;
  IF p_amount > v_balance THEN RAISE EXCEPTION 'Payment exceeds outstanding balance'; END IF;

  INSERT INTO public.transactions (
    type, category, description, amount, transaction_date, currency, branch_id, transfer_id
  )
  VALUES (
    'Expense', 'Supplier Payment',
    'Payment for supplier bill ' || COALESCE(v_bill.bill_no, v_bill.id::text),
    p_amount, COALESCE(p_payment_date, CURRENT_DATE), upper(v_bill.currency), v_bill.branch_id, NULL
  )
  RETURNING id INTO v_transaction_id;

  INSERT INTO public.supplier_payments (
    supplier_id, bill_id, amount, currency, payment_date, payment_method,
    reference, notes, transaction_id, created_by, idempotency_key, branch_id
  )
  VALUES (
    v_bill.supplier_id, v_bill.id, p_amount, upper(v_bill.currency),
    COALESCE(p_payment_date, CURRENT_DATE), NULLIF(trim(p_payment_method), ''),
    NULLIF(trim(p_reference), ''), NULLIF(trim(p_notes), ''),
    v_transaction_id, auth.uid(), p_request_id, v_bill.branch_id
  )
  RETURNING id INTO v_payment_id;

  UPDATE public.supplier_bills
  SET paid_amount = paid_amount + p_amount,
      status = CASE
        WHEN paid_amount + p_amount >= total_amount THEN 'Paid'
        WHEN paid_amount + p_amount > 0 THEN 'Partial'
        ELSE 'Pending'
      END
  WHERE id = v_bill.id;

  RETURN jsonb_build_object(
    'payment_id', v_payment_id, 'transaction_id', v_transaction_id, 'duplicate', false
  );
END;
$function$
;

CREATE OR REPLACE FUNCTION public.receive_customer_payment(p_invoice_id uuid, p_amount numeric, p_payment_date date, p_payment_method text, p_reference text, p_notes text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE
  v_invoice public.invoices%ROWTYPE;
  v_transaction_id uuid;
  v_payment_id uuid;
  v_balance numeric;
  v_new_paid numeric;
BEGIN
  IF p_amount IS NULL OR p_amount <= 0 THEN
    RAISE EXCEPTION 'Payment amount must be greater than zero';
  END IF;

  SELECT *
  INTO v_invoice
  FROM public.invoices
  WHERE id = p_invoice_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Invoice not found';
  END IF;

  IF NOT public.v11_has_permission(v_invoice.branch_id, 'customer_payments', 'add') THEN
    RAISE EXCEPTION 'Manager or owner access required';
  END IF;

  v_balance :=
    COALESCE(v_invoice.amount, 0) -
    COALESCE(v_invoice.paid, 0);

  IF p_amount > v_balance THEN
    RAISE EXCEPTION 'Payment exceeds outstanding balance';
  END IF;

  v_new_paid := COALESCE(v_invoice.paid, 0) + p_amount;

  INSERT INTO public.transactions (
    type, category, description, amount,
    customer_id, booking_id, transaction_date,
    currency, branch_id
  )
  VALUES (
    'Income',
    'Customer Payment',
    'Payment received for invoice ' || v_invoice.invoice_no,
    p_amount,
    v_invoice.customer_id,
    v_invoice.booking_id,
    COALESCE(p_payment_date, CURRENT_DATE),
    COALESCE(v_invoice.currency, 'PKR'),
    v_invoice.branch_id
  )
  RETURNING id INTO v_transaction_id;

  UPDATE public.invoices
  SET paid = v_new_paid,
      status = CASE
        WHEN v_new_paid >= COALESCE(v_invoice.amount, 0) THEN 'Paid'
        WHEN v_new_paid > 0 THEN 'Partial'
        ELSE 'Pending'
      END
  WHERE id = p_invoice_id;

  INSERT INTO public.customer_payments (
    customer_id, invoice_id, amount, currency,
    payment_date, payment_method, reference,
    notes, transaction_id, created_by, branch_id
  )
  VALUES (
    v_invoice.customer_id,
    p_invoice_id,
    p_amount,
    COALESCE(v_invoice.currency, 'PKR'),
    COALESCE(p_payment_date, CURRENT_DATE),
    NULLIF(trim(COALESCE(p_payment_method, '')), ''),
    NULLIF(trim(COALESCE(p_reference, '')), ''),
    NULLIF(trim(COALESCE(p_notes, '')), ''),
    v_transaction_id,
    auth.uid(),
    v_invoice.branch_id
  )
  RETURNING id INTO v_payment_id;

  RETURN jsonb_build_object(
    'payment_id', v_payment_id,
    'transaction_id', v_transaction_id
  );
END;
$function$
;

CREATE OR REPLACE FUNCTION public.refund_customer_payment(p_payment_id uuid, p_amount numeric, p_refund_date date, p_payment_method text, p_reference text, p_notes text, p_request_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
declare
  v_payment public.customer_payments%rowtype;
  v_invoice public.invoices%rowtype;
  v_refunded numeric(14,2);
  v_transaction_id uuid;
  v_refund_id uuid;
  v_currency text;
  v_existing_branch uuid;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if p_request_id is null then raise exception 'Refund request ID required'; end if;
  if p_amount is null or p_amount <= 0 then raise exception 'Refund amount must be greater than zero'; end if;
  if p_amount <> round(p_amount,2) then raise exception 'Refund amount supports at most two decimal places'; end if;

  perform pg_advisory_xact_lock(hashtextextended(p_request_id::text, 0));
  select id, branch_id into v_refund_id, v_existing_branch
    from public.customer_refunds where idempotency_key = p_request_id;
  if found then
    if not public.v11_has_permission(v_existing_branch, 'customer_refunds', 'add') then raise exception 'Branch access denied'; end if;
    return jsonb_build_object('refund_id',v_refund_id,'duplicate',true);
  end if;

  select * into v_payment from public.customer_payments
    where id = p_payment_id for update;
  if not found then raise exception 'Customer payment not found'; end if;
  if not public.v11_has_permission(v_payment.branch_id, 'customer_refunds', 'add') then
    raise exception 'Manager or owner access required';
  end if;

  select * into v_invoice from public.invoices
    where id = v_payment.invoice_id for update;
  if not found then raise exception 'Related invoice not found'; end if;

  select coalesce(sum(amount),0) into v_refunded
    from public.customer_refunds where payment_id = p_payment_id;
  if p_amount > (v_payment.amount - v_refunded) then
    raise exception 'Refund exceeds the unrefunded amount of this payment';
  end if;
  if p_amount > coalesce(v_invoice.paid,0) then
    raise exception 'Refund exceeds the invoice paid balance';
  end if;

  v_currency := upper(coalesce(v_payment.currency,'PKR'));
  if v_currency not in ('PKR','SAR','USD') then raise exception 'Unsupported currency'; end if;

  insert into public.transactions(type,category,description,amount,customer_id,booking_id,transaction_date,currency,branch_id)
  values ('Expense','Customer Refund','Refund for invoice '||coalesce(v_invoice.invoice_no,v_invoice.id::text),
    p_amount,v_payment.customer_id,v_invoice.booking_id,coalesce(p_refund_date,current_date),v_currency,v_payment.branch_id)
  returning id into v_transaction_id;

  insert into public.customer_refunds(customer_id,invoice_id,payment_id,amount,currency,refund_date,
    payment_method,reference,notes,transaction_id,idempotency_key,branch_id,created_by)
  values (v_payment.customer_id,v_payment.invoice_id,v_payment.id,p_amount,v_currency,
    coalesce(p_refund_date,current_date),nullif(trim(coalesce(p_payment_method,'')), ''),
    nullif(trim(coalesce(p_reference,'')), ''),nullif(trim(coalesce(p_notes,'')), ''),
    v_transaction_id,p_request_id,v_payment.branch_id,auth.uid())
  returning id into v_refund_id;

  update public.invoices
    set paid = greatest(0,coalesce(paid,0)-p_amount),
        status = case
          when greatest(0,coalesce(paid,0)-p_amount) >= coalesce(amount,0) then 'Paid'
          when greatest(0,coalesce(paid,0)-p_amount) > 0 then 'Partial'
          else 'Pending'
        end
    where id = v_invoice.id;

  return jsonb_build_object('refund_id',v_refund_id,'transaction_id',v_transaction_id,'duplicate',false);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.restore_customer_refund_record(p_record jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
declare
  v_id uuid := nullif(p_record->>'id','')::uuid;
  v_payment_id uuid := nullif(p_record->>'payment_id','')::uuid;
  v_invoice_id uuid := nullif(p_record->>'invoice_id','')::uuid;
  v_transaction_id uuid := nullif(p_record->>'transaction_id','')::uuid;
  v_branch_id uuid := nullif(p_record->>'branch_id','')::uuid;
  v_customer_id uuid := nullif(p_record->>'customer_id','')::uuid;
  v_request_id uuid := nullif(p_record->>'idempotency_key','')::uuid;
  v_amount numeric := nullif(p_record->>'amount','')::numeric;
  v_currency text := upper(coalesce(p_record->>'currency','PKR'));
  v_payment public.customer_payments%rowtype;
  v_invoice public.invoices%rowtype;
  v_tx public.transactions%rowtype;
  v_existing_branch uuid;
  v_refunded numeric;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if v_id is null or v_payment_id is null or v_invoice_id is null or
     v_transaction_id is null or v_branch_id is null or
     v_customer_id is null or v_request_id is null or
     v_amount is null or v_amount <= 0 or v_amount <> round(v_amount,2) then
    raise exception 'Backup refund record is incomplete';
  end if;
  if v_currency not in ('PKR','SAR','USD') then raise exception 'Unsupported currency'; end if;
  if not public.v11_can_manage_branch(v_branch_id) then raise exception 'Manager or owner access required'; end if;

  select branch_id into v_existing_branch from public.customer_refunds
    where id = v_id or idempotency_key = v_request_id limit 1;
  if found then
    if v_existing_branch <> v_branch_id then raise exception 'Refund ID belongs to another branch'; end if;
    return jsonb_build_object('restored',false,'duplicate',true);
  end if;

  select * into v_payment from public.customer_payments where id=v_payment_id;
  if not found or v_payment.invoice_id<>v_invoice_id or
     v_payment.customer_id<>v_customer_id or v_payment.branch_id<>v_branch_id or
     upper(coalesce(v_payment.currency,'PKR'))<>v_currency then
    raise exception 'Refund does not match its original payment';
  end if;
  select * into v_invoice from public.invoices where id=v_invoice_id;
  if not found or v_invoice.branch_id<>v_branch_id or v_invoice.customer_id<>v_customer_id then
    raise exception 'Refund does not match its invoice';
  end if;
  select * into v_tx from public.transactions where id=v_transaction_id;
  if not found or v_tx.branch_id<>v_branch_id or lower(v_tx.type)<>'expense' or
     v_tx.category<>'Customer Refund' or v_tx.amount<>v_amount or
     upper(coalesce(v_tx.currency,'PKR'))<>v_currency then
    raise exception 'Refund transaction does not match the backup record';
  end if;

  select coalesce(sum(amount),0) into v_refunded
    from public.customer_refunds where payment_id=v_payment_id;
  if v_refunded+v_amount>v_payment.amount then
    raise exception 'Restored refunds exceed the original payment';
  end if;

  insert into public.customer_refunds(
    id,customer_id,invoice_id,payment_id,amount,currency,refund_date,
    payment_method,reference,notes,transaction_id,idempotency_key,branch_id,created_by,created_at
  ) values (
    v_id,v_customer_id,v_invoice_id,v_payment_id,v_amount,v_currency,
    coalesce(nullif(p_record->>'refund_date','')::date,current_date),
    nullif(p_record->>'payment_method',''),nullif(p_record->>'reference',''),
    nullif(p_record->>'notes',''),v_transaction_id,v_request_id,v_branch_id,
    nullif(p_record->>'created_by','')::uuid,
    coalesce(nullif(p_record->>'created_at','')::timestamptz,now())
  );
  return jsonb_build_object('restored',true,'duplicate',false);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.restore_v11_voucher_record(p_record jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
declare
  v_id uuid;
  v_branch uuid;
  v_type text;
  v_amount numeric;
  v_currency text;
  v_tx_id uuid;
  v_tx_type text;
  v_tx_amount numeric;
  v_tx_currency text;
  v_tx_branch uuid;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if jsonb_typeof(p_record) <> 'object' then raise exception 'Invalid voucher backup record'; end if;
  v_id := (p_record->>'id')::uuid;
  v_branch := (p_record->>'branch_id')::uuid;
  v_type := p_record->>'voucher_type';
  v_amount := (p_record->>'amount')::numeric;
  v_currency := p_record->>'currency';
  v_tx_id := nullif(p_record->>'transaction_id','')::uuid;
  if v_id is null or v_branch is null or not public.v11_has_permission(v_branch,'vouchers','add') then
    raise exception 'Voucher restore permission denied';
  end if;
  if v_type not in ('Payment Voucher','Receipt Voucher','Journal Voucher','Expense Voucher') or v_amount is null or v_amount<=0 or v_currency not in ('PKR','SAR','USD') then
    raise exception 'Invalid voucher backup data';
  end if;
  if nullif(trim(p_record->>'voucher_no'),'') is null or nullif(trim(p_record->>'narration'),'') is null then
    raise exception 'Voucher number and narration are required';
  end if;
  if v_type='Journal Voucher' then
    if v_tx_id is not null or nullif(trim(p_record->>'debit_account'),'') is null or nullif(trim(p_record->>'credit_account'),'') is null or trim(p_record->>'debit_account')=trim(p_record->>'credit_account') then
      raise exception 'Invalid journal voucher backup record';
    end if;
  else
    if v_tx_id is null then raise exception 'Accounting transaction is missing from voucher backup'; end if;
    select type,amount,currency,branch_id into v_tx_type,v_tx_amount,v_tx_currency,v_tx_branch
      from public.transactions where id=v_tx_id;
    if not found or v_tx_branch<>v_branch or v_tx_amount<>v_amount or v_tx_currency<>v_currency then
      raise exception 'Linked accounting transaction does not match voucher';
    end if;
    if (v_type='Receipt Voucher' and v_tx_type<>'Income') or (v_type in ('Payment Voucher','Expense Voucher') and v_tx_type<>'Expense') then
      raise exception 'Linked accounting transaction type does not match voucher';
    end if;
  end if;

  perform set_config('app.voucher_restore','on',true);
  insert into public.vouchers(id,branch_id,voucher_no,voucher_type,voucher_date,amount,currency,party_name,narration,debit_account,credit_account,payment_method,reference,transaction_id,created_by,created_at)
  values(v_id,v_branch,p_record->>'voucher_no',v_type,(p_record->>'voucher_date')::date,v_amount,v_currency,nullif(p_record->>'party_name',''),p_record->>'narration',nullif(p_record->>'debit_account',''),nullif(p_record->>'credit_account',''),nullif(p_record->>'payment_method',''),nullif(p_record->>'reference',''),v_tx_id,auth.uid(),coalesce((p_record->>'created_at')::timestamptz,now()))
  on conflict(id) do update set
    voucher_no=excluded.voucher_no,voucher_type=excluded.voucher_type,voucher_date=excluded.voucher_date,
    amount=excluded.amount,currency=excluded.currency,party_name=excluded.party_name,narration=excluded.narration,
    debit_account=excluded.debit_account,credit_account=excluded.credit_account,payment_method=excluded.payment_method,
    reference=excluded.reference,transaction_id=excluded.transaction_id;
  return v_id;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.v11_enforce_branch_id()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE
  v_branch_id uuid;
  v_count integer;
BEGIN
  IF TG_OP = 'UPDATE' AND NEW.branch_id IS DISTINCT FROM OLD.branch_id THEN
    RAISE EXCEPTION 'Changing record branch is not allowed';
  END IF;

  IF public.is_owner() THEN
    IF NEW.branch_id IS NULL THEN
      SELECT b.id INTO v_branch_id
      FROM public.branches b
      WHERE b.is_main = true AND b.is_active = true
      ORDER BY b.created_at
      LIMIT 1;
      IF v_branch_id IS NULL THEN
        RAISE EXCEPTION 'No active main branch is configured';
      END IF;
      NEW.branch_id := v_branch_id;
    END IF;
    RETURN NEW;
  END IF;

  IF NEW.branch_id IS NULL THEN
    SELECT COUNT(*) INTO v_count
    FROM public.branch_memberships bm
    WHERE bm.user_id = auth.uid() AND bm.is_active = true;

    IF v_count = 1 THEN
      SELECT bm.branch_id INTO v_branch_id
      FROM public.branch_memberships bm
      WHERE bm.user_id = auth.uid() AND bm.is_active = true
      LIMIT 1;
    END IF;

    IF v_count <> 1 THEN
      RAISE EXCEPTION 'Select an active branch membership';
    END IF;
    NEW.branch_id := v_branch_id;
  END IF;

  IF NOT public.has_branch_access(NEW.branch_id) THEN
    RAISE EXCEPTION 'You do not have access to this branch';
  END IF;
  RETURN NEW;
END;
$function$
;

CREATE OR REPLACE FUNCTION public.v11_request_branch_transfer(p_from_branch_id uuid, p_to_branch_id uuid, p_amount numeric, p_currency text, p_transfer_date date, p_notes text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
declare v_id uuid; v_currency text;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if p_from_branch_id is null or p_to_branch_id is null or p_from_branch_id=p_to_branch_id then
    raise exception 'Invalid transfer branches';
  end if;
  if not public.v11_can_manage_branch(p_from_branch_id) then
    raise exception 'Source branch manager or owner required';
  end if;
  if not exists(select 1 from public.branches where id=p_to_branch_id and is_active=true) then
    raise exception 'Destination branch is not active';
  end if;
  if p_amount is null or p_amount<=0 then raise exception 'Transfer amount must be greater than zero'; end if;
  v_currency:=upper(trim(coalesce(p_currency,'PKR')));
  if v_currency not in ('PKR','SAR','USD') then raise exception 'Unsupported currency'; end if;
  insert into public.branch_transfers(from_branch_id,to_branch_id,amount,currency,transfer_date,status,notes,requested_by)
  values(p_from_branch_id,p_to_branch_id,p_amount,v_currency,coalesce(p_transfer_date,current_date),
    'pending',nullif(trim(p_notes),''),auth.uid())
  returning id into v_id;
  return jsonb_build_object('success',true,'transfer_id',v_id,'status','pending');
end;
$function$
;

CREATE OR REPLACE FUNCTION public.receive_customer_payment(p_invoice_id uuid, p_amount numeric, p_payment_date date, p_payment_method text, p_reference text, p_notes text, p_request_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
declare
  v_invoice public.invoices%rowtype;
  v_existing public.customer_payments%rowtype;
  v_transaction_id uuid;
  v_payment_id uuid;
  v_balance numeric;
  v_new_paid numeric;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if p_request_id is null then raise exception 'Payment request ID required'; end if;
  if p_amount is null or p_amount <= 0 then raise exception 'Payment amount must be greater than zero'; end if;
  if p_amount <> round(p_amount,2) then raise exception 'Payment amount supports at most two decimal places'; end if;

  perform pg_advisory_xact_lock(hashtextextended(p_request_id::text, 0));
  select * into v_existing from public.customer_payments
    where idempotency_key = p_request_id;
  if found then
    if not public.v11_has_permission(v_existing.branch_id, 'customer_payments', 'add') then raise exception 'Branch access denied'; end if;
    return jsonb_build_object('payment_id',v_existing.id,'transaction_id',v_existing.transaction_id,'duplicate',true);
  end if;

  select * into v_invoice from public.invoices where id=p_invoice_id for update;
  if not found then raise exception 'Invoice not found'; end if;
  if not public.v11_has_permission(v_invoice.branch_id, 'customer_payments', 'add') then raise exception 'Customer payment permission required'; end if;

  v_balance := coalesce(v_invoice.amount,0)-coalesce(v_invoice.paid,0);
  if p_amount > v_balance then raise exception 'Payment exceeds outstanding balance'; end if;
  v_new_paid := coalesce(v_invoice.paid,0)+p_amount;

  insert into public.transactions(type,category,description,amount,customer_id,booking_id,transaction_date,currency,branch_id)
  values ('Income','Customer Payment','Payment received for invoice '||v_invoice.invoice_no,
    p_amount,v_invoice.customer_id,v_invoice.booking_id,coalesce(p_payment_date,current_date),
    coalesce(v_invoice.currency,'PKR'),v_invoice.branch_id)
  returning id into v_transaction_id;

  update public.invoices
    set paid=v_new_paid,
        status=case when v_new_paid>=coalesce(v_invoice.amount,0) then 'Paid'
                    when v_new_paid>0 then 'Partial' else 'Pending' end
    where id=p_invoice_id;

  insert into public.customer_payments(customer_id,invoice_id,amount,currency,payment_date,
    payment_method,reference,notes,transaction_id,created_by,branch_id,idempotency_key)
  values (v_invoice.customer_id,p_invoice_id,p_amount,coalesce(v_invoice.currency,'PKR'),
    coalesce(p_payment_date,current_date),nullif(trim(coalesce(p_payment_method,'')),''),
    nullif(trim(coalesce(p_reference,'')),''),nullif(trim(coalesce(p_notes,'')),''),
    v_transaction_id,auth.uid(),v_invoice.branch_id,p_request_id)
  returning id into v_payment_id;

  return jsonb_build_object('payment_id',v_payment_id,'transaction_id',v_transaction_id,'duplicate',false);
end;
$function$
;

CREATE OR REPLACE VIEW public."supplier_ledger_summary" WITH (security_invoker=true) AS  SELECT s.id AS supplier_id,
    s.name AS supplier_name,
    s.phone,
    s.service,
    COALESCE(b.currency, 'PKR'::text) AS currency,
    COALESCE(sum(b.total_amount), (0)::numeric) AS total_bills,
    COALESCE(sum(b.paid_amount), (0)::numeric) AS total_paid,
    COALESCE(sum((b.total_amount - b.paid_amount)), (0)::numeric) AS outstanding_balance,
    count(b.id) AS total_bill_count
   FROM (suppliers s
     LEFT JOIN supplier_bills b ON ((b.supplier_id = s.id)))
  GROUP BY s.id, s.name, s.phone, s.service, COALESCE(b.currency, 'PKR'::text);;
CREATE OR REPLACE VIEW public."supplier_payment_statement" WITH (security_invoker=true) AS  SELECT b.supplier_id,
    s.name AS supplier_name,
    b.id AS bill_id,
    b.bill_no,
    b.bill_date AS entry_date,
    'BILL'::text AS entry_type,
    b.total_amount AS debit,
    (0)::numeric AS credit,
    b.currency,
    b.notes
   FROM (supplier_bills b
     JOIN suppliers s ON ((s.id = b.supplier_id)))
UNION ALL
 SELECT p.supplier_id,
    s.name AS supplier_name,
    p.bill_id,
    b.bill_no,
    p.payment_date AS entry_date,
    'PAYMENT'::text AS entry_type,
    (0)::numeric AS debit,
    p.amount AS credit,
    p.currency,
    p.notes
   FROM ((supplier_payments p
     JOIN suppliers s ON ((s.id = p.supplier_id)))
     JOIN supplier_bills b ON ((b.id = p.bill_id)));;
CREATE INDEX backup_history_branch_created_idx ON public.backup_history USING btree (branch_id, created_at DESC);
CREATE INDEX backup_history_created_by_idx ON public.backup_history USING btree (created_by);
CREATE INDEX bookings_branch_id_idx ON public.bookings USING btree (branch_id);
CREATE INDEX bookings_customer_id_idx ON public.bookings USING btree (customer_id);
CREATE INDEX branch_member_permissions_updated_by_idx ON public.branch_member_permissions USING btree (updated_by);
CREATE INDEX branch_member_permissions_user_branch_idx ON public.branch_member_permissions USING btree (user_id, branch_id);
CREATE INDEX branch_memberships_user_id_idx ON public.branch_memberships USING btree (user_id);
CREATE INDEX branch_transfers_approved_by_idx ON public.branch_transfers USING btree (approved_by);
CREATE INDEX branch_transfers_completed_by_idx ON public.branch_transfers USING btree (completed_by);
CREATE INDEX branch_transfers_from_branch_idx ON public.branch_transfers USING btree (from_branch_id);
CREATE INDEX branch_transfers_requested_by_idx ON public.branch_transfers USING btree (requested_by);
CREATE INDEX branch_transfers_status_idx ON public.branch_transfers USING btree (status);
CREATE INDEX branch_transfers_to_branch_idx ON public.branch_transfers USING btree (to_branch_id);
CREATE INDEX cashbook_transfers_branch_id_idx ON public.cashbook_transfers USING btree (branch_id);
CREATE INDEX cashbook_transfers_created_by_idx ON public.cashbook_transfers USING btree (created_by);
CREATE INDEX currency_exchange_rates_branch_date_idx ON public.currency_exchange_rates USING btree (branch_id, effective_date DESC);
CREATE INDEX currency_exchange_rates_created_by_idx ON public.currency_exchange_rates USING btree (created_by);
CREATE INDEX customer_payments_branch_id_idx ON public.customer_payments USING btree (branch_id);
CREATE INDEX customer_payments_created_by_idx ON public.customer_payments USING btree (created_by);
CREATE INDEX customer_payments_customer_id_idx ON public.customer_payments USING btree (customer_id);
CREATE UNIQUE INDEX customer_payments_idempotency_key_uidx ON public.customer_payments USING btree (idempotency_key) WHERE (idempotency_key IS NOT NULL);
CREATE INDEX customer_payments_invoice_id_idx ON public.customer_payments USING btree (invoice_id);
CREATE INDEX customer_payments_transaction_id_idx ON public.customer_payments USING btree (transaction_id);
CREATE INDEX customer_refunds_branch_date_idx ON public.customer_refunds USING btree (branch_id, refund_date DESC);
CREATE INDEX customer_refunds_created_by_idx ON public.customer_refunds USING btree (created_by);
CREATE INDEX customer_refunds_customer_id_idx ON public.customer_refunds USING btree (customer_id);
CREATE INDEX customer_refunds_invoice_id_idx ON public.customer_refunds USING btree (invoice_id);
CREATE INDEX customer_refunds_payment_idx ON public.customer_refunds USING btree (payment_id);
CREATE UNIQUE INDEX customer_refunds_transaction_uidx ON public.customer_refunds USING btree (transaction_id);
CREATE INDEX customers_branch_id_idx ON public.customers USING btree (branch_id);
CREATE INDEX idx_tickets_invoice_id ON public.tickets USING btree (invoice_id);
CREATE INDEX idx_visas_invoice_id ON public.visas USING btree (invoice_id);
CREATE INDEX invoices_booking_id_idx ON public.invoices USING btree (booking_id);
CREATE INDEX invoices_branch_id_idx ON public.invoices USING btree (branch_id);
CREATE INDEX invoices_customer_id_idx ON public.invoices USING btree (customer_id);
CREATE INDEX supplier_bills_branch_id_idx ON public.supplier_bills USING btree (branch_id);
CREATE INDEX supplier_bills_created_by_idx ON public.supplier_bills USING btree (created_by);
CREATE INDEX supplier_bills_supplier_idx ON public.supplier_bills USING btree (supplier_id);
CREATE UNIQUE INDEX supplier_bills_unique_bill_no ON public.supplier_bills USING btree (supplier_id, lower(TRIM(BOTH FROM bill_no))) WHERE ((bill_no IS NOT NULL) AND (bill_no <> ''::text));
CREATE INDEX supplier_payments_bill_idx ON public.supplier_payments USING btree (bill_id);
CREATE INDEX supplier_payments_branch_id_idx ON public.supplier_payments USING btree (branch_id);
CREATE INDEX supplier_payments_created_by_idx ON public.supplier_payments USING btree (created_by);
CREATE INDEX supplier_payments_supplier_idx ON public.supplier_payments USING btree (supplier_id);
CREATE INDEX suppliers_branch_id_idx ON public.suppliers USING btree (branch_id);
CREATE INDEX tickets_booking_id_idx ON public.tickets USING btree (booking_id);
CREATE INDEX tickets_branch_id_idx ON public.tickets USING btree (branch_id);
CREATE INDEX tickets_customer_id_idx ON public.tickets USING btree (customer_id);
CREATE INDEX transactions_booking_id_idx ON public.transactions USING btree (booking_id);
CREATE INDEX transactions_branch_id_idx ON public.transactions USING btree (branch_id);
CREATE INDEX transactions_cashbook_transfer_id_idx ON public.transactions USING btree (cashbook_transfer_id);
CREATE INDEX transactions_customer_id_idx ON public.transactions USING btree (customer_id);
CREATE INDEX transactions_transfer_id_idx ON public.transactions USING btree (transfer_id);
CREATE INDEX umrah_arrangements_branch_idx ON public.umrah_arrangements USING btree (branch_id);
CREATE INDEX umrah_arrangements_case_branch_idx ON public.umrah_arrangements USING btree (umrah_case_id, branch_id);
CREATE INDEX umrah_arrangements_case_type_idx ON public.umrah_arrangements USING btree (umrah_case_id, arrangement_type);
CREATE INDEX umrah_arrangements_created_by_idx ON public.umrah_arrangements USING btree (created_by);
CREATE INDEX umrah_cases_branch_idx ON public.umrah_cases USING btree (branch_id);
CREATE INDEX umrah_cases_created_by_idx ON public.umrah_cases USING btree (created_by);
CREATE INDEX umrah_cases_customer_idx ON public.umrah_cases USING btree (customer_id);
CREATE INDEX umrah_cases_group_branch_idx ON public.umrah_cases USING btree (group_id, branch_id);
CREATE INDEX umrah_cases_group_idx ON public.umrah_cases USING btree (group_id);
CREATE INDEX umrah_cases_invoice_branch_idx ON public.umrah_cases USING btree (invoice_id, branch_id);
CREATE INDEX umrah_cases_invoice_idx ON public.umrah_cases USING btree (invoice_id);
CREATE INDEX umrah_cases_status_idx ON public.umrah_cases USING btree (status);
CREATE INDEX umrah_groups_branch_departure_idx ON public.umrah_groups USING btree (branch_id, departure_date);
CREATE INDEX umrah_groups_created_by_idx ON public.umrah_groups USING btree (created_by);
CREATE INDEX umrah_pilgrims_branch_idx ON public.umrah_pilgrims USING btree (branch_id);
CREATE INDEX umrah_pilgrims_case_branch_idx ON public.umrah_pilgrims USING btree (umrah_case_id, branch_id);
CREATE INDEX umrah_pilgrims_case_idx ON public.umrah_pilgrims USING btree (umrah_case_id);
CREATE INDEX visas_branch_id_idx ON public.visas USING btree (branch_id);
CREATE INDEX visas_customer_id_idx ON public.visas USING btree (customer_id);
CREATE INDEX vouchers_branch_date_idx ON public.vouchers USING btree (branch_id, voucher_date DESC);
CREATE INDEX vouchers_branch_type_idx ON public.vouchers USING btree (branch_id, voucher_type);
CREATE INDEX vouchers_created_by_idx ON public.vouchers USING btree (created_by);
ALTER TABLE public."agency_data" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."backup_history" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."bookings" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."branch_member_permissions" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."branch_memberships" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."branch_transfers" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."branches" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."cashbook_transfers" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."currency_exchange_rates" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."customer_payments" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."customer_refunds" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."customers" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."invoices" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."profiles" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."supplier_bills" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."supplier_payments" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."suppliers" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."tickets" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."transactions" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."umrah_arrangements" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."umrah_cases" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."umrah_groups" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."umrah_pilgrims" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."visas" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."vouchers" ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Users can insert own agency data" ON public."agency_data" AS PERMISSIVE FOR INSERT TO "authenticated" WITH CHECK ((( SELECT auth.uid() AS uid) = user_id));
CREATE POLICY "Users can update own agency data" ON public."agency_data" AS PERMISSIVE FOR UPDATE TO "authenticated" USING ((( SELECT auth.uid() AS uid) = user_id)) WITH CHECK ((( SELECT auth.uid() AS uid) = user_id));
CREATE POLICY "Users can view own agency data" ON public."agency_data" AS PERMISSIVE FOR SELECT TO "authenticated" USING ((( SELECT auth.uid() AS uid) = user_id));
CREATE POLICY "backup_history_owner_insert" ON public."backup_history" AS PERMISSIVE FOR INSERT TO "authenticated" WITH CHECK ((is_owner() AND (created_by = ( SELECT auth.uid() AS uid))));
CREATE POLICY "backup_history_owner_select" ON public."backup_history" AS PERMISSIVE FOR SELECT TO "authenticated" USING (is_owner());
CREATE POLICY "v11_granular_allow_delete" ON public."bookings" AS PERMISSIVE FOR DELETE TO "authenticated" USING (v11_has_permission(branch_id, 'bookings'::text, 'delete'::text));
CREATE POLICY "v11_granular_allow_insert" ON public."bookings" AS PERMISSIVE FOR INSERT TO "authenticated" WITH CHECK (v11_has_permission(branch_id, 'bookings'::text, 'add'::text));
CREATE POLICY "v11_granular_allow_select" ON public."bookings" AS PERMISSIVE FOR SELECT TO "authenticated" USING (v11_has_permission(branch_id, 'bookings'::text, 'view'::text));
CREATE POLICY "v11_granular_allow_update" ON public."bookings" AS PERMISSIVE FOR UPDATE TO "authenticated" USING (v11_has_permission(branch_id, 'bookings'::text, 'edit'::text)) WITH CHECK (v11_has_permission(branch_id, 'bookings'::text, 'edit'::text));
CREATE POLICY "v11_permission_bookings_delete" ON public."bookings" AS RESTRICTIVE FOR DELETE TO "authenticated" USING (v11_has_permission(branch_id, 'bookings'::text, 'delete'::text));
CREATE POLICY "v11_permission_bookings_insert" ON public."bookings" AS RESTRICTIVE FOR INSERT TO "authenticated" WITH CHECK (v11_has_permission(branch_id, 'bookings'::text, 'add'::text));
CREATE POLICY "v11_permission_bookings_select" ON public."bookings" AS RESTRICTIVE FOR SELECT TO "authenticated" USING (v11_has_permission(branch_id, 'bookings'::text, 'view'::text));
CREATE POLICY "v11_permission_bookings_update" ON public."bookings" AS RESTRICTIVE FOR UPDATE TO "authenticated" USING (v11_has_permission(branch_id, 'bookings'::text, 'edit'::text)) WITH CHECK (v11_has_permission(branch_id, 'bookings'::text, 'edit'::text));
CREATE POLICY "v11_permissions_delete" ON public."branch_member_permissions" AS PERMISSIVE FOR DELETE TO "authenticated" USING (is_owner());
CREATE POLICY "v11_permissions_insert" ON public."branch_member_permissions" AS PERMISSIVE FOR INSERT TO "authenticated" WITH CHECK (is_owner());
CREATE POLICY "v11_permissions_select" ON public."branch_member_permissions" AS PERMISSIVE FOR SELECT TO "authenticated" USING ((is_owner() OR (user_id = ( SELECT auth.uid() AS uid))));
CREATE POLICY "v11_permissions_update" ON public."branch_member_permissions" AS PERMISSIVE FOR UPDATE TO "authenticated" USING (is_owner()) WITH CHECK (is_owner());
CREATE POLICY "v11_memberships_delete" ON public."branch_memberships" AS PERMISSIVE FOR DELETE TO "authenticated" USING ((is_owner() OR ((role = 'staff'::text) AND v11_is_manager_for_branch(branch_id))));
CREATE POLICY "v11_memberships_insert" ON public."branch_memberships" AS PERMISSIVE FOR INSERT TO "authenticated" WITH CHECK ((is_owner() OR ((role = 'staff'::text) AND v11_is_manager_for_branch(branch_id))));
CREATE POLICY "v11_memberships_select" ON public."branch_memberships" AS PERMISSIVE FOR SELECT TO "authenticated" USING ((is_owner() OR ((role = 'staff'::text) AND v11_is_manager_for_branch(branch_id)) OR (user_id = ( SELECT auth.uid() AS uid))));
CREATE POLICY "v11_memberships_update" ON public."branch_memberships" AS PERMISSIVE FOR UPDATE TO "authenticated" USING ((is_owner() OR ((role = 'staff'::text) AND v11_is_manager_for_branch(branch_id)))) WITH CHECK ((is_owner() OR ((role = 'staff'::text) AND v11_is_manager_for_branch(branch_id))));
CREATE POLICY "v11_transfer_read" ON public."branch_transfers" AS PERMISSIVE FOR SELECT TO "authenticated" USING ((is_owner() OR v11_is_manager_for_branch(from_branch_id) OR v11_is_manager_for_branch(to_branch_id)));
CREATE POLICY "v11_branches_delete" ON public."branches" AS PERMISSIVE FOR DELETE TO "authenticated" USING (is_owner());
CREATE POLICY "v11_branches_insert" ON public."branches" AS PERMISSIVE FOR INSERT TO "authenticated" WITH CHECK (is_owner());
CREATE POLICY "v11_branches_select" ON public."branches" AS PERMISSIVE FOR SELECT TO "authenticated" USING ((is_owner() OR has_branch_access(id)));
CREATE POLICY "v11_branches_update" ON public."branches" AS PERMISSIVE FOR UPDATE TO "authenticated" USING (is_owner()) WITH CHECK (is_owner());
CREATE POLICY "cashbook_transfers_insert" ON public."cashbook_transfers" AS PERMISSIVE FOR INSERT TO "authenticated" WITH CHECK (v11_has_permission(branch_id, 'cashbook'::text, 'add'::text));
CREATE POLICY "cashbook_transfers_select" ON public."cashbook_transfers" AS PERMISSIVE FOR SELECT TO "authenticated" USING (v11_has_permission(branch_id, 'cashbook'::text, 'view'::text));
CREATE POLICY "cashbook_transfers_update" ON public."cashbook_transfers" AS PERMISSIVE FOR UPDATE TO "authenticated" USING (v11_has_permission(branch_id, 'cashbook'::text, 'edit'::text)) WITH CHECK (v11_has_permission(branch_id, 'cashbook'::text, 'edit'::text));
CREATE POLICY "currency_rates_delete_permission" ON public."currency_exchange_rates" AS PERMISSIVE FOR DELETE TO "authenticated" USING (v11_has_permission(branch_id, 'currency_rates'::text, 'delete'::text));
CREATE POLICY "currency_rates_insert_permission" ON public."currency_exchange_rates" AS PERMISSIVE FOR INSERT TO "authenticated" WITH CHECK ((v11_has_permission(branch_id, 'currency_rates'::text, 'add'::text) AND (created_by = ( SELECT auth.uid() AS uid))));
CREATE POLICY "currency_rates_select_permission" ON public."currency_exchange_rates" AS PERMISSIVE FOR SELECT TO "authenticated" USING (v11_has_permission(branch_id, 'currency_rates'::text, 'view'::text));
CREATE POLICY "currency_rates_update_permission" ON public."currency_exchange_rates" AS PERMISSIVE FOR UPDATE TO "authenticated" USING (v11_has_permission(branch_id, 'currency_rates'::text, 'edit'::text)) WITH CHECK (v11_has_permission(branch_id, 'currency_rates'::text, 'edit'::text));
CREATE POLICY "v11_granular_allow_delete" ON public."customer_payments" AS PERMISSIVE FOR DELETE TO "authenticated" USING (v11_has_permission(branch_id, 'customer_payments'::text, 'delete'::text));
CREATE POLICY "v11_granular_allow_insert" ON public."customer_payments" AS PERMISSIVE FOR INSERT TO "authenticated" WITH CHECK (v11_has_permission(branch_id, 'customer_payments'::text, 'add'::text));
CREATE POLICY "v11_granular_allow_select" ON public."customer_payments" AS PERMISSIVE FOR SELECT TO "authenticated" USING (v11_has_permission(branch_id, 'customer_payments'::text, 'view'::text));
CREATE POLICY "v11_granular_allow_update" ON public."customer_payments" AS PERMISSIVE FOR UPDATE TO "authenticated" USING (v11_has_permission(branch_id, 'customer_payments'::text, 'edit'::text)) WITH CHECK (v11_has_permission(branch_id, 'customer_payments'::text, 'edit'::text));
CREATE POLICY "v11_permission_customer_payments_delete" ON public."customer_payments" AS RESTRICTIVE FOR DELETE TO "authenticated" USING (v11_has_permission(branch_id, 'customer_payments'::text, 'delete'::text));
CREATE POLICY "v11_permission_customer_payments_insert" ON public."customer_payments" AS RESTRICTIVE FOR INSERT TO "authenticated" WITH CHECK (v11_has_permission(branch_id, 'customer_payments'::text, 'add'::text));
CREATE POLICY "v11_permission_customer_payments_select" ON public."customer_payments" AS RESTRICTIVE FOR SELECT TO "authenticated" USING (v11_has_permission(branch_id, 'customer_payments'::text, 'view'::text));
CREATE POLICY "v11_permission_customer_payments_update" ON public."customer_payments" AS RESTRICTIVE FOR UPDATE TO "authenticated" USING (v11_has_permission(branch_id, 'customer_payments'::text, 'edit'::text)) WITH CHECK (v11_has_permission(branch_id, 'customer_payments'::text, 'edit'::text));
CREATE POLICY "v11_granular_allow_delete" ON public."customer_refunds" AS PERMISSIVE FOR DELETE TO "authenticated" USING (v11_has_permission(branch_id, 'customer_refunds'::text, 'delete'::text));
CREATE POLICY "v11_granular_allow_insert" ON public."customer_refunds" AS PERMISSIVE FOR INSERT TO "authenticated" WITH CHECK (v11_has_permission(branch_id, 'customer_refunds'::text, 'add'::text));
CREATE POLICY "v11_granular_allow_select" ON public."customer_refunds" AS PERMISSIVE FOR SELECT TO "authenticated" USING (v11_has_permission(branch_id, 'customer_refunds'::text, 'view'::text));
CREATE POLICY "v11_granular_allow_update" ON public."customer_refunds" AS PERMISSIVE FOR UPDATE TO "authenticated" USING (v11_has_permission(branch_id, 'customer_refunds'::text, 'edit'::text)) WITH CHECK (v11_has_permission(branch_id, 'customer_refunds'::text, 'edit'::text));
CREATE POLICY "v11_permission_customer_refunds_delete" ON public."customer_refunds" AS RESTRICTIVE FOR DELETE TO "authenticated" USING (v11_has_permission(branch_id, 'customer_refunds'::text, 'delete'::text));
CREATE POLICY "v11_permission_customer_refunds_insert" ON public."customer_refunds" AS RESTRICTIVE FOR INSERT TO "authenticated" WITH CHECK (v11_has_permission(branch_id, 'customer_refunds'::text, 'add'::text));
CREATE POLICY "v11_permission_customer_refunds_select" ON public."customer_refunds" AS RESTRICTIVE FOR SELECT TO "authenticated" USING (v11_has_permission(branch_id, 'customer_refunds'::text, 'view'::text));
CREATE POLICY "v11_permission_customer_refunds_update" ON public."customer_refunds" AS RESTRICTIVE FOR UPDATE TO "authenticated" USING (v11_has_permission(branch_id, 'customer_refunds'::text, 'edit'::text)) WITH CHECK (v11_has_permission(branch_id, 'customer_refunds'::text, 'edit'::text));
CREATE POLICY "v11_granular_allow_delete" ON public."customers" AS PERMISSIVE FOR DELETE TO "authenticated" USING (v11_has_permission(branch_id, 'customers'::text, 'delete'::text));
CREATE POLICY "v11_granular_allow_insert" ON public."customers" AS PERMISSIVE FOR INSERT TO "authenticated" WITH CHECK (v11_has_permission(branch_id, 'customers'::text, 'add'::text));
CREATE POLICY "v11_granular_allow_select" ON public."customers" AS PERMISSIVE FOR SELECT TO "authenticated" USING (v11_has_permission(branch_id, 'customers'::text, 'view'::text));
CREATE POLICY "v11_granular_allow_update" ON public."customers" AS PERMISSIVE FOR UPDATE TO "authenticated" USING (v11_has_permission(branch_id, 'customers'::text, 'edit'::text)) WITH CHECK (v11_has_permission(branch_id, 'customers'::text, 'edit'::text));
CREATE POLICY "v11_permission_customers_delete" ON public."customers" AS RESTRICTIVE FOR DELETE TO "authenticated" USING (v11_has_permission(branch_id, 'customers'::text, 'delete'::text));
CREATE POLICY "v11_permission_customers_insert" ON public."customers" AS RESTRICTIVE FOR INSERT TO "authenticated" WITH CHECK (v11_has_permission(branch_id, 'customers'::text, 'add'::text));
CREATE POLICY "v11_permission_customers_select" ON public."customers" AS RESTRICTIVE FOR SELECT TO "authenticated" USING (v11_has_permission(branch_id, 'customers'::text, 'view'::text));
CREATE POLICY "v11_permission_customers_update" ON public."customers" AS RESTRICTIVE FOR UPDATE TO "authenticated" USING (v11_has_permission(branch_id, 'customers'::text, 'edit'::text)) WITH CHECK (v11_has_permission(branch_id, 'customers'::text, 'edit'::text));
CREATE POLICY "v11_granular_allow_delete" ON public."invoices" AS PERMISSIVE FOR DELETE TO "authenticated" USING (v11_has_permission(branch_id, 'invoices'::text, 'delete'::text));
CREATE POLICY "v11_granular_allow_insert" ON public."invoices" AS PERMISSIVE FOR INSERT TO "authenticated" WITH CHECK (v11_has_permission(branch_id, 'invoices'::text, 'add'::text));
CREATE POLICY "v11_granular_allow_select" ON public."invoices" AS PERMISSIVE FOR SELECT TO "authenticated" USING (v11_has_permission(branch_id, 'invoices'::text, 'view'::text));
CREATE POLICY "v11_granular_allow_update" ON public."invoices" AS PERMISSIVE FOR UPDATE TO "authenticated" USING (v11_has_permission(branch_id, 'invoices'::text, 'edit'::text)) WITH CHECK (v11_has_permission(branch_id, 'invoices'::text, 'edit'::text));
CREATE POLICY "v11_permission_invoices_delete" ON public."invoices" AS RESTRICTIVE FOR DELETE TO "authenticated" USING (v11_has_permission(branch_id, 'invoices'::text, 'delete'::text));
CREATE POLICY "v11_permission_invoices_insert" ON public."invoices" AS RESTRICTIVE FOR INSERT TO "authenticated" WITH CHECK (v11_has_permission(branch_id, 'invoices'::text, 'add'::text));
CREATE POLICY "v11_permission_invoices_select" ON public."invoices" AS RESTRICTIVE FOR SELECT TO "authenticated" USING (v11_has_permission(branch_id, 'invoices'::text, 'view'::text));
CREATE POLICY "v11_permission_invoices_update" ON public."invoices" AS RESTRICTIVE FOR UPDATE TO "authenticated" USING (v11_has_permission(branch_id, 'invoices'::text, 'edit'::text)) WITH CHECK (v11_has_permission(branch_id, 'invoices'::text, 'edit'::text));
CREATE POLICY "v11_profiles_delete" ON public."profiles" AS PERMISSIVE FOR DELETE TO "authenticated" USING (is_owner());
CREATE POLICY "v11_profiles_insert" ON public."profiles" AS PERMISSIVE FOR INSERT TO "authenticated" WITH CHECK (is_owner());
CREATE POLICY "v11_profiles_select" ON public."profiles" AS PERMISSIVE FOR SELECT TO "authenticated" USING ((is_owner() OR (id = ( SELECT auth.uid() AS uid))));
CREATE POLICY "v11_profiles_update" ON public."profiles" AS PERMISSIVE FOR UPDATE TO "authenticated" USING (is_owner()) WITH CHECK (is_owner());
CREATE POLICY "v11_granular_allow_delete" ON public."supplier_bills" AS PERMISSIVE FOR DELETE TO "authenticated" USING (v11_has_permission(branch_id, 'supplier_bills'::text, 'delete'::text));
CREATE POLICY "v11_granular_allow_insert" ON public."supplier_bills" AS PERMISSIVE FOR INSERT TO "authenticated" WITH CHECK (v11_has_permission(branch_id, 'supplier_bills'::text, 'add'::text));
CREATE POLICY "v11_granular_allow_select" ON public."supplier_bills" AS PERMISSIVE FOR SELECT TO "authenticated" USING (v11_has_permission(branch_id, 'supplier_bills'::text, 'view'::text));
CREATE POLICY "v11_granular_allow_update" ON public."supplier_bills" AS PERMISSIVE FOR UPDATE TO "authenticated" USING (v11_has_permission(branch_id, 'supplier_bills'::text, 'edit'::text)) WITH CHECK (v11_has_permission(branch_id, 'supplier_bills'::text, 'edit'::text));
CREATE POLICY "v11_permission_supplier_bills_delete" ON public."supplier_bills" AS RESTRICTIVE FOR DELETE TO "authenticated" USING (v11_has_permission(branch_id, 'supplier_bills'::text, 'delete'::text));
CREATE POLICY "v11_permission_supplier_bills_insert" ON public."supplier_bills" AS RESTRICTIVE FOR INSERT TO "authenticated" WITH CHECK (v11_has_permission(branch_id, 'supplier_bills'::text, 'add'::text));
CREATE POLICY "v11_permission_supplier_bills_select" ON public."supplier_bills" AS RESTRICTIVE FOR SELECT TO "authenticated" USING (v11_has_permission(branch_id, 'supplier_bills'::text, 'view'::text));
CREATE POLICY "v11_permission_supplier_bills_update" ON public."supplier_bills" AS RESTRICTIVE FOR UPDATE TO "authenticated" USING (v11_has_permission(branch_id, 'supplier_bills'::text, 'edit'::text)) WITH CHECK (v11_has_permission(branch_id, 'supplier_bills'::text, 'edit'::text));
CREATE POLICY "v11_granular_allow_delete" ON public."supplier_payments" AS PERMISSIVE FOR DELETE TO "authenticated" USING (v11_has_permission(branch_id, 'supplier_payments'::text, 'delete'::text));
CREATE POLICY "v11_granular_allow_insert" ON public."supplier_payments" AS PERMISSIVE FOR INSERT TO "authenticated" WITH CHECK (v11_has_permission(branch_id, 'supplier_payments'::text, 'add'::text));
CREATE POLICY "v11_granular_allow_select" ON public."supplier_payments" AS PERMISSIVE FOR SELECT TO "authenticated" USING (v11_has_permission(branch_id, 'supplier_payments'::text, 'view'::text));
CREATE POLICY "v11_granular_allow_update" ON public."supplier_payments" AS PERMISSIVE FOR UPDATE TO "authenticated" USING (v11_has_permission(branch_id, 'supplier_payments'::text, 'edit'::text)) WITH CHECK (v11_has_permission(branch_id, 'supplier_payments'::text, 'edit'::text));
CREATE POLICY "v11_permission_supplier_payments_delete" ON public."supplier_payments" AS RESTRICTIVE FOR DELETE TO "authenticated" USING (v11_has_permission(branch_id, 'supplier_payments'::text, 'delete'::text));
CREATE POLICY "v11_permission_supplier_payments_insert" ON public."supplier_payments" AS RESTRICTIVE FOR INSERT TO "authenticated" WITH CHECK (v11_has_permission(branch_id, 'supplier_payments'::text, 'add'::text));
CREATE POLICY "v11_permission_supplier_payments_select" ON public."supplier_payments" AS RESTRICTIVE FOR SELECT TO "authenticated" USING (v11_has_permission(branch_id, 'supplier_payments'::text, 'view'::text));
CREATE POLICY "v11_permission_supplier_payments_update" ON public."supplier_payments" AS RESTRICTIVE FOR UPDATE TO "authenticated" USING (v11_has_permission(branch_id, 'supplier_payments'::text, 'edit'::text)) WITH CHECK (v11_has_permission(branch_id, 'supplier_payments'::text, 'edit'::text));
CREATE POLICY "v11_granular_allow_delete" ON public."suppliers" AS PERMISSIVE FOR DELETE TO "authenticated" USING (v11_has_permission(branch_id, 'suppliers'::text, 'delete'::text));
CREATE POLICY "v11_granular_allow_insert" ON public."suppliers" AS PERMISSIVE FOR INSERT TO "authenticated" WITH CHECK (v11_has_permission(branch_id, 'suppliers'::text, 'add'::text));
CREATE POLICY "v11_granular_allow_select" ON public."suppliers" AS PERMISSIVE FOR SELECT TO "authenticated" USING (v11_has_permission(branch_id, 'suppliers'::text, 'view'::text));
CREATE POLICY "v11_granular_allow_update" ON public."suppliers" AS PERMISSIVE FOR UPDATE TO "authenticated" USING (v11_has_permission(branch_id, 'suppliers'::text, 'edit'::text)) WITH CHECK (v11_has_permission(branch_id, 'suppliers'::text, 'edit'::text));
CREATE POLICY "v11_permission_suppliers_delete" ON public."suppliers" AS RESTRICTIVE FOR DELETE TO "authenticated" USING (v11_has_permission(branch_id, 'suppliers'::text, 'delete'::text));
CREATE POLICY "v11_permission_suppliers_insert" ON public."suppliers" AS RESTRICTIVE FOR INSERT TO "authenticated" WITH CHECK (v11_has_permission(branch_id, 'suppliers'::text, 'add'::text));
CREATE POLICY "v11_permission_suppliers_select" ON public."suppliers" AS RESTRICTIVE FOR SELECT TO "authenticated" USING (v11_has_permission(branch_id, 'suppliers'::text, 'view'::text));
CREATE POLICY "v11_permission_suppliers_update" ON public."suppliers" AS RESTRICTIVE FOR UPDATE TO "authenticated" USING (v11_has_permission(branch_id, 'suppliers'::text, 'edit'::text)) WITH CHECK (v11_has_permission(branch_id, 'suppliers'::text, 'edit'::text));
CREATE POLICY "v11_granular_allow_delete" ON public."tickets" AS PERMISSIVE FOR DELETE TO "authenticated" USING (v11_has_permission(branch_id, 'tickets'::text, 'delete'::text));
CREATE POLICY "v11_granular_allow_insert" ON public."tickets" AS PERMISSIVE FOR INSERT TO "authenticated" WITH CHECK (v11_has_permission(branch_id, 'tickets'::text, 'add'::text));
CREATE POLICY "v11_granular_allow_select" ON public."tickets" AS PERMISSIVE FOR SELECT TO "authenticated" USING (v11_has_permission(branch_id, 'tickets'::text, 'view'::text));
CREATE POLICY "v11_granular_allow_update" ON public."tickets" AS PERMISSIVE FOR UPDATE TO "authenticated" USING (v11_has_permission(branch_id, 'tickets'::text, 'edit'::text)) WITH CHECK (v11_has_permission(branch_id, 'tickets'::text, 'edit'::text));
CREATE POLICY "v11_permission_tickets_delete" ON public."tickets" AS RESTRICTIVE FOR DELETE TO "authenticated" USING (v11_has_permission(branch_id, 'tickets'::text, 'delete'::text));
CREATE POLICY "v11_permission_tickets_insert" ON public."tickets" AS RESTRICTIVE FOR INSERT TO "authenticated" WITH CHECK (v11_has_permission(branch_id, 'tickets'::text, 'add'::text));
CREATE POLICY "v11_permission_tickets_select" ON public."tickets" AS RESTRICTIVE FOR SELECT TO "authenticated" USING (v11_has_permission(branch_id, 'tickets'::text, 'view'::text));
CREATE POLICY "v11_permission_tickets_update" ON public."tickets" AS RESTRICTIVE FOR UPDATE TO "authenticated" USING (v11_has_permission(branch_id, 'tickets'::text, 'edit'::text)) WITH CHECK (v11_has_permission(branch_id, 'tickets'::text, 'edit'::text));
CREATE POLICY "transactions_cashbook_select" ON public."transactions" AS PERMISSIVE FOR SELECT TO "authenticated" USING ((v11_has_permission(branch_id, 'transactions'::text, 'view'::text) OR v11_has_permission(branch_id, 'cashbook'::text, 'view'::text)));
CREATE POLICY "v11_granular_allow_delete" ON public."transactions" AS PERMISSIVE FOR DELETE TO "authenticated" USING (v11_has_permission(branch_id, 'transactions'::text, 'delete'::text));
CREATE POLICY "v11_granular_allow_insert" ON public."transactions" AS PERMISSIVE FOR INSERT TO "authenticated" WITH CHECK (v11_has_permission(branch_id, 'transactions'::text, 'add'::text));
CREATE POLICY "v11_granular_allow_update" ON public."transactions" AS PERMISSIVE FOR UPDATE TO "authenticated" USING (v11_has_permission(branch_id, 'transactions'::text, 'edit'::text)) WITH CHECK (v11_has_permission(branch_id, 'transactions'::text, 'edit'::text));
CREATE POLICY "v11_permission_transactions_delete" ON public."transactions" AS RESTRICTIVE FOR DELETE TO "authenticated" USING (v11_has_permission(branch_id, 'transactions'::text, 'delete'::text));
CREATE POLICY "v11_permission_transactions_insert" ON public."transactions" AS RESTRICTIVE FOR INSERT TO "authenticated" WITH CHECK (v11_has_permission(branch_id, 'transactions'::text, 'add'::text));
CREATE POLICY "v11_permission_transactions_select" ON public."transactions" AS RESTRICTIVE FOR SELECT TO "authenticated" USING ((v11_has_permission(branch_id, 'transactions'::text, 'view'::text) OR v11_has_permission(branch_id, 'cashbook'::text, 'view'::text)));
CREATE POLICY "v11_permission_transactions_update" ON public."transactions" AS RESTRICTIVE FOR UPDATE TO "authenticated" USING (v11_has_permission(branch_id, 'transactions'::text, 'edit'::text)) WITH CHECK (v11_has_permission(branch_id, 'transactions'::text, 'edit'::text));
CREATE POLICY "umrah_arrangements_delete" ON public."umrah_arrangements" AS PERMISSIVE FOR DELETE TO "authenticated" USING (v11_has_permission(branch_id, 'umrah_cases'::text, 'delete'::text));
CREATE POLICY "umrah_arrangements_insert" ON public."umrah_arrangements" AS PERMISSIVE FOR INSERT TO "authenticated" WITH CHECK ((v11_has_permission(branch_id, 'umrah_cases'::text, 'add'::text) AND (created_by = ( SELECT auth.uid() AS uid))));
CREATE POLICY "umrah_arrangements_select" ON public."umrah_arrangements" AS PERMISSIVE FOR SELECT TO "authenticated" USING (v11_has_permission(branch_id, 'umrah_cases'::text, 'view'::text));
CREATE POLICY "umrah_arrangements_update" ON public."umrah_arrangements" AS PERMISSIVE FOR UPDATE TO "authenticated" USING (v11_has_permission(branch_id, 'umrah_cases'::text, 'edit'::text)) WITH CHECK (v11_has_permission(branch_id, 'umrah_cases'::text, 'edit'::text));
CREATE POLICY "v11_granular_allow_delete" ON public."umrah_cases" AS PERMISSIVE FOR DELETE TO "authenticated" USING (v11_has_permission(branch_id, 'umrah_cases'::text, 'delete'::text));
CREATE POLICY "v11_granular_allow_insert" ON public."umrah_cases" AS PERMISSIVE FOR INSERT TO "authenticated" WITH CHECK (v11_has_permission(branch_id, 'umrah_cases'::text, 'add'::text));
CREATE POLICY "v11_granular_allow_select" ON public."umrah_cases" AS PERMISSIVE FOR SELECT TO "authenticated" USING (v11_has_permission(branch_id, 'umrah_cases'::text, 'view'::text));
CREATE POLICY "v11_granular_allow_update" ON public."umrah_cases" AS PERMISSIVE FOR UPDATE TO "authenticated" USING (v11_has_permission(branch_id, 'umrah_cases'::text, 'edit'::text)) WITH CHECK (v11_has_permission(branch_id, 'umrah_cases'::text, 'edit'::text));
CREATE POLICY "v11_permission_umrah_cases_delete" ON public."umrah_cases" AS RESTRICTIVE FOR DELETE TO "authenticated" USING (v11_has_permission(branch_id, 'umrah_cases'::text, 'delete'::text));
CREATE POLICY "v11_permission_umrah_cases_insert" ON public."umrah_cases" AS RESTRICTIVE FOR INSERT TO "authenticated" WITH CHECK (v11_has_permission(branch_id, 'umrah_cases'::text, 'add'::text));
CREATE POLICY "v11_permission_umrah_cases_select" ON public."umrah_cases" AS RESTRICTIVE FOR SELECT TO "authenticated" USING (v11_has_permission(branch_id, 'umrah_cases'::text, 'view'::text));
CREATE POLICY "v11_permission_umrah_cases_update" ON public."umrah_cases" AS RESTRICTIVE FOR UPDATE TO "authenticated" USING (v11_has_permission(branch_id, 'umrah_cases'::text, 'edit'::text)) WITH CHECK (v11_has_permission(branch_id, 'umrah_cases'::text, 'edit'::text));
CREATE POLICY "umrah_groups_delete" ON public."umrah_groups" AS PERMISSIVE FOR DELETE TO "authenticated" USING (v11_has_permission(branch_id, 'umrah_cases'::text, 'delete'::text));
CREATE POLICY "umrah_groups_insert" ON public."umrah_groups" AS PERMISSIVE FOR INSERT TO "authenticated" WITH CHECK ((v11_has_permission(branch_id, 'umrah_cases'::text, 'add'::text) AND (created_by = ( SELECT auth.uid() AS uid))));
CREATE POLICY "umrah_groups_select" ON public."umrah_groups" AS PERMISSIVE FOR SELECT TO "authenticated" USING (v11_has_permission(branch_id, 'umrah_cases'::text, 'view'::text));
CREATE POLICY "umrah_groups_update" ON public."umrah_groups" AS PERMISSIVE FOR UPDATE TO "authenticated" USING (v11_has_permission(branch_id, 'umrah_cases'::text, 'edit'::text)) WITH CHECK (v11_has_permission(branch_id, 'umrah_cases'::text, 'edit'::text));
CREATE POLICY "umrah_pilgrims_delete" ON public."umrah_pilgrims" AS PERMISSIVE FOR DELETE TO "authenticated" USING (v11_has_permission(branch_id, 'umrah_cases'::text, 'delete'::text));
CREATE POLICY "umrah_pilgrims_insert" ON public."umrah_pilgrims" AS PERMISSIVE FOR INSERT TO "authenticated" WITH CHECK (v11_has_permission(branch_id, 'umrah_cases'::text, 'add'::text));
CREATE POLICY "umrah_pilgrims_select" ON public."umrah_pilgrims" AS PERMISSIVE FOR SELECT TO "authenticated" USING (v11_has_permission(branch_id, 'umrah_cases'::text, 'view'::text));
CREATE POLICY "umrah_pilgrims_update" ON public."umrah_pilgrims" AS PERMISSIVE FOR UPDATE TO "authenticated" USING (v11_has_permission(branch_id, 'umrah_cases'::text, 'edit'::text)) WITH CHECK (v11_has_permission(branch_id, 'umrah_cases'::text, 'edit'::text));
CREATE POLICY "v11_granular_allow_delete" ON public."visas" AS PERMISSIVE FOR DELETE TO "authenticated" USING (v11_has_permission(branch_id, 'visas'::text, 'delete'::text));
CREATE POLICY "v11_granular_allow_insert" ON public."visas" AS PERMISSIVE FOR INSERT TO "authenticated" WITH CHECK (v11_has_permission(branch_id, 'visas'::text, 'add'::text));
CREATE POLICY "v11_granular_allow_select" ON public."visas" AS PERMISSIVE FOR SELECT TO "authenticated" USING (v11_has_permission(branch_id, 'visas'::text, 'view'::text));
CREATE POLICY "v11_granular_allow_update" ON public."visas" AS PERMISSIVE FOR UPDATE TO "authenticated" USING (v11_has_permission(branch_id, 'visas'::text, 'edit'::text)) WITH CHECK (v11_has_permission(branch_id, 'visas'::text, 'edit'::text));
CREATE POLICY "v11_permission_visas_delete" ON public."visas" AS RESTRICTIVE FOR DELETE TO "authenticated" USING (v11_has_permission(branch_id, 'visas'::text, 'delete'::text));
CREATE POLICY "v11_permission_visas_insert" ON public."visas" AS RESTRICTIVE FOR INSERT TO "authenticated" WITH CHECK (v11_has_permission(branch_id, 'visas'::text, 'add'::text));
CREATE POLICY "v11_permission_visas_select" ON public."visas" AS RESTRICTIVE FOR SELECT TO "authenticated" USING (v11_has_permission(branch_id, 'visas'::text, 'view'::text));
CREATE POLICY "v11_permission_visas_update" ON public."visas" AS RESTRICTIVE FOR UPDATE TO "authenticated" USING (v11_has_permission(branch_id, 'visas'::text, 'edit'::text)) WITH CHECK (v11_has_permission(branch_id, 'visas'::text, 'edit'::text));
CREATE POLICY "v11_permission_vouchers_select" ON public."vouchers" AS PERMISSIVE FOR SELECT TO "authenticated" USING (v11_has_permission(branch_id, 'vouchers'::text, 'view'::text));
CREATE TRIGGER v11_00_branch_guard BEFORE INSERT OR UPDATE ON bookings FOR EACH ROW EXECUTE FUNCTION v11_enforce_branch_id();
CREATE TRIGGER v11_booking_financial_guard BEFORE INSERT OR UPDATE ON bookings FOR EACH ROW EXECUTE FUNCTION v11_protect_booking_financials();
CREATE TRIGGER v11_parent_link_guard BEFORE DELETE OR UPDATE ON bookings FOR EACH ROW EXECUTE FUNCTION v11_protect_parent_branch_links();
CREATE TRIGGER v11_z_link_guard BEFORE INSERT OR UPDATE ON bookings FOR EACH ROW EXECUTE FUNCTION v11_validate_linked_branch_records();
CREATE TRIGGER customer_payments_cashbook_account_sync AFTER INSERT OR UPDATE OF transaction_id, payment_method, reference ON customer_payments FOR EACH ROW EXECUTE FUNCTION sync_cashbook_payment_account();
CREATE TRIGGER customer_refund_payment_parent_guard BEFORE DELETE OR UPDATE ON customer_payments FOR EACH ROW EXECUTE FUNCTION protect_customer_refund_parent_links();
CREATE TRIGGER v11_branch_guard BEFORE INSERT OR UPDATE ON customer_payments FOR EACH ROW EXECUTE FUNCTION v11_enforce_branch_id();
CREATE TRIGGER v11_preserve_customer_payment_history BEFORE DELETE ON customer_payments FOR EACH ROW EXECUTE FUNCTION v11_prevent_accounting_history_delete();
CREATE TRIGGER v11_z_link_guard BEFORE INSERT OR UPDATE ON customer_payments FOR EACH ROW EXECUTE FUNCTION v11_validate_linked_branch_records();
CREATE TRIGGER customer_refunds_cashbook_account_sync AFTER INSERT OR UPDATE OF transaction_id, payment_method, reference ON customer_refunds FOR EACH ROW EXECUTE FUNCTION sync_cashbook_payment_account();
CREATE TRIGGER v11_preserve_customer_refund_history BEFORE DELETE ON customer_refunds FOR EACH ROW EXECUTE FUNCTION v11_prevent_accounting_history_delete();
CREATE TRIGGER v11_branch_guard BEFORE INSERT OR UPDATE ON customers FOR EACH ROW EXECUTE FUNCTION v11_enforce_branch_id();
CREATE TRIGGER v11_parent_link_guard BEFORE DELETE OR UPDATE ON customers FOR EACH ROW EXECUTE FUNCTION v11_protect_parent_branch_links();
CREATE TRIGGER v11_preserve_customer_history BEFORE DELETE ON customers FOR EACH ROW EXECUTE FUNCTION v11_prevent_customer_delete_with_history();
CREATE TRIGGER customer_refund_invoice_parent_guard BEFORE DELETE OR UPDATE ON invoices FOR EACH ROW EXECUTE FUNCTION protect_customer_refund_parent_links();
CREATE TRIGGER v11_branch_guard BEFORE INSERT OR UPDATE ON invoices FOR EACH ROW EXECUTE FUNCTION v11_enforce_branch_id();
CREATE TRIGGER v11_parent_link_guard BEFORE DELETE OR UPDATE ON invoices FOR EACH ROW EXECUTE FUNCTION v11_protect_parent_branch_links();
CREATE TRIGGER v11_preserve_invoice_history BEFORE DELETE ON invoices FOR EACH ROW EXECUTE FUNCTION v11_prevent_accounting_history_delete();
CREATE TRIGGER v11_z_link_guard BEFORE INSERT OR UPDATE ON invoices FOR EACH ROW EXECUTE FUNCTION v11_validate_linked_branch_records();
CREATE TRIGGER v11_branch_guard BEFORE INSERT OR UPDATE ON supplier_bills FOR EACH ROW EXECUTE FUNCTION v11_enforce_branch_id();
CREATE TRIGGER v11_parent_link_guard BEFORE DELETE OR UPDATE ON supplier_bills FOR EACH ROW EXECUTE FUNCTION v11_protect_parent_branch_links();
CREATE TRIGGER v11_preserve_supplier_bill_history BEFORE DELETE ON supplier_bills FOR EACH ROW EXECUTE FUNCTION v11_prevent_supplier_voucher_delete();
CREATE TRIGGER v11_z_link_guard BEFORE INSERT OR UPDATE ON supplier_bills FOR EACH ROW EXECUTE FUNCTION v11_validate_linked_branch_records();
CREATE TRIGGER supplier_payments_cashbook_account_sync AFTER INSERT OR UPDATE OF transaction_id, payment_method, reference ON supplier_payments FOR EACH ROW EXECUTE FUNCTION sync_cashbook_payment_account();
CREATE TRIGGER v11_branch_guard BEFORE INSERT OR UPDATE ON supplier_payments FOR EACH ROW EXECUTE FUNCTION v11_enforce_branch_id();
CREATE TRIGGER v11_preserve_supplier_payment_history BEFORE DELETE ON supplier_payments FOR EACH ROW EXECUTE FUNCTION v11_prevent_supplier_voucher_delete();
CREATE TRIGGER v11_z_link_guard BEFORE INSERT OR UPDATE ON supplier_payments FOR EACH ROW EXECUTE FUNCTION v11_validate_linked_branch_records();
CREATE TRIGGER v11_branch_guard BEFORE INSERT OR UPDATE ON suppliers FOR EACH ROW EXECUTE FUNCTION v11_enforce_branch_id();
CREATE TRIGGER v11_parent_link_guard BEFORE DELETE OR UPDATE ON suppliers FOR EACH ROW EXECUTE FUNCTION v11_protect_parent_branch_links();
CREATE TRIGGER v11_branch_guard BEFORE INSERT OR UPDATE ON tickets FOR EACH ROW EXECUTE FUNCTION v11_enforce_branch_id();
CREATE TRIGGER v11_z_link_guard BEFORE INSERT OR UPDATE ON tickets FOR EACH ROW EXECUTE FUNCTION v11_validate_linked_branch_records();
CREATE TRIGGER v11_branch_guard BEFORE INSERT OR UPDATE ON transactions FOR EACH ROW EXECUTE FUNCTION v11_enforce_branch_id();
CREATE TRIGGER v11_z_link_guard BEFORE INSERT OR UPDATE ON transactions FOR EACH ROW EXECUTE FUNCTION v11_validate_linked_branch_records();
CREATE TRIGGER v11_branch_guard BEFORE INSERT OR UPDATE ON umrah_cases FOR EACH ROW EXECUTE FUNCTION v11_enforce_branch_id();
CREATE TRIGGER v11_umrah_customer_guard BEFORE INSERT OR UPDATE ON umrah_cases FOR EACH ROW EXECUTE FUNCTION v11_validate_umrah_customer();
CREATE TRIGGER v11_umrah_financial_guard BEFORE INSERT OR UPDATE ON umrah_cases FOR EACH ROW EXECUTE FUNCTION v11_protect_umrah_financials();
CREATE TRIGGER v11_branch_guard BEFORE INSERT OR UPDATE ON visas FOR EACH ROW EXECUTE FUNCTION v11_enforce_branch_id();
CREATE TRIGGER v11_z_link_guard BEFORE INSERT OR UPDATE ON visas FOR EACH ROW EXECUTE FUNCTION v11_validate_linked_branch_records();
CREATE TRIGGER v11_preserve_voucher_history BEFORE DELETE ON vouchers FOR EACH ROW EXECUTE FUNCTION v11_prevent_supplier_voucher_delete();
CREATE TRIGGER vouchers_assign_number BEFORE INSERT ON vouchers FOR EACH ROW EXECUTE FUNCTION v11_assign_voucher_number();
CREATE TRIGGER vouchers_cashbook_account_sync AFTER INSERT OR UPDATE OF transaction_id, payment_method, reference ON vouchers FOR EACH ROW EXECUTE FUNCTION sync_cashbook_payment_account();
-- Reproduce the production ACL surface rather than inheriting PostgreSQL's default PUBLIC grants.
REVOKE ALL ON SCHEMA public FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA public FROM PUBLIC, anon, authenticated, service_role;
GRANT USAGE ON SCHEMA auth TO anon, authenticated;
GRANT EXECUTE ON FUNCTION auth.uid() TO PUBLIC;

GRANT EXECUTE ON FUNCTION public.create_cashbook_entry(uuid,text,numeric,text,date,text,text,text,text,text,text) TO "authenticated";
GRANT EXECUTE ON FUNCTION public.create_cashbook_entry(uuid,text,numeric,text,date,text,text,text,text,text,text) TO "service_role";
GRANT EXECUTE ON FUNCTION public.create_cashbook_transfer(uuid,date,numeric,text,text,text,text,text,text,text) TO "authenticated";
GRANT EXECUTE ON FUNCTION public.create_cashbook_transfer(uuid,date,numeric,text,text,text,text,text,text,text) TO "service_role";
GRANT EXECUTE ON FUNCTION public.create_supplier_bill(uuid,text,date,numeric,text,text) TO "authenticated";
GRANT EXECUTE ON FUNCTION public.create_supplier_bill(uuid,text,date,numeric,text,text) TO "service_role";
GRANT EXECUTE ON FUNCTION public.create_v11_voucher(uuid,text,date,numeric,text,text,text,text,text,text,text) TO "authenticated";
GRANT EXECUTE ON FUNCTION public.create_v11_voucher(uuid,text,date,numeric,text,text,text,text,text,text,text) TO "service_role";
GRANT EXECUTE ON FUNCTION public.has_branch_access(uuid) TO "authenticated";
GRANT EXECUTE ON FUNCTION public.has_branch_access(uuid) TO "service_role";
GRANT EXECUTE ON FUNCTION public.is_owner() TO "authenticated";
GRANT EXECUTE ON FUNCTION public.is_owner() TO "service_role";
GRANT EXECUTE ON FUNCTION public.is_staff() TO "authenticated";
GRANT EXECUTE ON FUNCTION public.is_staff() TO "service_role";
GRANT EXECUTE ON FUNCTION public.pay_supplier_bill(uuid,numeric,date,text,text,text,uuid) TO "authenticated";
GRANT EXECUTE ON FUNCTION public.pay_supplier_bill(uuid,numeric,date,text,text,text,uuid) TO "service_role";
GRANT EXECUTE ON FUNCTION public.protect_customer_refund_parent_links() TO "service_role";
GRANT EXECUTE ON FUNCTION public.receive_customer_payment(uuid,numeric,date,text,text,text,uuid) TO "authenticated";
GRANT EXECUTE ON FUNCTION public.receive_customer_payment(uuid,numeric,date,text,text,text,uuid) TO "service_role";
GRANT EXECUTE ON FUNCTION public.receive_customer_payment(uuid,numeric,date,text,text,text) TO "service_role";
GRANT EXECUTE ON FUNCTION public.refund_customer_payment(uuid,numeric,date,text,text,text,uuid) TO "authenticated";
GRANT EXECUTE ON FUNCTION public.refund_customer_payment(uuid,numeric,date,text,text,text,uuid) TO "service_role";
GRANT EXECUTE ON FUNCTION public.restore_customer_refund_record(jsonb) TO "authenticated";
GRANT EXECUTE ON FUNCTION public.restore_customer_refund_record(jsonb) TO "service_role";
GRANT EXECUTE ON FUNCTION public.restore_v11_branch_transfer_record(jsonb,uuid) TO "authenticated";
GRANT EXECUTE ON FUNCTION public.restore_v11_branch_transfer_record(jsonb,uuid) TO "service_role";
GRANT EXECUTE ON FUNCTION public.restore_v11_voucher_record(jsonb) TO "authenticated";
GRANT EXECUTE ON FUNCTION public.restore_v11_voucher_record(jsonb) TO "service_role";
GRANT EXECUTE ON FUNCTION public.sync_cashbook_payment_account() TO "service_role";
GRANT EXECUTE ON FUNCTION public.v11_approve_branch_transfer(uuid) TO "authenticated";
GRANT EXECUTE ON FUNCTION public.v11_approve_branch_transfer(uuid) TO "service_role";
GRANT EXECUTE ON FUNCTION public.v11_assign_voucher_number() TO "authenticated";
GRANT EXECUTE ON FUNCTION public.v11_assign_voucher_number() TO "service_role";
GRANT EXECUTE ON FUNCTION public.v11_can_manage_branch(uuid) TO "authenticated";
GRANT EXECUTE ON FUNCTION public.v11_can_manage_branch(uuid) TO "service_role";
GRANT EXECUTE ON FUNCTION public.v11_complete_branch_transfer(uuid) TO "authenticated";
GRANT EXECUTE ON FUNCTION public.v11_complete_branch_transfer(uuid) TO "service_role";
GRANT EXECUTE ON FUNCTION public.v11_enforce_branch_id() TO "service_role";
GRANT EXECUTE ON FUNCTION public.v11_has_permission(uuid,text,text) TO "authenticated";
GRANT EXECUTE ON FUNCTION public.v11_has_permission(uuid,text,text) TO "service_role";
GRANT EXECUTE ON FUNCTION public.v11_is_manager_for_branch(uuid) TO "authenticated";
GRANT EXECUTE ON FUNCTION public.v11_is_manager_for_branch(uuid) TO "service_role";
GRANT EXECUTE ON FUNCTION public.v11_is_staff_for_branch(uuid) TO "authenticated";
GRANT EXECUTE ON FUNCTION public.v11_is_staff_for_branch(uuid) TO "service_role";
GRANT EXECUTE ON FUNCTION public.v11_prevent_accounting_history_delete() TO "service_role";
GRANT EXECUTE ON FUNCTION public.v11_prevent_customer_delete_with_history() TO "service_role";
GRANT EXECUTE ON FUNCTION public.v11_prevent_supplier_voucher_delete() TO "service_role";
GRANT EXECUTE ON FUNCTION public.v11_protect_booking_financials() TO "service_role";
GRANT EXECUTE ON FUNCTION public.v11_protect_parent_branch_links() TO "service_role";
GRANT EXECUTE ON FUNCTION public.v11_protect_umrah_financials() TO "service_role";
GRANT EXECUTE ON FUNCTION public.v11_request_branch_transfer(uuid,uuid,numeric,text,date,text) TO "authenticated";
GRANT EXECUTE ON FUNCTION public.v11_request_branch_transfer(uuid,uuid,numeric,text,date,text) TO "service_role";
GRANT EXECUTE ON FUNCTION public.v11_validate_linked_branch_records() TO "service_role";
GRANT EXECUTE ON FUNCTION public.v11_validate_umrah_customer() TO "authenticated";
GRANT EXECUTE ON FUNCTION public.v11_validate_umrah_customer() TO "service_role";
GRANT USAGE ON SCHEMA public TO PUBLIC;
GRANT USAGE ON SCHEMA public TO "anon";
GRANT USAGE ON SCHEMA public TO "authenticated";
GRANT USAGE ON SCHEMA public TO "postgres";
GRANT USAGE ON SCHEMA public TO "service_role";
GRANT DELETE ON TABLE public."agency_data" TO "authenticated";
GRANT INSERT ON TABLE public."agency_data" TO "authenticated";
GRANT MAINTAIN ON TABLE public."agency_data" TO "authenticated";
GRANT REFERENCES ON TABLE public."agency_data" TO "authenticated";
GRANT SELECT ON TABLE public."agency_data" TO "authenticated";
GRANT TRIGGER ON TABLE public."agency_data" TO "authenticated";
GRANT TRUNCATE ON TABLE public."agency_data" TO "authenticated";
GRANT UPDATE ON TABLE public."agency_data" TO "authenticated";
GRANT DELETE ON TABLE public."agency_data" TO "service_role";
GRANT INSERT ON TABLE public."agency_data" TO "service_role";
GRANT MAINTAIN ON TABLE public."agency_data" TO "service_role";
GRANT REFERENCES ON TABLE public."agency_data" TO "service_role";
GRANT SELECT ON TABLE public."agency_data" TO "service_role";
GRANT TRIGGER ON TABLE public."agency_data" TO "service_role";
GRANT TRUNCATE ON TABLE public."agency_data" TO "service_role";
GRANT UPDATE ON TABLE public."agency_data" TO "service_role";
GRANT INSERT ON TABLE public."backup_history" TO "authenticated";
GRANT SELECT ON TABLE public."backup_history" TO "authenticated";
GRANT DELETE ON TABLE public."backup_history" TO "service_role";
GRANT INSERT ON TABLE public."backup_history" TO "service_role";
GRANT MAINTAIN ON TABLE public."backup_history" TO "service_role";
GRANT REFERENCES ON TABLE public."backup_history" TO "service_role";
GRANT SELECT ON TABLE public."backup_history" TO "service_role";
GRANT TRIGGER ON TABLE public."backup_history" TO "service_role";
GRANT TRUNCATE ON TABLE public."backup_history" TO "service_role";
GRANT UPDATE ON TABLE public."backup_history" TO "service_role";
GRANT DELETE ON TABLE public."bookings" TO "authenticated";
GRANT INSERT ON TABLE public."bookings" TO "authenticated";
GRANT MAINTAIN ON TABLE public."bookings" TO "authenticated";
GRANT REFERENCES ON TABLE public."bookings" TO "authenticated";
GRANT SELECT ON TABLE public."bookings" TO "authenticated";
GRANT TRIGGER ON TABLE public."bookings" TO "authenticated";
GRANT TRUNCATE ON TABLE public."bookings" TO "authenticated";
GRANT UPDATE ON TABLE public."bookings" TO "authenticated";
GRANT DELETE ON TABLE public."bookings" TO "service_role";
GRANT INSERT ON TABLE public."bookings" TO "service_role";
GRANT MAINTAIN ON TABLE public."bookings" TO "service_role";
GRANT REFERENCES ON TABLE public."bookings" TO "service_role";
GRANT SELECT ON TABLE public."bookings" TO "service_role";
GRANT TRIGGER ON TABLE public."bookings" TO "service_role";
GRANT TRUNCATE ON TABLE public."bookings" TO "service_role";
GRANT UPDATE ON TABLE public."bookings" TO "service_role";
GRANT DELETE ON TABLE public."branch_member_permissions" TO "authenticated";
GRANT INSERT ON TABLE public."branch_member_permissions" TO "authenticated";
GRANT MAINTAIN ON TABLE public."branch_member_permissions" TO "authenticated";
GRANT REFERENCES ON TABLE public."branch_member_permissions" TO "authenticated";
GRANT SELECT ON TABLE public."branch_member_permissions" TO "authenticated";
GRANT TRIGGER ON TABLE public."branch_member_permissions" TO "authenticated";
GRANT TRUNCATE ON TABLE public."branch_member_permissions" TO "authenticated";
GRANT UPDATE ON TABLE public."branch_member_permissions" TO "authenticated";
GRANT DELETE ON TABLE public."branch_member_permissions" TO "service_role";
GRANT INSERT ON TABLE public."branch_member_permissions" TO "service_role";
GRANT MAINTAIN ON TABLE public."branch_member_permissions" TO "service_role";
GRANT REFERENCES ON TABLE public."branch_member_permissions" TO "service_role";
GRANT SELECT ON TABLE public."branch_member_permissions" TO "service_role";
GRANT TRIGGER ON TABLE public."branch_member_permissions" TO "service_role";
GRANT TRUNCATE ON TABLE public."branch_member_permissions" TO "service_role";
GRANT UPDATE ON TABLE public."branch_member_permissions" TO "service_role";
GRANT DELETE ON TABLE public."branch_memberships" TO "authenticated";
GRANT INSERT ON TABLE public."branch_memberships" TO "authenticated";
GRANT MAINTAIN ON TABLE public."branch_memberships" TO "authenticated";
GRANT REFERENCES ON TABLE public."branch_memberships" TO "authenticated";
GRANT SELECT ON TABLE public."branch_memberships" TO "authenticated";
GRANT TRIGGER ON TABLE public."branch_memberships" TO "authenticated";
GRANT TRUNCATE ON TABLE public."branch_memberships" TO "authenticated";
GRANT UPDATE ON TABLE public."branch_memberships" TO "authenticated";
GRANT DELETE ON TABLE public."branch_memberships" TO "service_role";
GRANT INSERT ON TABLE public."branch_memberships" TO "service_role";
GRANT MAINTAIN ON TABLE public."branch_memberships" TO "service_role";
GRANT REFERENCES ON TABLE public."branch_memberships" TO "service_role";
GRANT SELECT ON TABLE public."branch_memberships" TO "service_role";
GRANT TRIGGER ON TABLE public."branch_memberships" TO "service_role";
GRANT TRUNCATE ON TABLE public."branch_memberships" TO "service_role";
GRANT UPDATE ON TABLE public."branch_memberships" TO "service_role";
GRANT DELETE ON TABLE public."branch_transfers" TO "authenticated";
GRANT INSERT ON TABLE public."branch_transfers" TO "authenticated";
GRANT MAINTAIN ON TABLE public."branch_transfers" TO "authenticated";
GRANT REFERENCES ON TABLE public."branch_transfers" TO "authenticated";
GRANT SELECT ON TABLE public."branch_transfers" TO "authenticated";
GRANT TRIGGER ON TABLE public."branch_transfers" TO "authenticated";
GRANT TRUNCATE ON TABLE public."branch_transfers" TO "authenticated";
GRANT UPDATE ON TABLE public."branch_transfers" TO "authenticated";
GRANT DELETE ON TABLE public."branch_transfers" TO "service_role";
GRANT INSERT ON TABLE public."branch_transfers" TO "service_role";
GRANT MAINTAIN ON TABLE public."branch_transfers" TO "service_role";
GRANT REFERENCES ON TABLE public."branch_transfers" TO "service_role";
GRANT SELECT ON TABLE public."branch_transfers" TO "service_role";
GRANT TRIGGER ON TABLE public."branch_transfers" TO "service_role";
GRANT TRUNCATE ON TABLE public."branch_transfers" TO "service_role";
GRANT UPDATE ON TABLE public."branch_transfers" TO "service_role";
GRANT DELETE ON TABLE public."branches" TO "authenticated";
GRANT INSERT ON TABLE public."branches" TO "authenticated";
GRANT MAINTAIN ON TABLE public."branches" TO "authenticated";
GRANT REFERENCES ON TABLE public."branches" TO "authenticated";
GRANT SELECT ON TABLE public."branches" TO "authenticated";
GRANT TRIGGER ON TABLE public."branches" TO "authenticated";
GRANT TRUNCATE ON TABLE public."branches" TO "authenticated";
GRANT UPDATE ON TABLE public."branches" TO "authenticated";
GRANT DELETE ON TABLE public."branches" TO "service_role";
GRANT INSERT ON TABLE public."branches" TO "service_role";
GRANT MAINTAIN ON TABLE public."branches" TO "service_role";
GRANT REFERENCES ON TABLE public."branches" TO "service_role";
GRANT SELECT ON TABLE public."branches" TO "service_role";
GRANT TRIGGER ON TABLE public."branches" TO "service_role";
GRANT TRUNCATE ON TABLE public."branches" TO "service_role";
GRANT UPDATE ON TABLE public."branches" TO "service_role";
GRANT INSERT ON TABLE public."cashbook_transfers" TO "authenticated";
GRANT SELECT ON TABLE public."cashbook_transfers" TO "authenticated";
GRANT UPDATE ON TABLE public."cashbook_transfers" TO "authenticated";
GRANT DELETE ON TABLE public."cashbook_transfers" TO "service_role";
GRANT INSERT ON TABLE public."cashbook_transfers" TO "service_role";
GRANT MAINTAIN ON TABLE public."cashbook_transfers" TO "service_role";
GRANT REFERENCES ON TABLE public."cashbook_transfers" TO "service_role";
GRANT SELECT ON TABLE public."cashbook_transfers" TO "service_role";
GRANT TRIGGER ON TABLE public."cashbook_transfers" TO "service_role";
GRANT TRUNCATE ON TABLE public."cashbook_transfers" TO "service_role";
GRANT UPDATE ON TABLE public."cashbook_transfers" TO "service_role";
GRANT DELETE ON TABLE public."currency_exchange_rates" TO "authenticated";
GRANT INSERT ON TABLE public."currency_exchange_rates" TO "authenticated";
GRANT MAINTAIN ON TABLE public."currency_exchange_rates" TO "authenticated";
GRANT REFERENCES ON TABLE public."currency_exchange_rates" TO "authenticated";
GRANT SELECT ON TABLE public."currency_exchange_rates" TO "authenticated";
GRANT TRIGGER ON TABLE public."currency_exchange_rates" TO "authenticated";
GRANT TRUNCATE ON TABLE public."currency_exchange_rates" TO "authenticated";
GRANT UPDATE ON TABLE public."currency_exchange_rates" TO "authenticated";
GRANT DELETE ON TABLE public."currency_exchange_rates" TO "service_role";
GRANT INSERT ON TABLE public."currency_exchange_rates" TO "service_role";
GRANT MAINTAIN ON TABLE public."currency_exchange_rates" TO "service_role";
GRANT REFERENCES ON TABLE public."currency_exchange_rates" TO "service_role";
GRANT SELECT ON TABLE public."currency_exchange_rates" TO "service_role";
GRANT TRIGGER ON TABLE public."currency_exchange_rates" TO "service_role";
GRANT TRUNCATE ON TABLE public."currency_exchange_rates" TO "service_role";
GRANT UPDATE ON TABLE public."currency_exchange_rates" TO "service_role";
GRANT DELETE ON TABLE public."customer_payments" TO "authenticated";
GRANT INSERT ON TABLE public."customer_payments" TO "authenticated";
GRANT MAINTAIN ON TABLE public."customer_payments" TO "authenticated";
GRANT REFERENCES ON TABLE public."customer_payments" TO "authenticated";
GRANT SELECT ON TABLE public."customer_payments" TO "authenticated";
GRANT TRIGGER ON TABLE public."customer_payments" TO "authenticated";
GRANT TRUNCATE ON TABLE public."customer_payments" TO "authenticated";
GRANT UPDATE ON TABLE public."customer_payments" TO "authenticated";
GRANT DELETE ON TABLE public."customer_payments" TO "service_role";
GRANT INSERT ON TABLE public."customer_payments" TO "service_role";
GRANT MAINTAIN ON TABLE public."customer_payments" TO "service_role";
GRANT REFERENCES ON TABLE public."customer_payments" TO "service_role";
GRANT SELECT ON TABLE public."customer_payments" TO "service_role";
GRANT TRIGGER ON TABLE public."customer_payments" TO "service_role";
GRANT TRUNCATE ON TABLE public."customer_payments" TO "service_role";
GRANT UPDATE ON TABLE public."customer_payments" TO "service_role";
GRANT DELETE ON TABLE public."customer_refunds" TO "authenticated";
GRANT INSERT ON TABLE public."customer_refunds" TO "authenticated";
GRANT MAINTAIN ON TABLE public."customer_refunds" TO "authenticated";
GRANT REFERENCES ON TABLE public."customer_refunds" TO "authenticated";
GRANT SELECT ON TABLE public."customer_refunds" TO "authenticated";
GRANT TRIGGER ON TABLE public."customer_refunds" TO "authenticated";
GRANT TRUNCATE ON TABLE public."customer_refunds" TO "authenticated";
GRANT UPDATE ON TABLE public."customer_refunds" TO "authenticated";
GRANT DELETE ON TABLE public."customer_refunds" TO "service_role";
GRANT INSERT ON TABLE public."customer_refunds" TO "service_role";
GRANT MAINTAIN ON TABLE public."customer_refunds" TO "service_role";
GRANT REFERENCES ON TABLE public."customer_refunds" TO "service_role";
GRANT SELECT ON TABLE public."customer_refunds" TO "service_role";
GRANT TRIGGER ON TABLE public."customer_refunds" TO "service_role";
GRANT TRUNCATE ON TABLE public."customer_refunds" TO "service_role";
GRANT UPDATE ON TABLE public."customer_refunds" TO "service_role";
GRANT DELETE ON TABLE public."customers" TO "authenticated";
GRANT INSERT ON TABLE public."customers" TO "authenticated";
GRANT MAINTAIN ON TABLE public."customers" TO "authenticated";
GRANT REFERENCES ON TABLE public."customers" TO "authenticated";
GRANT SELECT ON TABLE public."customers" TO "authenticated";
GRANT TRIGGER ON TABLE public."customers" TO "authenticated";
GRANT TRUNCATE ON TABLE public."customers" TO "authenticated";
GRANT UPDATE ON TABLE public."customers" TO "authenticated";
GRANT DELETE ON TABLE public."customers" TO "service_role";
GRANT INSERT ON TABLE public."customers" TO "service_role";
GRANT MAINTAIN ON TABLE public."customers" TO "service_role";
GRANT REFERENCES ON TABLE public."customers" TO "service_role";
GRANT SELECT ON TABLE public."customers" TO "service_role";
GRANT TRIGGER ON TABLE public."customers" TO "service_role";
GRANT TRUNCATE ON TABLE public."customers" TO "service_role";
GRANT UPDATE ON TABLE public."customers" TO "service_role";
GRANT DELETE ON TABLE public."invoices" TO "authenticated";
GRANT INSERT ON TABLE public."invoices" TO "authenticated";
GRANT MAINTAIN ON TABLE public."invoices" TO "authenticated";
GRANT REFERENCES ON TABLE public."invoices" TO "authenticated";
GRANT SELECT ON TABLE public."invoices" TO "authenticated";
GRANT TRIGGER ON TABLE public."invoices" TO "authenticated";
GRANT TRUNCATE ON TABLE public."invoices" TO "authenticated";
GRANT UPDATE ON TABLE public."invoices" TO "authenticated";
GRANT DELETE ON TABLE public."invoices" TO "service_role";
GRANT INSERT ON TABLE public."invoices" TO "service_role";
GRANT MAINTAIN ON TABLE public."invoices" TO "service_role";
GRANT REFERENCES ON TABLE public."invoices" TO "service_role";
GRANT SELECT ON TABLE public."invoices" TO "service_role";
GRANT TRIGGER ON TABLE public."invoices" TO "service_role";
GRANT TRUNCATE ON TABLE public."invoices" TO "service_role";
GRANT UPDATE ON TABLE public."invoices" TO "service_role";
GRANT DELETE ON TABLE public."profiles" TO "authenticated";
GRANT INSERT ON TABLE public."profiles" TO "authenticated";
GRANT MAINTAIN ON TABLE public."profiles" TO "authenticated";
GRANT REFERENCES ON TABLE public."profiles" TO "authenticated";
GRANT SELECT ON TABLE public."profiles" TO "authenticated";
GRANT TRIGGER ON TABLE public."profiles" TO "authenticated";
GRANT TRUNCATE ON TABLE public."profiles" TO "authenticated";
GRANT UPDATE ON TABLE public."profiles" TO "authenticated";
GRANT DELETE ON TABLE public."profiles" TO "service_role";
GRANT INSERT ON TABLE public."profiles" TO "service_role";
GRANT MAINTAIN ON TABLE public."profiles" TO "service_role";
GRANT REFERENCES ON TABLE public."profiles" TO "service_role";
GRANT SELECT ON TABLE public."profiles" TO "service_role";
GRANT TRIGGER ON TABLE public."profiles" TO "service_role";
GRANT TRUNCATE ON TABLE public."profiles" TO "service_role";
GRANT UPDATE ON TABLE public."profiles" TO "service_role";
GRANT DELETE ON TABLE public."supplier_bills" TO "authenticated";
GRANT INSERT ON TABLE public."supplier_bills" TO "authenticated";
GRANT MAINTAIN ON TABLE public."supplier_bills" TO "authenticated";
GRANT REFERENCES ON TABLE public."supplier_bills" TO "authenticated";
GRANT SELECT ON TABLE public."supplier_bills" TO "authenticated";
GRANT TRIGGER ON TABLE public."supplier_bills" TO "authenticated";
GRANT TRUNCATE ON TABLE public."supplier_bills" TO "authenticated";
GRANT UPDATE ON TABLE public."supplier_bills" TO "authenticated";
GRANT DELETE ON TABLE public."supplier_bills" TO "service_role";
GRANT INSERT ON TABLE public."supplier_bills" TO "service_role";
GRANT MAINTAIN ON TABLE public."supplier_bills" TO "service_role";
GRANT REFERENCES ON TABLE public."supplier_bills" TO "service_role";
GRANT SELECT ON TABLE public."supplier_bills" TO "service_role";
GRANT TRIGGER ON TABLE public."supplier_bills" TO "service_role";
GRANT TRUNCATE ON TABLE public."supplier_bills" TO "service_role";
GRANT UPDATE ON TABLE public."supplier_bills" TO "service_role";
GRANT DELETE ON VIEW public."supplier_ledger_summary" TO "authenticated";
GRANT INSERT ON VIEW public."supplier_ledger_summary" TO "authenticated";
GRANT MAINTAIN ON VIEW public."supplier_ledger_summary" TO "authenticated";
GRANT REFERENCES ON VIEW public."supplier_ledger_summary" TO "authenticated";
GRANT SELECT ON VIEW public."supplier_ledger_summary" TO "authenticated";
GRANT TRIGGER ON VIEW public."supplier_ledger_summary" TO "authenticated";
GRANT TRUNCATE ON VIEW public."supplier_ledger_summary" TO "authenticated";
GRANT UPDATE ON VIEW public."supplier_ledger_summary" TO "authenticated";
GRANT DELETE ON VIEW public."supplier_ledger_summary" TO "service_role";
GRANT INSERT ON VIEW public."supplier_ledger_summary" TO "service_role";
GRANT MAINTAIN ON VIEW public."supplier_ledger_summary" TO "service_role";
GRANT REFERENCES ON VIEW public."supplier_ledger_summary" TO "service_role";
GRANT SELECT ON VIEW public."supplier_ledger_summary" TO "service_role";
GRANT TRIGGER ON VIEW public."supplier_ledger_summary" TO "service_role";
GRANT TRUNCATE ON VIEW public."supplier_ledger_summary" TO "service_role";
GRANT UPDATE ON VIEW public."supplier_ledger_summary" TO "service_role";
GRANT DELETE ON VIEW public."supplier_payment_statement" TO "authenticated";
GRANT INSERT ON VIEW public."supplier_payment_statement" TO "authenticated";
GRANT MAINTAIN ON VIEW public."supplier_payment_statement" TO "authenticated";
GRANT REFERENCES ON VIEW public."supplier_payment_statement" TO "authenticated";
GRANT SELECT ON VIEW public."supplier_payment_statement" TO "authenticated";
GRANT TRIGGER ON VIEW public."supplier_payment_statement" TO "authenticated";
GRANT TRUNCATE ON VIEW public."supplier_payment_statement" TO "authenticated";
GRANT UPDATE ON VIEW public."supplier_payment_statement" TO "authenticated";
GRANT DELETE ON VIEW public."supplier_payment_statement" TO "service_role";
GRANT INSERT ON VIEW public."supplier_payment_statement" TO "service_role";
GRANT MAINTAIN ON VIEW public."supplier_payment_statement" TO "service_role";
GRANT REFERENCES ON VIEW public."supplier_payment_statement" TO "service_role";
GRANT SELECT ON VIEW public."supplier_payment_statement" TO "service_role";
GRANT TRIGGER ON VIEW public."supplier_payment_statement" TO "service_role";
GRANT TRUNCATE ON VIEW public."supplier_payment_statement" TO "service_role";
GRANT UPDATE ON VIEW public."supplier_payment_statement" TO "service_role";
GRANT DELETE ON TABLE public."supplier_payments" TO "authenticated";
GRANT INSERT ON TABLE public."supplier_payments" TO "authenticated";
GRANT MAINTAIN ON TABLE public."supplier_payments" TO "authenticated";
GRANT REFERENCES ON TABLE public."supplier_payments" TO "authenticated";
GRANT SELECT ON TABLE public."supplier_payments" TO "authenticated";
GRANT TRIGGER ON TABLE public."supplier_payments" TO "authenticated";
GRANT TRUNCATE ON TABLE public."supplier_payments" TO "authenticated";
GRANT UPDATE ON TABLE public."supplier_payments" TO "authenticated";
GRANT DELETE ON TABLE public."supplier_payments" TO "service_role";
GRANT INSERT ON TABLE public."supplier_payments" TO "service_role";
GRANT MAINTAIN ON TABLE public."supplier_payments" TO "service_role";
GRANT REFERENCES ON TABLE public."supplier_payments" TO "service_role";
GRANT SELECT ON TABLE public."supplier_payments" TO "service_role";
GRANT TRIGGER ON TABLE public."supplier_payments" TO "service_role";
GRANT TRUNCATE ON TABLE public."supplier_payments" TO "service_role";
GRANT UPDATE ON TABLE public."supplier_payments" TO "service_role";
GRANT DELETE ON TABLE public."suppliers" TO "authenticated";
GRANT INSERT ON TABLE public."suppliers" TO "authenticated";
GRANT MAINTAIN ON TABLE public."suppliers" TO "authenticated";
GRANT REFERENCES ON TABLE public."suppliers" TO "authenticated";
GRANT SELECT ON TABLE public."suppliers" TO "authenticated";
GRANT TRIGGER ON TABLE public."suppliers" TO "authenticated";
GRANT TRUNCATE ON TABLE public."suppliers" TO "authenticated";
GRANT UPDATE ON TABLE public."suppliers" TO "authenticated";
GRANT DELETE ON TABLE public."suppliers" TO "service_role";
GRANT INSERT ON TABLE public."suppliers" TO "service_role";
GRANT MAINTAIN ON TABLE public."suppliers" TO "service_role";
GRANT REFERENCES ON TABLE public."suppliers" TO "service_role";
GRANT SELECT ON TABLE public."suppliers" TO "service_role";
GRANT TRIGGER ON TABLE public."suppliers" TO "service_role";
GRANT TRUNCATE ON TABLE public."suppliers" TO "service_role";
GRANT UPDATE ON TABLE public."suppliers" TO "service_role";
GRANT DELETE ON TABLE public."tickets" TO "authenticated";
GRANT INSERT ON TABLE public."tickets" TO "authenticated";
GRANT MAINTAIN ON TABLE public."tickets" TO "authenticated";
GRANT REFERENCES ON TABLE public."tickets" TO "authenticated";
GRANT SELECT ON TABLE public."tickets" TO "authenticated";
GRANT TRIGGER ON TABLE public."tickets" TO "authenticated";
GRANT TRUNCATE ON TABLE public."tickets" TO "authenticated";
GRANT UPDATE ON TABLE public."tickets" TO "authenticated";
GRANT DELETE ON TABLE public."tickets" TO "service_role";
GRANT INSERT ON TABLE public."tickets" TO "service_role";
GRANT MAINTAIN ON TABLE public."tickets" TO "service_role";
GRANT REFERENCES ON TABLE public."tickets" TO "service_role";
GRANT SELECT ON TABLE public."tickets" TO "service_role";
GRANT TRIGGER ON TABLE public."tickets" TO "service_role";
GRANT TRUNCATE ON TABLE public."tickets" TO "service_role";
GRANT UPDATE ON TABLE public."tickets" TO "service_role";
GRANT DELETE ON TABLE public."transactions" TO "authenticated";
GRANT INSERT ON TABLE public."transactions" TO "authenticated";
GRANT MAINTAIN ON TABLE public."transactions" TO "authenticated";
GRANT REFERENCES ON TABLE public."transactions" TO "authenticated";
GRANT SELECT ON TABLE public."transactions" TO "authenticated";
GRANT TRIGGER ON TABLE public."transactions" TO "authenticated";
GRANT TRUNCATE ON TABLE public."transactions" TO "authenticated";
GRANT UPDATE ON TABLE public."transactions" TO "authenticated";
GRANT DELETE ON TABLE public."transactions" TO "service_role";
GRANT INSERT ON TABLE public."transactions" TO "service_role";
GRANT MAINTAIN ON TABLE public."transactions" TO "service_role";
GRANT REFERENCES ON TABLE public."transactions" TO "service_role";
GRANT SELECT ON TABLE public."transactions" TO "service_role";
GRANT TRIGGER ON TABLE public."transactions" TO "service_role";
GRANT TRUNCATE ON TABLE public."transactions" TO "service_role";
GRANT UPDATE ON TABLE public."transactions" TO "service_role";
GRANT DELETE ON TABLE public."umrah_arrangements" TO "authenticated";
GRANT INSERT ON TABLE public."umrah_arrangements" TO "authenticated";
GRANT MAINTAIN ON TABLE public."umrah_arrangements" TO "authenticated";
GRANT REFERENCES ON TABLE public."umrah_arrangements" TO "authenticated";
GRANT SELECT ON TABLE public."umrah_arrangements" TO "authenticated";
GRANT TRIGGER ON TABLE public."umrah_arrangements" TO "authenticated";
GRANT TRUNCATE ON TABLE public."umrah_arrangements" TO "authenticated";
GRANT UPDATE ON TABLE public."umrah_arrangements" TO "authenticated";
GRANT DELETE ON TABLE public."umrah_arrangements" TO "service_role";
GRANT INSERT ON TABLE public."umrah_arrangements" TO "service_role";
GRANT MAINTAIN ON TABLE public."umrah_arrangements" TO "service_role";
GRANT REFERENCES ON TABLE public."umrah_arrangements" TO "service_role";
GRANT SELECT ON TABLE public."umrah_arrangements" TO "service_role";
GRANT TRIGGER ON TABLE public."umrah_arrangements" TO "service_role";
GRANT TRUNCATE ON TABLE public."umrah_arrangements" TO "service_role";
GRANT UPDATE ON TABLE public."umrah_arrangements" TO "service_role";
GRANT DELETE ON TABLE public."umrah_cases" TO "authenticated";
GRANT INSERT ON TABLE public."umrah_cases" TO "authenticated";
GRANT MAINTAIN ON TABLE public."umrah_cases" TO "authenticated";
GRANT REFERENCES ON TABLE public."umrah_cases" TO "authenticated";
GRANT SELECT ON TABLE public."umrah_cases" TO "authenticated";
GRANT TRIGGER ON TABLE public."umrah_cases" TO "authenticated";
GRANT TRUNCATE ON TABLE public."umrah_cases" TO "authenticated";
GRANT UPDATE ON TABLE public."umrah_cases" TO "authenticated";
GRANT DELETE ON TABLE public."umrah_cases" TO "service_role";
GRANT INSERT ON TABLE public."umrah_cases" TO "service_role";
GRANT MAINTAIN ON TABLE public."umrah_cases" TO "service_role";
GRANT REFERENCES ON TABLE public."umrah_cases" TO "service_role";
GRANT SELECT ON TABLE public."umrah_cases" TO "service_role";
GRANT TRIGGER ON TABLE public."umrah_cases" TO "service_role";
GRANT TRUNCATE ON TABLE public."umrah_cases" TO "service_role";
GRANT UPDATE ON TABLE public."umrah_cases" TO "service_role";
GRANT DELETE ON TABLE public."umrah_groups" TO "authenticated";
GRANT INSERT ON TABLE public."umrah_groups" TO "authenticated";
GRANT MAINTAIN ON TABLE public."umrah_groups" TO "authenticated";
GRANT REFERENCES ON TABLE public."umrah_groups" TO "authenticated";
GRANT SELECT ON TABLE public."umrah_groups" TO "authenticated";
GRANT TRIGGER ON TABLE public."umrah_groups" TO "authenticated";
GRANT TRUNCATE ON TABLE public."umrah_groups" TO "authenticated";
GRANT UPDATE ON TABLE public."umrah_groups" TO "authenticated";
GRANT DELETE ON TABLE public."umrah_groups" TO "service_role";
GRANT INSERT ON TABLE public."umrah_groups" TO "service_role";
GRANT MAINTAIN ON TABLE public."umrah_groups" TO "service_role";
GRANT REFERENCES ON TABLE public."umrah_groups" TO "service_role";
GRANT SELECT ON TABLE public."umrah_groups" TO "service_role";
GRANT TRIGGER ON TABLE public."umrah_groups" TO "service_role";
GRANT TRUNCATE ON TABLE public."umrah_groups" TO "service_role";
GRANT UPDATE ON TABLE public."umrah_groups" TO "service_role";
GRANT DELETE ON TABLE public."umrah_pilgrims" TO "authenticated";
GRANT INSERT ON TABLE public."umrah_pilgrims" TO "authenticated";
GRANT MAINTAIN ON TABLE public."umrah_pilgrims" TO "authenticated";
GRANT REFERENCES ON TABLE public."umrah_pilgrims" TO "authenticated";
GRANT SELECT ON TABLE public."umrah_pilgrims" TO "authenticated";
GRANT TRIGGER ON TABLE public."umrah_pilgrims" TO "authenticated";
GRANT TRUNCATE ON TABLE public."umrah_pilgrims" TO "authenticated";
GRANT UPDATE ON TABLE public."umrah_pilgrims" TO "authenticated";
GRANT DELETE ON TABLE public."umrah_pilgrims" TO "service_role";
GRANT INSERT ON TABLE public."umrah_pilgrims" TO "service_role";
GRANT MAINTAIN ON TABLE public."umrah_pilgrims" TO "service_role";
GRANT REFERENCES ON TABLE public."umrah_pilgrims" TO "service_role";
GRANT SELECT ON TABLE public."umrah_pilgrims" TO "service_role";
GRANT TRIGGER ON TABLE public."umrah_pilgrims" TO "service_role";
GRANT TRUNCATE ON TABLE public."umrah_pilgrims" TO "service_role";
GRANT UPDATE ON TABLE public."umrah_pilgrims" TO "service_role";
GRANT DELETE ON TABLE public."visas" TO "authenticated";
GRANT INSERT ON TABLE public."visas" TO "authenticated";
GRANT MAINTAIN ON TABLE public."visas" TO "authenticated";
GRANT REFERENCES ON TABLE public."visas" TO "authenticated";
GRANT SELECT ON TABLE public."visas" TO "authenticated";
GRANT TRIGGER ON TABLE public."visas" TO "authenticated";
GRANT TRUNCATE ON TABLE public."visas" TO "authenticated";
GRANT UPDATE ON TABLE public."visas" TO "authenticated";
GRANT DELETE ON TABLE public."visas" TO "service_role";
GRANT INSERT ON TABLE public."visas" TO "service_role";
GRANT MAINTAIN ON TABLE public."visas" TO "service_role";
GRANT REFERENCES ON TABLE public."visas" TO "service_role";
GRANT SELECT ON TABLE public."visas" TO "service_role";
GRANT TRIGGER ON TABLE public."visas" TO "service_role";
GRANT TRUNCATE ON TABLE public."visas" TO "service_role";
GRANT UPDATE ON TABLE public."visas" TO "service_role";
GRANT SELECT ON TABLE public."vouchers" TO "authenticated";
GRANT DELETE ON TABLE public."vouchers" TO "service_role";
GRANT INSERT ON TABLE public."vouchers" TO "service_role";
GRANT MAINTAIN ON TABLE public."vouchers" TO "service_role";
GRANT REFERENCES ON TABLE public."vouchers" TO "service_role";
GRANT SELECT ON TABLE public."vouchers" TO "service_role";
GRANT TRIGGER ON TABLE public."vouchers" TO "service_role";
GRANT TRUNCATE ON TABLE public."vouchers" TO "service_role";
GRANT UPDATE ON TABLE public."vouchers" TO "service_role";
-- End full catalog-derived V11 object layer
