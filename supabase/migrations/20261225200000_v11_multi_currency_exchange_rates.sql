create table if not exists public.currency_exchange_rates (
  id uuid primary key default gen_random_uuid(),
  branch_id uuid not null references public.branches(id) on delete cascade,
  from_currency text not null check (from_currency in ('PKR','SAR','USD')),
  to_currency text not null check (to_currency in ('PKR','SAR','USD')),
  rate numeric(20,8) not null check (rate > 0),
  effective_date date not null default current_date,
  notes text,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint currency_exchange_rates_pair_check check (from_currency <> to_currency),
  constraint currency_exchange_rates_branch_pair_date_unique unique (branch_id,from_currency,to_currency,effective_date)
);
create index if not exists currency_exchange_rates_branch_date_idx
  on public.currency_exchange_rates(branch_id,effective_date desc);
alter table public.currency_exchange_rates enable row level security;
revoke all on public.currency_exchange_rates from public, anon;
grant select,insert,update,delete on public.currency_exchange_rates to authenticated;
drop policy if exists currency_rates_select_permission on public.currency_exchange_rates;
create policy currency_rates_select_permission on public.currency_exchange_rates
  for select to authenticated using (public.v11_has_permission(branch_id,'currency_rates','view'));
drop policy if exists currency_rates_insert_permission on public.currency_exchange_rates;
create policy currency_rates_insert_permission on public.currency_exchange_rates
  for insert to authenticated with check (public.v11_has_permission(branch_id,'currency_rates','add') and created_by = (select auth.uid()));
drop policy if exists currency_rates_update_permission on public.currency_exchange_rates;
create policy currency_rates_update_permission on public.currency_exchange_rates
  for update to authenticated using (public.v11_has_permission(branch_id,'currency_rates','edit'))
  with check (public.v11_has_permission(branch_id,'currency_rates','edit'));
drop policy if exists currency_rates_delete_permission on public.currency_exchange_rates;
create policy currency_rates_delete_permission on public.currency_exchange_rates
  for delete to authenticated using (public.v11_has_permission(branch_id,'currency_rates','delete'));
