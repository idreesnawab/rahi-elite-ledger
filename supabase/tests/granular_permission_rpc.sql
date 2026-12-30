-- Ensure accounting RPCs enforce the same per-member permissions as their table policies.
do $test$
declare
  d text;
  n integer;
begin
  select pg_get_functiondef(p.oid) into d
  from pg_proc p join pg_namespace s on s.oid=p.pronamespace
  where s.nspname='public' and p.proname='create_supplier_bill';
  if d is null or position('v11_has_permission(v_branch_id, ''supplier_bills'', ''add'')' in d)=0 then
    raise exception 'create_supplier_bill does not enforce supplier_bills.add';
  end if;

  select count(*) into n
  from pg_proc p join pg_namespace s on s.oid=p.pronamespace
  where s.nspname='public' and p.proname='pay_supplier_bill'
    and position('v11_has_permission' in pg_get_functiondef(p.oid))>0
    and position('supplier_payments' in pg_get_functiondef(p.oid))>0;
  if n<>1 then raise exception 'pay_supplier_bill permission guard missing'; end if;

  select count(*) into n
  from pg_proc p join pg_namespace s on s.oid=p.pronamespace
  where s.nspname='public' and p.proname='receive_customer_payment'
    and position('v11_has_permission' in pg_get_functiondef(p.oid))>0
    and position('customer_payments' in pg_get_functiondef(p.oid))>0;
  if n<>2 then raise exception 'Both receive_customer_payment overloads must enforce customer_payments.add'; end if;

  select pg_get_functiondef(p.oid) into d
  from pg_proc p join pg_namespace s on s.oid=p.pronamespace
  where s.nspname='public' and p.proname='refund_customer_payment';
  if d is null or position('v11_has_permission' in d)=0 or position('customer_refunds' in d)=0 then
    raise exception 'refund_customer_payment does not enforce customer_refunds.add';
  end if;
end;
$test$;
