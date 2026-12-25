-- RAHI ELITE V11: auditable customer refunds
create table if not exists public.customer_refunds (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references public.customers(id) on delete restrict,
  invoice_id uuid not null references public.invoices(id) on delete restrict,
  payment_id uuid not null references public.customer_payments(id) on delete restrict,
  amount numeric(14,2) not null check (amount > 0),
  currency text not null check (currency in ('PKR','SAR','USD')),
  refund_date date not null default current_date,
  payment_method text,
  reference text,
  notes text,
  transaction_id uuid not null references public.transactions(id) on delete restrict,
  idempotency_key uuid not null unique,
  branch_id uuid not null references public.branches(id) on delete restrict,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);

create index if not exists customer_refunds_branch_date_idx
  on public.customer_refunds(branch_id, refund_date desc);
create index if not exists customer_refunds_payment_idx
  on public.customer_refunds(payment_id);
create unique index if not exists customer_refunds_transaction_uidx
  on public.customer_refunds(transaction_id);

alter table public.customer_refunds enable row level security;
drop policy if exists customer_refunds_manager_select on public.customer_refunds;
create policy customer_refunds_manager_select
  on public.customer_refunds for select to authenticated
  using (public.v11_can_manage_branch(branch_id));

create or replace function public.refund_customer_payment(
  p_payment_id uuid,
  p_amount numeric,
  p_refund_date date,
  p_payment_method text,
  p_reference text,
  p_notes text,
  p_request_id uuid
) returns jsonb
language plpgsql
security definer
set search_path = pg_catalog, public
as $function$
declare
  v_payment public.customer_payments%rowtype;
  v_invoice public.invoices%rowtype;
  v_refunded numeric(14,2);
  v_transaction_id uuid;
  v_refund_id uuid;
  v_currency text;
  v_existing_branch uuid;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if p_request_id is null then raise exception 'Refund request ID required'; end if;
  if p_amount is null or p_amount <= 0 then raise exception 'Refund amount must be greater than zero'; end if;
  if p_amount <> round(p_amount,2) then raise exception 'Refund amount supports at most two decimal places'; end if;

  perform pg_advisory_xact_lock(hashtextextended(p_request_id::text, 0));
  select id, branch_id into v_refund_id, v_existing_branch
    from public.customer_refunds where idempotency_key = p_request_id;
  if found then
    if not public.v11_can_manage_branch(v_existing_branch) then raise exception 'Branch access denied'; end if;
    return jsonb_build_object('refund_id',v_refund_id,'duplicate',true);
  end if;

  select * into v_payment from public.customer_payments
    where id = p_payment_id for update;
  if not found then raise exception 'Customer payment not found'; end if;
  if not public.v11_can_manage_branch(v_payment.branch_id) then
    raise exception 'Manager or owner access required';
  end if;

  select * into v_invoice from public.invoices
    where id = v_payment.invoice_id for update;
  if not found then raise exception 'Related invoice not found'; end if;

  select coalesce(sum(amount),0) into v_refunded
    from public.customer_refunds where payment_id = p_payment_id;
  if p_amount > (v_payment.amount - v_refunded) then
    raise exception 'Refund exceeds the unrefunded amount of this payment';
  end if;
  if p_amount > coalesce(v_invoice.paid,0) then
    raise exception 'Refund exceeds the invoice paid balance';
  end if;

  v_currency := upper(coalesce(v_payment.currency,'PKR'));
  if v_currency not in ('PKR','SAR','USD') then raise exception 'Unsupported currency'; end if;

  insert into public.transactions(type,category,description,amount,customer_id,booking_id,transaction_date,currency,branch_id)
  values ('Expense','Customer Refund','Refund for invoice '||coalesce(v_invoice.invoice_no,v_invoice.id::text),
    p_amount,v_payment.customer_id,v_invoice.booking_id,coalesce(p_refund_date,current_date),v_currency,v_payment.branch_id)
  returning id into v_transaction_id;

  insert into public.customer_refunds(customer_id,invoice_id,payment_id,amount,currency,refund_date,
    payment_method,reference,notes,transaction_id,idempotency_key,branch_id,created_by)
  values (v_payment.customer_id,v_payment.invoice_id,v_payment.id,p_amount,v_currency,
    coalesce(p_refund_date,current_date),nullif(trim(coalesce(p_payment_method,'')), ''),
    nullif(trim(coalesce(p_reference,'')), ''),nullif(trim(coalesce(p_notes,'')), ''),
    v_transaction_id,p_request_id,v_payment.branch_id,auth.uid())
  returning id into v_refund_id;

  update public.invoices
    set paid = greatest(0,coalesce(paid,0)-p_amount),
        status = case
          when greatest(0,coalesce(paid,0)-p_amount) >= coalesce(amount,0) then 'Paid'
          when greatest(0,coalesce(paid,0)-p_amount) > 0 then 'Partial'
          else 'Pending'
        end
    where id = v_invoice.id;

  return jsonb_build_object('refund_id',v_refund_id,'transaction_id',v_transaction_id,'duplicate',false);
