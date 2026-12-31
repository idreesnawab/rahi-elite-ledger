-- RAHI ELITE V11: agency profiles and party ledgers (additive only)
create table if not exists public.agency_parties (
  id uuid primary key default gen_random_uuid(),
  branch_id uuid not null references public.branches(id) on delete restrict,
  party_type text not null check (party_type in ('agent','company','bank','passenger')),
  name text not null,
  agency_name text,
  phone text,
  mobile text,
  email text,
  address text,
  passport text,
  cnic text,
  opening_balance numeric(14,2) not null default 0 check (opening_balance >= 0),
  opening_side text not null default 'debit' check (opening_side in ('debit','credit')),
  currency text not null default 'PKR' check (currency in ('PKR','SAR','USD')),
  notes text,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (id, branch_id)
);
create index if not exists agency_parties_branch_type_idx on public.agency_parties(branch_id,party_type,is_active,name);

create table if not exists public.agency_party_ledger (
  id uuid primary key default gen_random_uuid(),
  branch_id uuid not null references public.branches(id) on delete restrict,
  party_id uuid not null,
  entry_date date not null default current_date,
  entry_no text not null,
  details text not null,
  debit numeric(14,2) not null default 0 check (debit >= 0),
  credit numeric(14,2) not null default 0 check (credit >= 0),
  currency text not null default 'PKR' check (currency in ('PKR','SAR','USD')),
  reference text,
  created_at timestamptz not null default now(),
  constraint agency_party_ledger_party_branch_fkey foreign key (party_id,branch_id)
    references public.agency_parties(id,branch_id) on delete restrict,
  constraint agency_party_ledger_one_side check ((debit > 0 and credit = 0) or (credit > 0 and debit = 0))
);
create index if not exists agency_party_ledger_party_date_idx on public.agency_party_ledger(branch_id,party_id,entry_date,created_at);

alter table public.agency_parties enable row level security;
alter table public.agency_party_ledger enable row level security;

drop policy if exists agency_parties_select on public.agency_parties;
create policy agency_parties_select on public.agency_parties for select to authenticated
using (v11_has_permission(branch_id, case when party_type='passenger' then 'customers' else 'suppliers' end, 'view'));
drop policy if exists agency_parties_insert on public.agency_parties;
create policy agency_parties_insert on public.agency_parties for insert to authenticated
with check (v11_has_permission(branch_id, case when party_type='passenger' then 'customers' else 'suppliers' end, 'add'));
drop policy if exists agency_parties_update on public.agency_parties;
create policy agency_parties_update on public.agency_parties for update to authenticated
using (v11_has_permission(branch_id, case when party_type='passenger' then 'customers' else 'suppliers' end, 'edit'))
with check (v11_has_permission(branch_id, case when party_type='passenger' then 'customers' else 'suppliers' end, 'edit'));
drop policy if exists agency_parties_delete on public.agency_parties;
create policy agency_parties_delete on public.agency_parties for delete to authenticated
using (v11_has_permission(branch_id, case when party_type='passenger' then 'customers' else 'suppliers' end, 'delete'));

drop policy if exists agency_party_ledger_select on public.agency_party_ledger;
create policy agency_party_ledger_select on public.agency_party_ledger for select to authenticated
using (v11_has_permission(branch_id, case when exists(select 1 from public.agency_parties p where p.id=party_id and p.branch_id=agency_party_ledger.branch_id and p.party_type='passenger') then 'customers' else 'suppliers' end, 'view'));
drop policy if exists agency_party_ledger_insert on public.agency_party_ledger;
create policy agency_party_ledger_insert on public.agency_party_ledger for insert to authenticated
with check (v11_has_permission(branch_id, case when exists(select 1 from public.agency_parties p where p.id=party_id and p.branch_id=agency_party_ledger.branch_id and p.party_type='passenger') then 'customers' else 'suppliers' end, 'add'));
drop policy if exists agency_party_ledger_update on public.agency_party_ledger;
create policy agency_party_ledger_update on public.agency_party_ledger for update to authenticated
using (v11_has_permission(branch_id, case when exists(select 1 from public.agency_parties p where p.id=party_id and p.branch_id=agency_party_ledger.branch_id and p.party_type='passenger') then 'customers' else 'suppliers' end, 'edit'))
with check (v11_has_permission(branch_id, case when exists(select 1 from public.agency_parties p where p.id=party_id and p.branch_id=agency_party_ledger.branch_id and p.party_type='passenger') then 'customers' else 'suppliers' end, 'edit'));
drop policy if exists agency_party_ledger_delete on public.agency_party_ledger;
create policy agency_party_ledger_delete on public.agency_party_ledger for delete to authenticated
using (v11_has_permission(branch_id, case when exists(select 1 from public.agency_parties p where p.id=party_id and p.branch_id=agency_party_ledger.branch_id and p.party_type='passenger') then 'customers' else 'suppliers' end, 'delete'));

comment on table public.agency_parties is 'Branch-scoped agent, company, bank and passenger profiles for RAHI ELITE Ledger V11.';
comment on table public.agency_party_ledger is 'Debit/credit statement entries for agency party profiles; opening balance is held on profile.';
