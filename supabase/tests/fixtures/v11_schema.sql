do $$ begin create role anon; exception when duplicate_object then null; end $$;
do $$ begin create role authenticated; exception when duplicate_object then null; end $$;
do $block$ begin create role service_role; exception when duplicate_object then null; end $block$;
do $block$ begin create role supabase_admin; exception when duplicate_object then null; end $block$;
alter default privileges in schema public grant execute on functions to anon, authenticated;
alter default privileges in schema public grant all on tables to anon;
alter default privileges in schema public grant all on sequences to anon;
alter default privileges for role supabase_admin in schema public grant all on tables to anon;
alter default privileges for role supabase_admin in schema public grant all on sequences to anon;
alter default privileges for role supabase_admin in schema public grant execute on functions to anon, public;
create schema if not exists auth;
create table auth.users(id uuid primary key);
create or replace function auth.uid() returns uuid language sql stable as $function$ select '11111111-1111-4111-8111-111111111111'::uuid $function$;

create table public.branches(id uuid primary key default gen_random_uuid(), is_active boolean not null default true);
create table public.customers(id uuid primary key default gen_random_uuid(), branch_id uuid, name text);
create table public.bookings(id uuid primary key default gen_random_uuid(), branch_id uuid, customer_id uuid);
create table public.invoices(
 id uuid primary key default gen_random_uuid(), invoice_no text, customer_id uuid,
 amount numeric(14,2), paid numeric(14,2), status text, currency text,
 booking_id uuid, branch_id uuid
);
create table public.transactions(
 id uuid primary key default gen_random_uuid(), type text, category text, description text,
 amount numeric(14,2), customer_id uuid, booking_id uuid, transaction_date date,
 currency text, branch_id uuid, transfer_id uuid
);
create table public.customer_payments(
 id uuid primary key default gen_random_uuid(), customer_id uuid, invoice_id uuid,
 amount numeric(14,2), currency text, payment_date date, payment_method text,
 reference text, notes text, transaction_id uuid, created_by uuid, branch_id uuid
);
create table public.branch_transfers(
 id uuid primary key default gen_random_uuid(), from_branch_id uuid, to_branch_id uuid,
 amount numeric(14,2), currency text, transfer_date date,
 status text not null default 'pending' check(status in ('pending','approved','rejected','completed','cancelled')),
 notes text, requested_by uuid, approved_by uuid, completed_by uuid, created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);

create or replace function public.receive_customer_payment(uuid,numeric,date,text,text,text) returns jsonb language sql as $legacy$ select '{}'::jsonb $legacy$;

create or replace function public.v11_can_manage_branch(uuid) returns boolean
language sql stable as $$ select true $$;
create or replace function public.is_owner() returns boolean
language sql stable as $fn$ select true $fn$;
create or replace function public.has_branch_access(p_branch_id uuid) returns boolean
language sql stable as $fn$ select true $fn$;
create or replace function public.v11_is_manager_for_branch(uuid) returns boolean
language sql stable as $$ select true $$;

-- Additional tables required by the granular-permissions migration.
create table public.profiles(id uuid primary key references auth.users(id), full_name text, role text);
create table public.branch_memberships(
 id uuid primary key default gen_random_uuid(), branch_id uuid references public.branches(id),
 user_id uuid references auth.users(id), role text, is_active boolean default true
);
create table public.tickets(id uuid primary key default gen_random_uuid(),branch_id uuid,customer_id uuid,booking_id uuid);
create table public.visas(id uuid primary key default gen_random_uuid(),branch_id uuid,customer_id uuid);
create table public.umrah_cases(id uuid primary key default gen_random_uuid(),branch_id uuid,customer_id uuid);
alter table public.tickets add column if not exists invoice_id uuid;
alter table public.visas add column if not exists invoice_id uuid;
alter table public.umrah_cases add column if not exists invoice_id uuid;
alter table public.umrah_cases add column if not exists created_by uuid;

create table public.suppliers(id uuid primary key default gen_random_uuid(),branch_id uuid,name text);
create table public.supplier_bills(id uuid primary key default gen_random_uuid(),branch_id uuid,supplier_id uuid,bill_no text,bill_date date not null default current_date,total_amount numeric not null default 0,paid_amount numeric not null default 0,currency text not null default 'PKR',status text not null default 'open');
create table public.supplier_payments(id uuid primary key default gen_random_uuid(),branch_id uuid,supplier_id uuid,bill_id uuid references public.supplier_bills(id),amount numeric not null default 0,currency text not null default 'PKR',payment_date date not null default current_date,transaction_id uuid references public.transactions(id),payment_method text,reference text);

