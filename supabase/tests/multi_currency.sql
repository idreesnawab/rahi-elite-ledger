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
declare v_defs text;
begin
  select string_agg(pg_get_constraintdef(oid),' ') into v_defs
  from pg_constraint where conrelid='public.currency_exchange_rates'::regclass;
  if v_defs not like '%from_currency <> to_currency%' then
    raise exception 'same-currency pair check constraint missing';
  end if;
  if v_defs not like '%rate > (0)%' then
    raise exception 'positive exchange-rate constraint missing';
  end if;
  if v_defs not like '%PKR%' or v_defs not like '%SAR%' or v_defs not like '%USD%' then
    raise exception 'supported currency constraint missing';
  end if;
end $$;
