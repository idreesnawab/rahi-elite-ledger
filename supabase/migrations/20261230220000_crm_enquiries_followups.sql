-- CRM enquiries and follow-ups. Additive only; no existing V11 rows are changed.
create table if not exists public.crm_leads (
 id uuid primary key default gen_random_uuid(),
 branch_id uuid not null references public.branches(id) on delete cascade,
 customer_id uuid references public.customers(id) on delete restrict,
 customer_name text not null check(length(trim(customer_name)) between 1 and 160),
 phone text, email text,
 source text not null default 'Walk-in' check(source in ('Walk-in','Phone','WhatsApp','Website','Referral','Other')),
 service_interest text not null default 'General' check(service_interest in ('General','Air Ticket','Visa','Umrah','Hotel','Transport','Tour','Other')),
 status text not null default 'new' check(status in ('new','contacted','qualified','converted','lost')),
 estimated_value numeric(14,2) check(estimated_value is null or estimated_value>=0),
 currency text not null default 'PKR' check(currency in ('PKR','SAR','USD')),
 notes text,
 created_by uuid not null references auth.users(id),
 updated_by uuid references auth.users(id),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create table if not exists public.crm_followups (
 id uuid primary key default gen_random_uuid(),
 branch_id uuid not null references public.branches(id) on delete cascade,
 lead_id uuid not null references public.crm_leads(id) on delete cascade,
 due_at timestamptz not null,
 title text not null check(length(trim(title)) between 1 and 180),
 notes text,
 status text not null default 'open' check(status in ('open','done','cancelled')),
 created_by uuid not null references auth.users(id),
 completed_at timestamptz,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create index if not exists crm_leads_branch_status_idx on public.crm_leads(branch_id,status,created_at desc);
create index if not exists crm_leads_branch_phone_idx on public.crm_leads(branch_id,phone);
create index if not exists crm_followups_branch_due_idx on public.crm_followups(branch_id,status,due_at);
create index if not exists crm_followups_lead_idx on public.crm_followups(lead_id);
create or replace function public.v11_crm_check_branch_link() returns trigger
language plpgsql security invoker set search_path=public,pg_temp as $$
begin
 if tg_table_name='crm_leads' and new.customer_id is not null and not exists(
   select 1 from public.customers c where c.id=new.customer_id and c.branch_id=new.branch_id
 ) then raise exception 'CRM customer must belong to the same branch'; end if;
 if tg_table_name='crm_followups' and not exists(
   select 1 from public.crm_leads l where l.id=new.lead_id and l.branch_id=new.branch_id
 ) then raise exception 'CRM follow-up must belong to the same branch as its lead'; end if;
 new.updated_at=now();
 return new;
end $$;
drop trigger if exists crm_leads_branch_guard on public.crm_leads;
create trigger crm_leads_branch_guard before insert or update on public.crm_leads for each row execute function public.v11_crm_check_branch_link();
drop trigger if exists crm_followups_branch_guard on public.crm_followups;
create trigger crm_followups_branch_guard before insert or update on public.crm_followups for each row execute function public.v11_crm_check_branch_link();
alter table public.crm_leads enable row level security;
alter table public.crm_followups enable row level security;
revoke all on public.crm_leads,public.crm_followups from public,anon;
grant select,insert,update,delete on public.crm_leads,public.crm_followups to authenticated;
drop policy if exists crm_leads_select on public.crm_leads;
create policy crm_leads_select on public.crm_leads for select to authenticated using(public.v11_has_permission(branch_id,'customers','view'));
drop policy if exists crm_leads_insert on public.crm_leads;
create policy crm_leads_insert on public.crm_leads for insert to authenticated with check(public.v11_has_permission(branch_id,'customers','add') and created_by=(select auth.uid()));
drop policy if exists crm_leads_update on public.crm_leads;
create policy crm_leads_update on public.crm_leads for update to authenticated using(public.v11_has_permission(branch_id,'customers','edit')) with check(public.v11_has_permission(branch_id,'customers','edit'));
drop policy if exists crm_leads_delete on public.crm_leads;
create policy crm_leads_delete on public.crm_leads for delete to authenticated using(public.v11_has_permission(branch_id,'customers','delete'));
drop policy if exists crm_followups_select on public.crm_followups;
create policy crm_followups_select on public.crm_followups for select to authenticated using(public.v11_has_permission(branch_id,'customers','view'));
drop policy if exists crm_followups_insert on public.crm_followups;
create policy crm_followups_insert on public.crm_followups for insert to authenticated with check(public.v11_has_permission(branch_id,'customers','add') and created_by=(select auth.uid()));
drop policy if exists crm_followups_update on public.crm_followups;
create policy crm_followups_update on public.crm_followups for update to authenticated using(public.v11_has_permission(branch_id,'customers','edit')) with check(public.v11_has_permission(branch_id,'customers','edit'));
drop policy if exists crm_followups_delete on public.crm_followups;
create policy crm_followups_delete on public.crm_followups for delete to authenticated using(public.v11_has_permission(branch_id,'customers','delete'));
