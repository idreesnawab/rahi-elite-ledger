-- Full Umrah case, pilgrim, group and travel-arrangement management.
alter table public.umrah_cases add column if not exists group_id uuid, add column if not exists invoice_id uuid references public.invoices(id) on delete set null;
create table if not exists public.umrah_groups (
 id uuid primary key default gen_random_uuid(), branch_id uuid not null references public.branches(id) on delete cascade,
 group_no text not null, group_name text not null, departure_date date, return_date date, package_name text,
 status text not null default 'planning' check(status in ('planning','documents_pending','ready','departed','completed','cancelled')),
 notes text, created_by uuid references auth.users(id), created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 constraint umrah_groups_branch_no_unique unique(branch_id,group_no)
);
create table if not exists public.umrah_pilgrims (
 id uuid primary key default gen_random_uuid(), branch_id uuid not null references public.branches(id) on delete cascade,
 umrah_case_id uuid not null references public.umrah_cases(id) on delete cascade, full_name text not null,
 passport_number text, passport_expiry date, date_of_birth date, gender text check(gender is null or gender in ('Male','Female','Other')),
 nationality text, phone text, is_lead_pilgrim boolean not null default false, notes text, created_at timestamptz not null default now()
);
create table if not exists public.umrah_arrangements (
 id uuid primary key default gen_random_uuid(), branch_id uuid not null references public.branches(id) on delete cascade,
 umrah_case_id uuid not null references public.umrah_cases(id) on delete cascade,
 arrangement_type text not null check(arrangement_type in ('hotel','transport','flight')), provider text, city text, hotel_name text,
 check_in date, check_out date, room_details text, transport_mode text, pickup_location text, dropoff_location text,
 airline text, flight_number text, pnr text, departure_at timestamptz, arrival_at timestamptz,
 amount numeric(14,2) not null default 0 check(amount>=0), currency text not null default 'PKR' check(currency in ('PKR','SAR','USD')),
 reference text, notes text, created_by uuid references auth.users(id), created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(), constraint umrah_arrangements_dates_check check(check_out is null or check_in is null or check_out>=check_in)
);
alter table public.umrah_groups add constraint umrah_groups_id_branch_unique unique(id,branch_id);
alter table public.umrah_cases add constraint umrah_cases_id_branch_unique unique(id,branch_id);
alter table public.invoices add constraint invoices_id_branch_unique unique(id,branch_id);
alter table public.umrah_cases drop constraint if exists umrah_cases_group_id_fkey;
alter table public.umrah_cases add constraint umrah_cases_group_id_fkey foreign key(group_id,branch_id) references public.umrah_groups(id,branch_id) on delete set null (group_id);
alter table public.umrah_cases drop constraint if exists umrah_cases_invoice_id_branch_fkey;
alter table public.umrah_cases add constraint umrah_cases_invoice_id_branch_fkey foreign key(invoice_id,branch_id) references public.invoices(id,branch_id) on delete set null (invoice_id);
alter table public.umrah_pilgrims add constraint umrah_pilgrims_case_branch_fkey foreign key(umrah_case_id,branch_id) references public.umrah_cases(id,branch_id) on delete cascade;
alter table public.umrah_arrangements add constraint umrah_arrangements_case_branch_fkey foreign key(umrah_case_id,branch_id) references public.umrah_cases(id,branch_id) on delete cascade;
create index if not exists umrah_cases_group_idx on public.umrah_cases(group_id);
create index if not exists umrah_cases_invoice_idx on public.umrah_cases(invoice_id);
create index if not exists umrah_groups_branch_departure_idx on public.umrah_groups(branch_id,departure_date);
create index if not exists umrah_pilgrims_case_idx on public.umrah_pilgrims(umrah_case_id);
create index if not exists umrah_arrangements_case_type_idx on public.umrah_arrangements(umrah_case_id,arrangement_type);
create index if not exists umrah_arrangements_branch_idx on public.umrah_arrangements(branch_id);
alter table public.umrah_groups enable row level security;
alter table public.umrah_pilgrims enable row level security;
alter table public.umrah_arrangements enable row level security;
revoke all on public.umrah_groups,public.umrah_pilgrims,public.umrah_arrangements from public,anon;
grant select,insert,update,delete on public.umrah_groups,public.umrah_pilgrims,public.umrah_arrangements to authenticated;
drop policy if exists umrah_groups_select on public.umrah_groups;
create policy umrah_groups_select on public.umrah_groups for select to authenticated using(public.v11_has_permission(branch_id,'umrah_cases','view'));
drop policy if exists umrah_groups_insert on public.umrah_groups;
create policy umrah_groups_insert on public.umrah_groups for insert to authenticated with check(public.v11_has_permission(branch_id,'umrah_cases','add') and created_by=(select auth.uid()));
drop policy if exists umrah_groups_update on public.umrah_groups;
create policy umrah_groups_update on public.umrah_groups for update to authenticated using(public.v11_has_permission(branch_id,'umrah_cases','edit')) with check(public.v11_has_permission(branch_id,'umrah_cases','edit'));
drop policy if exists umrah_groups_delete on public.umrah_groups;
create policy umrah_groups_delete on public.umrah_groups for delete to authenticated using(public.v11_has_permission(branch_id,'umrah_cases','delete'));
drop policy if exists umrah_pilgrims_select on public.umrah_pilgrims;
create policy umrah_pilgrims_select on public.umrah_pilgrims for select to authenticated using(public.v11_has_permission(branch_id,'umrah_cases','view'));
drop policy if exists umrah_pilgrims_insert on public.umrah_pilgrims;
create policy umrah_pilgrims_insert on public.umrah_pilgrims for insert to authenticated with check(public.v11_has_permission(branch_id,'umrah_cases','add'));
drop policy if exists umrah_pilgrims_update on public.umrah_pilgrims;
create policy umrah_pilgrims_update on public.umrah_pilgrims for update to authenticated using(public.v11_has_permission(branch_id,'umrah_cases','edit')) with check(public.v11_has_permission(branch_id,'umrah_cases','edit'));
drop policy if exists umrah_pilgrims_delete on public.umrah_pilgrims;
create policy umrah_pilgrims_delete on public.umrah_pilgrims for delete to authenticated using(public.v11_has_permission(branch_id,'umrah_cases','delete'));
drop policy if exists umrah_arrangements_select on public.umrah_arrangements;
create policy umrah_arrangements_select on public.umrah_arrangements for select to authenticated using(public.v11_has_permission(branch_id,'umrah_cases','view'));
drop policy if exists umrah_arrangements_insert on public.umrah_arrangements;
create policy umrah_arrangements_insert on public.umrah_arrangements for insert to authenticated with check(public.v11_has_permission(branch_id,'umrah_cases','add') and created_by=(select auth.uid()));
drop policy if exists umrah_arrangements_update on public.umrah_arrangements;
create policy umrah_arrangements_update on public.umrah_arrangements for update to authenticated using(public.v11_has_permission(branch_id,'umrah_cases','edit')) with check(public.v11_has_permission(branch_id,'umrah_cases','edit'));
drop policy if exists umrah_arrangements_delete on public.umrah_arrangements;
create policy umrah_arrangements_delete on public.umrah_arrangements for delete to authenticated using(public.v11_has_permission(branch_id,'umrah_cases','delete'));