end;
$function$;

revoke all on function public.refund_customer_payment(uuid,numeric,date,text,text,text,uuid) from public;
grant execute on function public.refund_customer_payment(uuid,numeric,date,text,text,text,uuid) to authenticated;
grant select on public.customer_refunds to authenticated;


-- Controlled restore path: restores a historical refund row without replaying
-- its cash transaction or invoice adjustment (those are restored separately).
create or replace function public.restore_customer_refund_record(p_record jsonb)
returns jsonb
language plpgsql
security definer
set search_path = pg_catalog, public
as $function$
declare
  v_id uuid := nullif(p_record->>'id','')::uuid;
  v_payment_id uuid := nullif(p_record->>'payment_id','')::uuid;
  v_invoice_id uuid := nullif(p_record->>'invoice_id','')::uuid;
  v_transaction_id uuid := nullif(p_record->>'transaction_id','')::uuid;
  v_branch_id uuid := nullif(p_record->>'branch_id','')::uuid;
  v_customer_id uuid := nullif(p_record->>'customer_id','')::uuid;
  v_request_id uuid := nullif(p_record->>'idempotency_key','')::uuid;
  v_amount numeric := nullif(p_record->>'amount','')::numeric;
  v_currency text := upper(coalesce(p_record->>'currency','PKR'));
  v_payment public.customer_payments%rowtype;
  v_invoice public.invoices%rowtype;
  v_tx public.transactions%rowtype;
  v_existing_branch uuid;
  v_refunded numeric;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if v_id is null or v_payment_id is null or v_invoice_id is null or
     v_transaction_id is null or v_branch_id is null or
     v_customer_id is null or v_request_id is null or
     v_amount is null or v_amount <= 0 or v_amount <> round(v_amount,2) then
    raise exception 'Backup refund record is incomplete';
  end if;
  if v_currency not in ('PKR','SAR','USD') then raise exception 'Unsupported currency'; end if;
  if not public.v11_can_manage_branch(v_branch_id) then raise exception 'Manager or owner access required'; end if;

  select branch_id into v_existing_branch from public.customer_refunds
    where id = v_id or idempotency_key = v_request_id limit 1;
  if found then
    if v_existing_branch <> v_branch_id then raise exception 'Refund ID belongs to another branch'; end if;
    return jsonb_build_object('restored',false,'duplicate',true);
  end if;

  select * into v_payment from public.customer_payments where id=v_payment_id;
  if not found or v_payment.invoice_id<>v_invoice_id or
     v_payment.customer_id<>v_customer_id or v_payment.branch_id<>v_branch_id or
     upper(coalesce(v_payment.currency,'PKR'))<>v_currency then
    raise exception 'Refund does not match its original payment';
  end if;
  select * into v_invoice from public.invoices where id=v_invoice_id;
  if not found or v_invoice.branch_id<>v_branch_id or v_invoice.customer_id<>v_customer_id then
    raise exception 'Refund does not match its invoice';
  end if;
  select * into v_tx from public.transactions where id=v_transaction_id;
  if not found or v_tx.branch_id<>v_branch_id or lower(v_tx.type)<>'expense' or
     v_tx.category<>'Customer Refund' or v_tx.amount<>v_amount or
     upper(coalesce(v_tx.currency,'PKR'))<>v_currency then
    raise exception 'Refund transaction does not match the backup record';
  end if;

  select coalesce(sum(amount),0) into v_refunded
    from public.customer_refunds where payment_id=v_payment_id;
  if v_refunded+v_amount>v_payment.amount then
    raise exception 'Restored refunds exceed the original payment';
  end if;

  insert into public.customer_refunds(
    id,customer_id,invoice_id,payment_id,amount,currency,refund_date,
    payment_method,reference,notes,transaction_id,idempotency_key,branch_id,created_by,created_at
  ) values (
    v_id,v_customer_id,v_invoice_id,v_payment_id,v_amount,v_currency,
    coalesce(nullif(p_record->>'refund_date','')::date,current_date),
    nullif(p_record->>'payment_method',''),nullif(p_record->>'reference',''),
    nullif(p_record->>'notes',''),v_transaction_id,v_request_id,v_branch_id,
    nullif(p_record->>'created_by','')::uuid,
    coalesce(nullif(p_record->>'created_at','')::timestamptz,now())
  );
  return jsonb_build_object('restored',true,'duplicate',false);
