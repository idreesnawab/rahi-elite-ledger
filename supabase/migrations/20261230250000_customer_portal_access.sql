-- Phase H: explicitly provisioned, customer-owned portal access.
-- The portal RPC returns an allowlisted customer-safe projection only.
create table if not exists public.customer_portal_access (
 id uuid primary key default gen_random_uuid(),
 branch_id uuid not null references public.branches(id) on delete cascade,
 customer_id uuid not null,
 auth_user_id uuid not null references auth.users(id) on delete restrict,
 is_active boolean not null default true,
 created_by uuid not null references auth.users(id),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 unique(auth_user_id),
 unique(branch_id,customer_id),
 constraint customer_portal_customer_branch_fk foreign key(customer_id,branch_id)
  references public.customers(id,branch_id) on delete restrict
);
create index if not exists customer_portal_access_customer_idx
 on public.customer_portal_access(branch_id,customer_id) where is_active;
alter table public.customer_portal_access enable row level security;
revoke all on public.customer_portal_access from public,anon;
grant select,insert,update on public.customer_portal_access to authenticated;
drop policy if exists customer_portal_access_staff_select on public.customer_portal_access;
create policy customer_portal_access_staff_select on public.customer_portal_access
 for select to authenticated using(public.v11_has_permission(branch_id,'customers','view'));
drop policy if exists customer_portal_access_staff_insert on public.customer_portal_access;
create policy customer_portal_access_staff_insert on public.customer_portal_access
 for insert to authenticated with check(
  public.v11_has_permission(branch_id,'customers','edit') and created_by=(select auth.uid())
 );
drop policy if exists customer_portal_access_staff_update on public.customer_portal_access;
create policy customer_portal_access_staff_update on public.customer_portal_access
 for update to authenticated using(public.v11_has_permission(branch_id,'customers','edit'))
 with check(public.v11_has_permission(branch_id,'customers','edit'));
create or replace function public.customer_portal_snapshot()
returns jsonb
language plpgsql
security definer
set search_path=public,pg_temp
as $fn$
declare
 v_uid uuid := auth.uid();
 v_access public.customer_portal_access%rowtype;
 v_customer jsonb;
 v_bookings jsonb;
 v_invoices jsonb;
 v_tickets jsonb;
 v_visas jsonb;
begin
 if v_uid is null or coalesce(auth.role(),'') <> 'authenticated' then
  raise exception 'Authentication required' using errcode='42501';
 end if;
 select * into v_access from public.customer_portal_access
  where auth_user_id=v_uid and is_active=true
  and exists(select 1 from public.branches b where b.id=customer_portal_access.branch_id and b.is_active=true);
 if not found then
  raise exception 'Customer portal access is not enabled for this account' using errcode='42501';
 end if;
 select jsonb_build_object('name',c.name,'email',c.email)
 into v_customer from public.customers c
 where c.id=v_access.customer_id and c.branch_id=v_access.branch_id;
 if v_customer is null then raise exception 'Customer record unavailable' using errcode='42501'; end if;
 select coalesce(jsonb_agg(jsonb_build_object(
  'service',b.booking_type,'destination',b.destination,'travel_date',b.travel_date,
  'return_date',b.return_date,'status',b.status
 ) order by b.created_at desc),'[]'::jsonb)
 into v_bookings from public.bookings b
 where b.customer_id=v_access.customer_id and b.branch_id=v_access.branch_id;
 select coalesce(jsonb_agg(jsonb_build_object(
  'invoice_no',i.invoice_no,'service_type',i.service_type,'issue_date',i.issue_date,
  'amount',i.amount,'paid',i.paid,'currency',i.currency,'status',i.status
 ) order by i.issue_date desc),'[]'::jsonb)
 into v_invoices from public.invoices i
 where i.customer_id=v_access.customer_id and i.branch_id=v_access.branch_id;
 select coalesce(jsonb_agg(jsonb_build_object(
  'airline',t.airline,'from_city',t.from_city,'to_city',t.to_city,
  'departure_date',t.departure_date,'return_date',t.return_date,'status',t.status
 ) order by t.departure_date desc),'[]'::jsonb)
 into v_tickets from public.tickets t
 where t.customer_id=v_access.customer_id and t.branch_id=v_access.branch_id;
 select coalesce(jsonb_agg(jsonb_build_object(
  'country',v.country,'visa_type',v.visa_type,'application_date',v.application_date,
  'expiry_date',v.expiry_date,'status',v.status
 ) order by v.application_date desc),'[]'::jsonb)
 into v_visas from public.visas v
 where v.customer_id=v_access.customer_id and v.branch_id=v_access.branch_id;
 return jsonb_build_object('customer',v_customer,'bookings',v_bookings,
  'invoices',v_invoices,'tickets',v_tickets,'visas',v_visas,
  'generated_at',now());
end $fn$;
revoke all on function public.customer_portal_snapshot() from public,anon;
grant execute on function public.customer_portal_snapshot() to authenticated;
