create table if not exists public.vouchers (
  id uuid primary key default gen_random_uuid(),
  branch_id uuid not null references public.branches(id),
  voucher_no text not null,
  voucher_type text not null check (voucher_type in ('Payment Voucher','Receipt Voucher','Journal Voucher','Expense Voucher')),
  voucher_date date not null default current_date,
  amount numeric(14,2) not null check (amount > 0),
  currency text not null default 'PKR' check (currency in ('PKR','SAR','USD')),
  party_name text,
  narration text not null,
  debit_account text,
  credit_account text,
  payment_method text,
  reference text,
  transaction_id uuid unique references public.transactions(id),
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  unique(branch_id, voucher_no)
);
create index if not exists vouchers_branch_date_idx on public.vouchers(branch_id, voucher_date desc);
create index if not exists vouchers_branch_type_idx on public.vouchers(branch_id, voucher_type);
create or replace function public.v11_assign_voucher_number() returns trigger language plpgsql set search_path = pg_catalog, public as $$
declare prefix text; next_no bigint; begin
 prefix := case new.voucher_type when 'Payment Voucher' then 'PV' when 'Receipt Voucher' then 'RV' when 'Journal Voucher' then 'JV' else 'EV' end || '-' || to_char(new.voucher_date, 'YYYY') || '-';
 perform pg_advisory_xact_lock(hashtextextended(new.branch_id::text || ':' || prefix, 0));
 select coalesce(max((substring(voucher_no from length(prefix)+1))::bigint),0)+1 into next_no from public.vouchers where branch_id=new.branch_id and voucher_no like prefix || '%';
 new.voucher_no := prefix || lpad(next_no::text,6,'0'); return new; end; $$;
drop trigger if exists vouchers_assign_number on public.vouchers;
create trigger vouchers_assign_number before insert on public.vouchers for each row execute function public.v11_assign_voucher_number();
alter table public.vouchers enable row level security;
revoke all on table public.vouchers from anon, authenticated;
grant select on table public.vouchers to authenticated;
drop policy if exists v11_permission_vouchers_select on public.vouchers;
create policy v11_permission_vouchers_select on public.vouchers for select to authenticated using (public.v11_has_permission(branch_id,'vouchers','view'));
create or replace function public.create_v11_voucher(p_branch_id uuid,p_voucher_type text,p_voucher_date date,p_amount numeric,p_currency text,p_party_name text,p_narration text,p_debit_account text,p_credit_account text,p_payment_method text,p_reference text)
returns public.vouchers language plpgsql security definer set search_path = pg_catalog, public, auth as $$
declare v_row public.vouchers; v_tx_id uuid; v_tx_type text; begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 if not public.v11_has_permission(p_branch_id,'vouchers','add') then raise exception 'You do not have permission to create vouchers'; end if;
 if p_voucher_type not in ('Payment Voucher','Receipt Voucher','Journal Voucher','Expense Voucher') then raise exception 'Invalid voucher type'; end if;
 if p_amount is null or p_amount<=0 then raise exception 'Amount must be greater than zero'; end if;
 if p_currency not in ('PKR','SAR','USD') then raise exception 'Invalid currency'; end if;
 if nullif(trim(p_narration),'') is null then raise exception 'Narration is required'; end if;
 if p_voucher_type='Journal Voucher' and (nullif(trim(p_debit_account),'') is null or nullif(trim(p_credit_account),'') is null or trim(p_debit_account)=trim(p_credit_account)) then raise exception 'Journal voucher requires different debit and credit accounts'; end if;
 if p_voucher_type in ('Payment Voucher','Expense Voucher') then v_tx_type:='Expense'; elsif p_voucher_type='Receipt Voucher' then v_tx_type:='Income'; end if;
 if v_tx_type is not null then insert into public.transactions(type,category,description,amount,transaction_date,currency,branch_id) values(v_tx_type,p_voucher_type,coalesce(nullif(trim(p_party_name),'') || ' — ','') || trim(p_narration),p_amount,coalesce(p_voucher_date,current_date),p_currency,p_branch_id) returning id into v_tx_id; end if;
 insert into public.vouchers(branch_id,voucher_no,voucher_type,voucher_date,amount,currency,party_name,narration,debit_account,credit_account,payment_method,reference,transaction_id,created_by) values(p_branch_id,'PENDING',p_voucher_type,coalesce(p_voucher_date,current_date),p_amount,p_currency,nullif(trim(p_party_name),''),trim(p_narration),nullif(trim(p_debit_account),''),nullif(trim(p_credit_account),''),nullif(trim(p_payment_method),''),nullif(trim(p_reference),''),v_tx_id,auth.uid()) returning * into v_row;
 return v_row; end; $$;
revoke all on function public.create_v11_voucher(uuid,text,date,numeric,text,text,text,text,text,text,text) from public,anon;
grant execute on function public.create_v11_voucher(uuid,text,date,numeric,text,text,text,text,text,text,text) to authenticated;