end;
$function$;

revoke all on function public.restore_customer_refund_record(jsonb) from public;
grant execute on function public.restore_customer_refund_record(jsonb) to authenticated;


-- Make customer payment retries safe (the supplier-payment path already uses
-- the same request-key pattern).
alter table public.customer_payments
  add column if not exists idempotency_key uuid;
create unique index if not exists customer_payments_idempotency_key_uidx
  on public.customer_payments(idempotency_key)
  where idempotency_key is not null;

create or replace function public.receive_customer_payment(
  p_invoice_id uuid,
  p_amount numeric,
  p_payment_date date,
  p_payment_method text,
  p_reference text,
  p_notes text,
  p_request_id uuid
) returns jsonb
language plpgsql
security definer
set search_path = pg_catalog, public
as $function$
declare
  v_invoice public.invoices%rowtype;
  v_existing public.customer_payments%rowtype;
  v_transaction_id uuid;
  v_payment_id uuid;
  v_balance numeric;
  v_new_paid numeric;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if p_request_id is null then raise exception 'Payment request ID required'; end if;
  if p_amount is null or p_amount <= 0 then raise exception 'Payment amount must be greater than zero'; end if;
  if p_amount <> round(p_amount,2) then raise exception 'Payment amount supports at most two decimal places'; end if;

  perform pg_advisory_xact_lock(hashtextextended(p_request_id::text, 0));
  select * into v_existing from public.customer_payments
    where idempotency_key = p_request_id;
  if found then
    if not public.v11_can_manage_branch(v_existing.branch_id) then raise exception 'Branch access denied'; end if;
    return jsonb_build_object('payment_id',v_existing.id,'transaction_id',v_existing.transaction_id,'duplicate',true);
  end if;

  select * into v_invoice from public.invoices where id=p_invoice_id for update;
  if not found then raise exception 'Invoice not found'; end if;
  if not public.v11_can_manage_branch(v_invoice.branch_id) then raise exception 'Manager or owner access required'; end if;

  v_balance := coalesce(v_invoice.amount,0)-coalesce(v_invoice.paid,0);
  if p_amount > v_balance then raise exception 'Payment exceeds outstanding balance'; end if;
  v_new_paid := coalesce(v_invoice.paid,0)+p_amount;

  insert into public.transactions(type,category,description,amount,customer_id,booking_id,transaction_date,currency,branch_id)
  values ('Income','Customer Payment','Payment received for invoice '||v_invoice.invoice_no,
    p_amount,v_invoice.customer_id,v_invoice.booking_id,coalesce(p_payment_date,current_date),
    coalesce(v_invoice.currency,'PKR'),v_invoice.branch_id)
  returning id into v_transaction_id;

  update public.invoices
    set paid=v_new_paid,
        status=case when v_new_paid>=coalesce(v_invoice.amount,0) then 'Paid'
                    when v_new_paid>0 then 'Partial' else 'Pending' end
    where id=p_invoice_id;

  insert into public.customer_payments(customer_id,invoice_id,amount,currency,payment_date,
    payment_method,reference,notes,transaction_id,created_by,branch_id,idempotency_key)
  values (v_invoice.customer_id,p_invoice_id,p_amount,coalesce(v_invoice.currency,'PKR'),
    coalesce(p_payment_date,current_date),nullif(trim(coalesce(p_payment_method,'')),''),
    nullif(trim(coalesce(p_reference,'')),''),nullif(trim(coalesce(p_notes,'')),''),
    v_transaction_id,auth.uid(),v_invoice.branch_id,p_request_id)
  returning id into v_payment_id;

  return jsonb_build_object('payment_id',v_payment_id,'transaction_id',v_transaction_id,'duplicate',false);
