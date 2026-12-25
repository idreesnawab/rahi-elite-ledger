alter table public.transactions
  add column if not exists account_type text not null default 'cash',
  add column if not exists account_name text,
  add column if not exists payment_method text,
  add column if not exists reference text,
  add column if not exists cashbook_transfer_id uuid;

alter table public.transactions drop constraint if exists transactions_account_type_check;
alter table public.transactions add constraint transactions_account_type_check check (account_type in ('cash','bank'));

create table if not exists public.cashbook_transfers (
  id uuid primary key default gen_random_uuid(),
  branch_id uuid not null references public.branches(id) on delete cascade,
  transfer_date date not null default current_date,
  amount numeric not null check (amount > 0),
  currency text not null default 'PKR' check (currency in ('PKR','SAR','USD')),
  from_account_type text not null check (from_account_type in ('cash','bank')),
  from_account_name text not null,
  to_account_type text not null check (to_account_type in ('cash','bank')),
  to_account_name text not null,
  reference text,
  notes text,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  constraint cashbook_transfer_distinct_accounts check (from_account_type <> to_account_type or lower(from_account_name) <> lower(to_account_name))
);

alter table public.transactions add constraint transactions_cashbook_transfer_id_fkey foreign key (cashbook_transfer_id) references public.cashbook_transfers(id) on delete restrict;
alter table public.cashbook_transfers enable row level security;
revoke all on table public.cashbook_transfers from anon, authenticated;
grant select on table public.cashbook_transfers to authenticated;
create policy cashbook_transfers_select on public.cashbook_transfers for select to authenticated using (public.v11_has_permission(branch_id,'cashbook','view'));

create or replace function public.create_cashbook_entry(
 p_branch_id uuid,p_entry_type text,p_amount numeric,p_currency text,p_date date,p_description text,p_category text,p_account_type text,p_account_name text,p_payment_method text,p_reference text
) returns uuid language plpgsql security definer set search_path=pg_catalog,public as $$
declare v_id uuid;
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 if not public.v11_has_permission(p_branch_id,'cashbook','add') then raise exception 'Cashbook add permission required'; end if;
 if p_entry_type not in ('Income','Expense') then raise exception 'Invalid cashbook entry type'; end if;
 if p_amount is null or p_amount<=0 then raise exception 'Amount must be greater than zero'; end if;
 if p_currency not in ('PKR','SAR','USD') then raise exception 'Invalid currency'; end if;
 if p_account_type not in ('cash','bank') then raise exception 'Invalid account type'; end if;
 if coalesce(trim(p_description),'')='' then raise exception 'Description is required'; end if;
 if p_account_type='bank' and coalesce(trim(p_account_name),'')='' then raise exception 'Bank account name is required'; end if;
 insert into public.transactions(type,amount,currency,transaction_date,description,category,branch_id,account_type,account_name,payment_method,reference)
 values(p_entry_type,p_amount,p_currency,coalesce(p_date,current_date),trim(p_description),nullif(trim(p_category),''),p_branch_id,p_account_type,coalesce(nullif(trim(p_account_name),''),'Cash in Hand'),nullif(trim(p_payment_method),''),nullif(trim(p_reference),'')) returning id into v_id;
 return v_id;
end; $$;

create or replace function public.create_cashbook_transfer(
 p_branch_id uuid,p_date date,p_amount numeric,p_currency text,p_from_type text,p_from_name text,p_to_type text,p_to_name text,p_reference text,p_notes text
) returns uuid language plpgsql security definer set search_path=pg_catalog,public as $$
declare v_id uuid; v_from_name text; v_to_name text;
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 if not public.v11_has_permission(p_branch_id,'cashbook','add') then raise exception 'Cashbook add permission required'; end if;
 if p_amount is null or p_amount<=0 then raise exception 'Amount must be greater than zero'; end if;
 if p_currency not in ('PKR','SAR','USD') then raise exception 'Invalid currency'; end if;
 if p_from_type not in ('cash','bank') or p_to_type not in ('cash','bank') then raise exception 'Invalid account type'; end if;
 v_from_name:=case when p_from_type='cash' then 'Cash in Hand' else nullif(trim(p_from_name),'') end;
 v_to_name:=case when p_to_type='cash' then 'Cash in Hand' else nullif(trim(p_to_name),'') end;
 if v_from_name is null or v_to_name is null then raise exception 'Bank account names are required'; end if;
 if p_from_type=p_to_type and lower(v_from_name)=lower(v_to_name) then raise exception 'Choose two different accounts'; end if;
 insert into public.cashbook_transfers(branch_id,transfer_date,amount,currency,from_account_type,from_account_name,to_account_type,to_account_name,reference,notes,created_by)
 values(p_branch_id,coalesce(p_date,current_date),p_amount,p_currency,p_from_type,v_from_name,p_to_type,v_to_name,nullif(trim(p_reference),''),nullif(trim(p_notes),''),auth.uid()) returning id into v_id;
 insert into public.transactions(type,amount,currency,transaction_date,description,category,branch_id,account_type,account_name,reference,cashbook_transfer_id)
 values('Expense',p_amount,p_currency,coalesce(p_date,current_date),'Transfer to '||v_to_name,'Cash/Bank Transfer',p_branch_id,p_from_type,v_from_name,nullif(trim(p_reference),''),v_id);
 insert into public.transactions(type,amount,currency,transaction_date,description,category,branch_id,account_type,account_name,reference,cashbook_transfer_id)
 values('Income',p_amount,p_currency,coalesce(p_date,current_date),'Transfer from '||v_from_name,'Cash/Bank Transfer',p_branch_id,p_to_type,v_to_name,nullif(trim(p_reference),''),v_id);
 return v_id;
end; $$;

revoke all on function public.create_cashbook_entry(uuid,text,numeric,text,date,text,text,text,text,text,text) from public,anon;
revoke all on function public.create_cashbook_transfer(uuid,date,numeric,text,text,text,text,text,text,text) from public,anon;
grant execute on function public.create_cashbook_entry(uuid,text,numeric,text,date,text,text,text,text,text,text) to authenticated;
grant execute on function public.create_cashbook_transfer(uuid,date,numeric,text,text,text,text,text,text,text) to authenticated;