-- Minimal SECURITY DEFINER accounting RPCs used to test permission-guard migrations.
create or replace function public.create_supplier_bill(p_supplier_id uuid,p_bill_no text,p_bill_date date,p_amount numeric,p_currency text,p_notes text)
returns jsonb language plpgsql security definer as $f$
declare v_branch_id uuid;
begin
  if not public.v11_can_manage_branch(v_branch_id) then raise exception 'Manager or owner access required'; end if;
  return '{}'::jsonb;
end;
$f$;
create or replace function public.pay_supplier_bill(p_bill_id uuid,p_amount numeric,p_payment_date date,p_payment_method text,p_reference text,p_notes text,p_request_id uuid)
returns jsonb language plpgsql security definer as $f$
declare v_existing public.supplier_payments%rowtype; v_bill public.supplier_bills%rowtype;
begin
  if not public.v11_can_manage_branch(v_existing.branch_id) then raise exception 'Branch access denied'; end if;
  if not public.v11_can_manage_branch(v_bill.branch_id) then raise exception 'Manager or owner access required'; end if;
  return '{}'::jsonb;
end;
$f$;
create or replace function public.receive_customer_payment(p_invoice_id uuid,p_amount numeric,p_payment_date date,p_payment_method text,p_reference text,p_notes text)
returns jsonb language plpgsql security definer as $f$
declare v_invoice public.invoices%rowtype;
begin
  if not public.v11_can_manage_branch(v_invoice.branch_id) then raise exception 'Manager or owner access required'; end if;
  return '{}'::jsonb;
end;
$f$;
create or replace function public.receive_customer_payment(p_invoice_id uuid,p_amount numeric,p_payment_date date,p_payment_method text,p_reference text,p_notes text,p_request_id uuid)
returns jsonb language plpgsql security definer as $f$
declare v_invoice public.invoices%rowtype; v_existing record;
begin
  if not public.v11_can_manage_branch(v_existing.branch_id) then raise exception 'Branch access denied'; end if;
  if not public.v11_can_manage_branch(v_invoice.branch_id) then raise exception 'Manager or owner access required'; end if;
  return '{}'::jsonb;
end;
$f$;
create or replace function public.refund_customer_payment(p_payment_id uuid,p_amount numeric,p_refund_date date,p_payment_method text,p_reference text,p_notes text,p_request_id uuid)
returns jsonb language plpgsql security definer as $f$
declare v_existing_branch uuid; v_payment record;
begin
  if not public.v11_can_manage_branch(v_existing_branch) then raise exception 'Branch access denied'; end if;
  if not public.v11_can_manage_branch(v_payment.branch_id) then raise exception 'Manager or owner access required'; end if;
  return '{}'::jsonb;
end;
$f$;

-- Include audit-user columns present in the live V11 schema for index migration tests.
alter table public.supplier_bills add column if not exists created_by uuid;
alter table public.supplier_payments add column if not exists created_by uuid;
alter table public.umrah_cases add column if not exists created_by uuid;


-- The fixture represents the pre-existing production V11 schema. In production,
-- these baseline tables already have RLS enabled; model that baseline here so
-- the final audit tests regressions rather than failing on an incomplete fixture.
DO $$
DECLARE r record;
BEGIN
  FOR r IN SELECT schemaname, tablename
           FROM pg_tables
           WHERE schemaname = 'public'
  LOOP
    EXECUTE format('ALTER TABLE %I.%I ENABLE ROW LEVEL SECURITY', r.schemaname, r.tablename);
  END LOOP;
END $$;


-- Match the hardened production definitions for the three legacy fixture RPCs.
ALTER FUNCTION public.create_supplier_bill(uuid,text,date,numeric,text,text)
  SET search_path = pg_catalog, public;
ALTER FUNCTION public.pay_supplier_bill(uuid,numeric,date,text,text,text,uuid)
  SET search_path = pg_catalog, public;
ALTER FUNCTION public.receive_customer_payment(uuid,numeric,date,text,text,text)
  SET search_path = pg_catalog, public;