end;
$function$;

revoke all on function public.receive_customer_payment(uuid,numeric,date,text,text,text,uuid) from public;
grant execute on function public.receive_customer_payment(uuid,numeric,date,text,text,text,uuid) to authenticated;


-- Normalize branch transfer status values to match the table CHECK constraint
-- and the UI's lowercase status comparisons.
create or replace function public.v11_request_branch_transfer(
  p_from_branch_id uuid,p_to_branch_id uuid,p_amount numeric,
  p_currency text,p_transfer_date date,p_notes text
) returns jsonb
language plpgsql security definer
set search_path = pg_catalog, public
as $function$
declare v_id uuid; v_currency text;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if p_from_branch_id is null or p_to_branch_id is null or p_from_branch_id=p_to_branch_id then
    raise exception 'Invalid transfer branches';
  end if;
  if not public.v11_can_manage_branch(p_from_branch_id) then
    raise exception 'Source branch manager or owner required';
  end if;
  if not exists(select 1 from public.branches where id=p_to_branch_id and is_active=true) then
    raise exception 'Destination branch is not active';
  end if;
  if p_amount is null or p_amount<=0 then raise exception 'Transfer amount must be greater than zero'; end if;
  v_currency:=upper(trim(coalesce(p_currency,'PKR')));
  if v_currency not in ('PKR','SAR','USD') then raise exception 'Unsupported currency'; end if;
  insert into public.branch_transfers(from_branch_id,to_branch_id,amount,currency,transfer_date,status,notes,requested_by)
  values(p_from_branch_id,p_to_branch_id,p_amount,v_currency,coalesce(p_transfer_date,current_date),
    'pending',nullif(trim(p_notes),''),auth.uid())
  returning id into v_id;
  return jsonb_build_object('success',true,'transfer_id',v_id,'status','pending');
end;
$function$;

create or replace function public.v11_approve_branch_transfer(p_transfer_id uuid)
returns jsonb
language plpgsql security definer
set search_path = pg_catalog, public
as $function$
declare v_transfer public.branch_transfers%rowtype;
begin
  select * into v_transfer from public.branch_transfers where id=p_transfer_id for update;
  if not found then raise exception 'Transfer not found'; end if;
  if not public.is_owner() and not public.v11_is_manager_for_branch(v_transfer.to_branch_id) then
    raise exception 'Destination branch manager approval required';
  end if;
  if v_transfer.status<>'pending' then raise exception 'Only pending transfers can be approved'; end if;
  update public.branch_transfers set status='approved',approved_by=auth.uid(),updated_at=now() where id=p_transfer_id;
  return jsonb_build_object('success',true,'transfer_id',p_transfer_id,'status','approved');
