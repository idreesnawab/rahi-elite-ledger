do $$
declare
  v_user uuid := '11111111-1111-4111-8111-111111111111';
  v_from uuid;
  v_to uuid;
  v_customer uuid;
  v_invoice uuid;
  v_payment jsonb;
  v_retry jsonb;
  v_refund jsonb;
  v_refund_retry jsonb;
  v_payment_id uuid;
  v_paid numeric;
  v_transfer jsonb;
  v_transfer_id uuid;
  v_count integer;
  v_restore_tx uuid;
  v_restore_result jsonb;
begin
  insert into auth.users(id) values(v_user) on conflict do nothing;
  insert into public.branches(is_active) values(true) returning id into v_from;
  insert into public.branches(is_active) values(true) returning id into v_to;
  insert into public.customers(branch_id,name) values(v_from,'CI customer') returning id into v_customer;
  insert into public.invoices(invoice_no,customer_id,amount,paid,status,currency,branch_id)
    values('CI-REFUND-001',v_customer,1000,0,'Pending','PKR',v_from) returning id into v_invoice;

  v_payment := public.receive_customer_payment(v_invoice,500,current_date,'Cash','CI-PAY','payment idempotency test',
    '22222222-2222-4222-8222-222222222222');
  v_payment_id := (v_payment->>'payment_id')::uuid;
  v_retry := public.receive_customer_payment(v_invoice,500,current_date,'Cash','CI-PAY','retry test',
    '22222222-2222-4222-8222-222222222222');
  select paid into v_paid from public.invoices where id=v_invoice;
  if v_paid<>500 or coalesce((v_retry->>'duplicate')::boolean,false) is not true then
    raise exception 'Customer payment idempotency test failed';
  end if;

  v_refund := public.refund_customer_payment(v_payment_id,200,current_date,'Cash','CI-REF','partial refund test',
    '33333333-3333-4333-8333-333333333333');
  v_refund_retry := public.refund_customer_payment(v_payment_id,200,current_date,'Cash','CI-REF','retry test',
    '33333333-3333-4333-8333-333333333333');
  select paid into v_paid from public.invoices where id=v_invoice;
  if v_paid<>300 or coalesce((v_refund_retry->>'duplicate')::boolean,false) is not true then
    raise exception 'Customer refund idempotency or invoice balance test failed';
  end if;

  -- Exercise a genuine database restore of a historical refund row whose
  -- accounting transaction and parent payment already exist in this test DB.
  insert into public.transactions(type,category,description,amount,customer_id,transaction_date,currency,branch_id)
  values('Expense','Customer Refund','Restored historical refund',50,v_customer,current_date,'PKR',v_from)
  returning id into v_restore_tx;
  v_restore_result := public.restore_customer_refund_record(jsonb_build_object(
    'id','44444444-4444-4444-8444-444444444444',
    'customer_id',v_customer,'invoice_id',v_invoice,'payment_id',v_payment_id,
    'amount',50,'currency','PKR','refund_date',current_date,
    'payment_method','Cash','reference','CI-RESTORE','notes','Restore roundtrip',
    'transaction_id',v_restore_tx,'idempotency_key','55555555-5555-4555-8555-555555555555',
    'branch_id',v_from,'created_by',v_user,'created_at',now()
  ));
  if coalesce((v_restore_result->>'restored')::boolean,false) is not true
     or not exists(select 1 from public.customer_refunds where id='44444444-4444-4444-8444-444444444444' and amount=50 and transaction_id=v_restore_tx) then
    raise exception 'Customer refund database restore did not recreate the historical row';
  end if;
  v_restore_result := public.restore_customer_refund_record(jsonb_build_object(
    'id','44444444-4444-4444-8444-444444444444',
    'customer_id',v_customer,'invoice_id',v_invoice,'payment_id',v_payment_id,
    'amount',50,'currency','PKR','refund_date',current_date,
    'payment_method','Cash','reference','CI-RESTORE','notes','Restore roundtrip',
    'transaction_id',v_restore_tx,'idempotency_key','55555555-5555-4555-8555-555555555555',
    'branch_id',v_from,'created_by',v_user,'created_at',now()
  ));
  if coalesce((v_restore_result->>'duplicate')::boolean,false) is not true then
    raise exception 'Customer refund restore retry was not safely idempotent';
  end if;
  select paid into v_paid from public.invoices where id=v_invoice;
  if v_paid<>300 then raise exception 'Restoring refund history must not replay invoice balance changes'; end if;

  v_transfer := public.v11_request_branch_transfer(v_from,v_to,100,'PKR',current_date,'CI transfer');
  v_transfer_id := (v_transfer->>'transfer_id')::uuid;
  perform public.v11_approve_branch_transfer(v_transfer_id);
  perform public.v11_complete_branch_transfer(v_transfer_id);
  if (select status from public.branch_transfers where id=v_transfer_id)<>'completed' then
    raise exception 'Branch transfer status normalization test failed';
  end if;
  select count(*) into v_count from public.transactions where transfer_id=v_transfer_id;
  if v_count<>2 then raise exception 'Branch transfer ledger posting test failed'; end if;
end;
$$;

do $$
begin
  if has_function_privilege('anon','public.receive_customer_payment(uuid,numeric,date,text,text,text)','EXECUTE') then
    raise exception 'Anonymous access remains on legacy customer payment RPC';
  end if;
  if has_function_privilege('anon','public.receive_customer_payment(uuid,numeric,date,text,text,text,uuid)','EXECUTE') then
    raise exception 'Anonymous access remains on idempotent customer payment RPC';
  end if;
  if has_function_privilege('anon','public.refund_customer_payment(uuid,numeric,date,text,text,text,uuid)','EXECUTE') then
    raise exception 'Anonymous access remains on customer refund RPC';
  end if;
  if has_function_privilege('anon','public.restore_customer_refund_record(jsonb)','EXECUTE') then
    raise exception 'Anonymous access remains on customer refund restore RPC';
  end if;
  if has_function_privilege('anon','public.protect_customer_refund_parent_links()','EXECUTE')
     or has_function_privilege('authenticated','public.protect_customer_refund_parent_links()','EXECUTE') then
    raise exception 'Trigger-only refund guard is directly executable';
  end if;
  if not has_function_privilege('authenticated','public.refund_customer_payment(uuid,numeric,date,text,text,text,uuid)','EXECUTE') then
    raise exception 'Authenticated users cannot execute the refund RPC';
  end if;
end;
$$;
