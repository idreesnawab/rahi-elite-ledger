
create or replace function public.v11_assign_voucher_number()
returns trigger
language plpgsql
set search_path = pg_catalog, public
as $$
declare prefix text; next_no bigint;
begin
  if current_setting('app.voucher_restore', true) = 'on' then return new; end if;
  prefix := case new.voucher_type when 'Payment Voucher' then 'PV' when 'Receipt Voucher' then 'RV' when 'Journal Voucher' then 'JV' else 'EV' end || '-' || to_char(new.voucher_date, 'YYYY') || '-';
  perform pg_advisory_xact_lock(hashtextextended(new.branch_id::text || ':' || prefix, 0));
  select coalesce(max((substring(voucher_no from length(prefix)+1))::bigint),0)+1 into next_no
    from public.vouchers where branch_id=new.branch_id and voucher_no like prefix || '%';
  new.voucher_no := prefix || lpad(next_no::text,6,'0');
  return new;
end;
$$;

create or replace function public.restore_v11_voucher_record(p_record jsonb)
returns uuid
language plpgsql
security definer
set search_path = pg_catalog, public, auth
as $$
declare
  v_id uuid;
  v_branch uuid;
  v_type text;
  v_amount numeric;
  v_currency text;
  v_tx_id uuid;
  v_tx_type text;
  v_tx_amount numeric;
  v_tx_currency text;
  v_tx_branch uuid;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if jsonb_typeof(p_record) <> 'object' then raise exception 'Invalid voucher backup record'; end if;
  v_id := (p_record->>'id')::uuid;
  v_branch := (p_record->>'branch_id')::uuid;
  v_type := p_record->>'voucher_type';
  v_amount := (p_record->>'amount')::numeric;
  v_currency := p_record->>'currency';
  v_tx_id := nullif(p_record->>'transaction_id','')::uuid;
  if v_id is null or v_branch is null or not public.v11_has_permission(v_branch,'vouchers','add') then
    raise exception 'Voucher restore permission denied';
  end if;
  if v_type not in ('Payment Voucher','Receipt Voucher','Journal Voucher','Expense Voucher') or v_amount is null or v_amount<=0 or v_currency not in ('PKR','SAR','USD') then
    raise exception 'Invalid voucher backup data';
  end if;
  if nullif(trim(p_record->>'voucher_no'),'') is null or nullif(trim(p_record->>'narration'),'') is null then
    raise exception 'Voucher number and narration are required';
  end if;
  if v_type='Journal Voucher' then
    if v_tx_id is not null or nullif(trim(p_record->>'debit_account'),'') is null or nullif(trim(p_record->>'credit_account'),'') is null or trim(p_record->>'debit_account')=trim(p_record->>'credit_account') then
      raise exception 'Invalid journal voucher backup record';
    end if;
  else
    if v_tx_id is null then raise exception 'Accounting transaction is missing from voucher backup'; end if;
    select type,amount,currency,branch_id into v_tx_type,v_tx_amount,v_tx_currency,v_tx_branch
      from public.transactions where id=v_tx_id;
    if not found or v_tx_branch<>v_branch or v_tx_amount<>v_amount or v_tx_currency<>v_currency then
      raise exception 'Linked accounting transaction does not match voucher';
    end if;
    if (v_type='Receipt Voucher' and v_tx_type<>'Income') or (v_type in ('Payment Voucher','Expense Voucher') and v_tx_type<>'Expense') then
      raise exception 'Linked accounting transaction type does not match voucher';
    end if;
  end if;

  perform set_config('app.voucher_restore','on',true);
  insert into public.vouchers(id,branch_id,voucher_no,voucher_type,voucher_date,amount,currency,party_name,narration,debit_account,credit_account,payment_method,reference,transaction_id,created_by,created_at)
  values(v_id,v_branch,p_record->>'voucher_no',v_type,(p_record->>'voucher_date')::date,v_amount,v_currency,nullif(p_record->>'party_name',''),p_record->>'narration',nullif(p_record->>'debit_account',''),nullif(p_record->>'credit_account',''),nullif(p_record->>'payment_method',''),nullif(p_record->>'reference',''),v_tx_id,auth.uid(),coalesce((p_record->>'created_at')::timestamptz,now()))
  on conflict(id) do update set
    voucher_no=excluded.voucher_no,voucher_type=excluded.voucher_type,voucher_date=excluded.voucher_date,
    amount=excluded.amount,currency=excluded.currency,party_name=excluded.party_name,narration=excluded.narration,
    debit_account=excluded.debit_account,credit_account=excluded.credit_account,payment_method=excluded.payment_method,
    reference=excluded.reference,transaction_id=excluded.transaction_id;
  return v_id;
end;
$$;
revoke all on function public.restore_v11_voucher_record(jsonb) from public,anon;
grant execute on function public.restore_v11_voucher_record(jsonb) to authenticated;
