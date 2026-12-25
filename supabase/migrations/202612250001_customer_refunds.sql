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
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if p_request_id is null then raise exception 'Refund request ID required'; end if;
  if p_amount is null or p_amount <= 0 then raise exception 'Refund amount must be greater than zero'; end if;

  perform pg_advisory_xact_lock(hashtextextended(p_request_id::text, 0));
  select * into v_payment from public.customer_payments
    where id = p_payment_id for update;
  if not found then raise exception 'Customer payment not found'; end if;
  if not public.v11_can_manage_branch(v_payment.branch_id) then
    raise exception 'Manager or owner access required';
  end if;

  select * into v_invoice from public.invoices
    where id = v_payment.invoice_id for update;
  if not found then raise exception 'Related invoice not found'; end if;

  select * into v_refund_id from public.customer_refunds where idempotency_key = p_request_id;
  if found then
    if not public.v11_can_manage_branch((select branch_id from public.customer_refunds where idempotency_key=p_request_id)) then
      raise exception 'Branch access denied';
    end if;
    return jsonb_build_object('refund_id',v_refund_id,'duplicate',true);
  end if;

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
