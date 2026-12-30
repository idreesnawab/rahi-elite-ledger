-- Verify posted invoice, payment, and refund history cannot be deleted.
begin;

do $test$
declare
  v_branch uuid;
  v_customer uuid;
  v_invoice uuid;
  v_payment uuid;
  v_refund uuid;
  v_tx uuid;
  v_blocked boolean;
begin
  insert into public.branches(is_active) values (true) returning id into v_branch;
  insert into public.customers(branch_id,name) values (v_branch,'V11 ACCOUNTING DELETE TEST') returning id into v_customer;
  insert into public.invoices(invoice_no,customer_id,amount,paid,status,currency,branch_id)
    values ('V11-DELETE-001',v_customer,1000,500,'Partial','PKR',v_branch) returning id into v_invoice;
  insert into public.transactions(type,category,description,amount,customer_id,transaction_date,currency,branch_id)
    values ('Income','Customer Payment','V11 delete guard test',500,v_customer,current_date,'PKR',v_branch)
    returning id into v_tx;
  insert into public.customer_payments(customer_id,invoice_id,amount,currency,payment_date,
    payment_method,transaction_id,branch_id)
    values(v_customer,v_invoice,500,'PKR',current_date,'Cash',v_tx,v_branch)
    returning id into v_payment;

  v_blocked := false;
  begin
    delete from public.invoices where id=v_invoice;
  exception when foreign_key_violation then v_blocked := true;
  end;
  if not v_blocked then raise exception 'Invoice with payment history was deleted'; end if;

  v_blocked := false;
  begin
    delete from public.customer_payments where id=v_payment;
  exception when foreign_key_violation then v_blocked := true;
  end;
  if not v_blocked then raise exception 'Posted customer payment was deleted'; end if;

  insert into public.transactions(type,category,description,amount,customer_id,transaction_date,currency,branch_id)
    values ('Expense','Customer Refund','V11 refund delete guard test',100,v_customer,current_date,'PKR',v_branch)
    returning id into v_tx;
  insert into public.customer_refunds(customer_id,invoice_id,payment_id,amount,currency,refund_date,
    payment_method,transaction_id,idempotency_key,branch_id)
    values(v_customer,v_invoice,v_payment,100,'PKR',current_date,'Cash',v_tx,
      '44444444-4444-4444-8444-444444444444',v_branch)
    returning id into v_refund;

  v_blocked := false;
  begin
    delete from public.customer_refunds where id=v_refund;
  exception when foreign_key_violation then v_blocked := true;
  end;
  if not v_blocked then raise exception 'Posted customer refund was deleted'; end if;
end;
$test$;

rollback;