end;
$function$;

create or replace function public.v11_complete_branch_transfer(p_transfer_id uuid)
returns jsonb
language plpgsql security definer
set search_path = pg_catalog, public
as $function$
declare
  v_transfer public.branch_transfers%rowtype;
  v_expense_id uuid;
  v_income_id uuid;
  v_count integer;
begin
  select * into v_transfer from public.branch_transfers where id=p_transfer_id for update;
  if not found then raise exception 'Transfer not found'; end if;
  if not public.is_owner() and not public.v11_is_manager_for_branch(v_transfer.from_branch_id) then
    raise exception 'Source branch manager or owner required';
  end if;
  if v_transfer.status<>'approved' then raise exception 'Transfer must be approved first'; end if;
  select count(*) into v_count from public.transactions where transfer_id=p_transfer_id;
  if v_count<>0 then raise exception 'Transfer ledger entries already exist'; end if;

  insert into public.transactions(type,category,description,amount,transaction_date,currency,branch_id,transfer_id)
  values('Expense','Branch Transfer','Transfer sent to branch '||v_transfer.to_branch_id::text,
    v_transfer.amount,v_transfer.transfer_date,v_transfer.currency,v_transfer.from_branch_id,p_transfer_id)
  returning id into v_expense_id;
  insert into public.transactions(type,category,description,amount,transaction_date,currency,branch_id,transfer_id)
  values('Income','Branch Transfer','Transfer received from branch '||v_transfer.from_branch_id::text,
    v_transfer.amount,v_transfer.transfer_date,v_transfer.currency,v_transfer.to_branch_id,p_transfer_id)
  returning id into v_income_id;
  update public.branch_transfers set status='completed',completed_by=auth.uid(),updated_at=now() where id=p_transfer_id;
  return jsonb_build_object('success',true,'transfer_id',p_transfer_id,
    'expense_transaction_id',v_expense_id,'income_transaction_id',v_income_id,'status','completed');
end;
$function$;

-- Refund history makes its payment, invoice and transaction parents immutable
-- with respect to deletion and key ownership changes.
create or replace function public.protect_customer_refund_parent_links()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, public
as $function$
begin
  if tg_table_name='invoices' then
    if tg_op='DELETE' and exists(select 1 from public.customer_refunds where invoice_id=old.id) then
      raise exception 'Cannot delete an invoice with refund history';
    end if;
    if tg_op='UPDATE' and (
      new.branch_id is distinct from old.branch_id or
      new.customer_id is distinct from old.customer_id
    ) and exists(select 1 from public.customer_refunds where invoice_id=old.id) then
      raise exception 'Cannot change invoice ownership after refunds are recorded';
    end if;
  elsif tg_table_name='customer_payments' then
    if tg_op='DELETE' and exists(select 1 from public.customer_refunds where payment_id=old.id) then
      raise exception 'Cannot delete a payment with refund history';
    end if;
    if tg_op='UPDATE' and (
      new.branch_id is distinct from old.branch_id or
      new.customer_id is distinct from old.customer_id or
      new.invoice_id is distinct from old.invoice_id or
      new.amount is distinct from old.amount
    ) and exists(select 1 from public.customer_refunds where payment_id=old.id) then
      raise exception 'Cannot modify a payment with refund history';
    end if;
  end if;
  if tg_op='DELETE' then return old; end if;
  return new;
end;
$function$;

drop trigger if exists customer_refund_invoice_parent_guard on public.invoices;
create trigger customer_refund_invoice_parent_guard
before update or delete on public.invoices
for each row execute function public.protect_customer_refund_parent_links();

drop trigger if exists customer_refund_payment_parent_guard on public.customer_payments;
create trigger customer_refund_payment_parent_guard
before update or delete on public.customer_payments
for each row execute function public.protect_customer_refund_parent_links();

revoke all on function public.protect_customer_refund_parent_links() from public;
