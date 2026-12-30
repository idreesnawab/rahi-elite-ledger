-- Phase D: branch-scoped booking-linked hotel and transport operations.
create unique index if not exists bookings_id_branch_unique on public.bookings(id,branch_id);
create unique index if not exists customers_id_branch_unique on public.customers(id,branch_id);
create unique index if not exists suppliers_id_branch_unique on public.suppliers(id,branch_id);
create table if not exists public.service_operations (
 id uuid primary key default gen_random_uuid(),
 branch_id uuid not null references public.branches(id) on delete cascade,
 booking_id uuid not null, customer_id uuid not null,
 service_type text not null check(service_type in ('hotel','transport')),
 service_name text not null check(length(trim(service_name)) between 1 and 180),
 location text, start_date date, end_date date, service_details text,
 supplier_id uuid, confirmation_reference text,
 cost_amount numeric(14,2) not null default 0 check(cost_amount>=0),
 customer_amount numeric(14,2) not null default 0 check(customer_amount>=0),
 currency text not null default 'PKR' check(currency in ('PKR','SAR','USD')),
 status text not null default 'requested' check(status in ('requested','confirmed','completed','cancelled')),
 notes text, created_by uuid references auth.users(id),
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 constraint service_operations_dates check(end_date is null or start_date is null or end_date>=start_date),
 constraint service_operations_booking_branch_fk foreign key(booking_id,branch_id) references public.bookings(id,branch_id) on delete restrict,
 constraint service_operations_customer_branch_fk foreign key(customer_id,branch_id) references public.customers(id,branch_id) on delete restrict,
 constraint service_operations_supplier_branch_fk foreign key(supplier_id,branch_id) references public.suppliers(id,branch_id) on delete restrict
);
create index if not exists service_operations_branch_created_idx on public.service_operations(branch_id,created_at desc);
create index if not exists service_operations_booking_idx on public.service_operations(booking_id);
alter table public.service_operations enable row level security;
revoke all on public.service_operations from public,anon;
grant select,insert,update,delete on public.service_operations to authenticated;
drop policy if exists service_operations_select on public.service_operations;
create policy service_operations_select on public.service_operations for select to authenticated using(public.v11_has_permission(branch_id,'bookings','view'));
drop policy if exists service_operations_insert on public.service_operations;
create policy service_operations_insert on public.service_operations for insert to authenticated with check(public.v11_has_permission(branch_id,'bookings','add') and (created_by is null or created_by=(select auth.uid())));
drop policy if exists service_operations_update on public.service_operations;
create policy service_operations_update on public.service_operations for update to authenticated using(public.v11_has_permission(branch_id,'bookings','edit')) with check(public.v11_has_permission(branch_id,'bookings','edit'));
drop policy if exists service_operations_delete on public.service_operations;
create policy service_operations_delete on public.service_operations for delete to authenticated using(public.v11_has_permission(branch_id,'bookings','delete'));
