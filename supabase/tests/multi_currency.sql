-- Multi-currency exchange-rate table, constraints, grants and RLS.
do $$
begin
  if not exists (select 1 from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname='public' and c.relname='currency_exchange_rates' and c.relrowsecurity) then
    raise exception 'currency_exchange_rates must have RLS enabled';
  end if;
  if has_table_privilege('anon','public.currency_exchange_rates','select') then
    raise exception 'anon must not read currency_exchange_rates';
  end if;
  if not has_table_privilege('authenticated','public.currency_exchange_rates','select') then
    raise exception 'authenticated must have select grant';
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='currency_exchange_rates' and policyname='currency_rates_select_permission') then
    raise exception 'currency rate select permission policy missing';
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='currency_exchange_rates' and policyname='currency_rates_insert_permission') then
    raise exception 'currency rate insert permission policy missing';
  end if;
end $$;
do $$
begin
  begin
    insert into public.currency_exchange_rates(branch_id,from_currency,to_currency,rate,effective_date)
    values(gen_random_uuid(),'PKR','PKR',1,current_date);
    raise exception 'same-currency pair should be rejected';
  exception when check_violation then null; end;
  begin
    insert into public.currency_exchange_rates(branch_id,from_currency,to_currency,rate,effective_date)
    values(gen_random_uuid(),'PKR','SAR',0,current_date);
    raise exception 'zero rate should be rejected';
  exception when check_violation then null; end;
end $$;
