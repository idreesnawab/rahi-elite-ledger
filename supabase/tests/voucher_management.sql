-- Voucher creation is atomic, numbered per type/year, and linked to cash transactions where appropriate.
do $$
declare
  b uuid;
  pv public.vouchers;
  rv public.vouchers;
  jv public.vouchers;
  ev public.vouchers;
  linked_count integer;
begin
  insert into auth.users(id) values ('11111111-1111-4111-8111-111111111111') on conflict do nothing;
  insert into public.branches default values returning id into b;

  select * into pv from public.create_v11_voucher(b,'Payment Voucher','2026-12-25',1250,'PKR','Test Supplier','Supplier payment','Accounts Payable','Cash','Cash','PV-TEST');
  select * into rv from public.create_v11_voucher(b,'Receipt Voucher','2026-12-25',2500,'PKR','Test Customer','Customer receipt','Cash','Customer Receivable','Cash','RV-TEST');
  select * into jv from public.create_v11_voucher(b,'Journal Voucher','2026-12-25',500,'PKR','Internal','Adjustment entry','Office Expense','Retained Earnings',null,'JV-TEST');
  select * into ev from public.create_v11_voucher(b,'Expense Voucher','2026-12-25',750,'PKR','Office','Office supplies','Office Expense','Cash','Cash','EV-TEST');

  if pv.voucher_no <> 'PV-2026-000001' or rv.voucher_no <> 'RV-2026-000001' or jv.voucher_no <> 'JV-2026-000001' or ev.voucher_no <> 'EV-2026-000001' then
    raise exception 'Voucher numbers were not generated as expected';
  end if;
  if pv.transaction_id is null or rv.transaction_id is null or ev.transaction_id is null or jv.transaction_id is not null then
    raise exception 'Voucher transaction linkage is incorrect';
  end if;
  perform public.restore_v11_voucher_record(to_jsonb(pv));
  if (select voucher_no from public.vouchers where id=pv.id) <> pv.voucher_no then raise exception 'Voucher restore did not preserve the original voucher number'; end if;
  select count(*) into linked_count from public.transactions where branch_id=b;
  if linked_count <> 3 then raise exception 'Expected three cash-affecting transaction rows, found %', linked_count; end if;
  if (select count(*) from public.transactions where branch_id=b and type='Expense') <> 2 then
    raise exception 'Payment and Expense vouchers must create Expense entries';
  end if;
  if (select count(*) from public.transactions where branch_id=b and type='Income') <> 1 then
    raise exception 'Receipt voucher must create one Income entry';
  end if;
end;
$$;

do $$
begin
  if has_table_privilege('anon','public.vouchers','select') then raise exception 'anon must not read vouchers'; end if;
  if not has_table_privilege('authenticated','public.vouchers','select') then raise exception 'authenticated should have voucher select privilege'; end if;
  if has_function_privilege('anon','public.create_v11_voucher(uuid,text,date,numeric,text,text,text,text,text,text,text)','execute') then raise exception 'anon must not execute voucher creation'; end if;
  if not has_function_privilege('authenticated','public.create_v11_voucher(uuid,text,date,numeric,text,text,text,text,text,text,text)','execute') then raise exception 'authenticated must execute voucher creation'; end if;
  if has_function_privilege('anon','public.restore_v11_voucher_record(jsonb)','execute') then raise exception 'anon must not execute voucher restore'; end if;
  if not has_function_privilege('authenticated','public.restore_v11_voucher_record(jsonb)','execute') then raise exception 'authenticated must execute voucher restore'; end if;
end;
$$;

select 'Voucher management checks passed' as result;
