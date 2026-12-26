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
