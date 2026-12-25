-- Umrah group, pilgrim, arrangement RLS and integrity checks.
do $$
begin
 if not exists(select 1 from pg_class where oid='public.umrah_groups'::regclass and relrowsecurity) then raise exception 'umrah_groups RLS is disabled'; end if;
 if not exists(select 1 from pg_class where oid='public.umrah_pilgrims'::regclass and relrowsecurity) then raise exception 'umrah_pilgrims RLS is disabled'; end if;
 if not exists(select 1 from pg_class where oid='public.umrah_arrangements'::regclass and relrowsecurity) then raise exception 'umrah_arrangements RLS is disabled'; end if;
 if has_table_privilege('anon','public.umrah_groups','select') or has_table_privilege('anon','public.umrah_pilgrims','select') or has_table_privilege('anon','public.umrah_arrangements','select') then raise exception 'anon must not access Umrah tables'; end if;
 if not has_table_privilege('authenticated','public.umrah_groups','select') then raise exception 'authenticated Umrah select grant missing'; end if;
 if not exists(select 1 from pg_policies where schemaname='public' and tablename='umrah_groups' and policyname='umrah_groups_select') then raise exception 'umrah_groups select policy missing'; end if;
 if not exists(select 1 from pg_policies where schemaname='public' and tablename='umrah_pilgrims' and policyname='umrah_pilgrims_insert') then raise exception 'umrah_pilgrims insert policy missing'; end if;
 if not exists(select 1 from pg_policies where schemaname='public' and tablename='umrah_arrangements' and policyname='umrah_arrangements_update') then raise exception 'umrah_arrangements update policy missing'; end if;
end $$;
do $$
begin
 if not exists(select 1 from pg_indexes where schemaname='public' and indexname='umrah_cases_group_branch_idx') then raise exception 'Umrah case group index missing'; end if;
 if not exists(select 1 from pg_indexes where schemaname='public' and indexname='umrah_cases_invoice_branch_idx') then raise exception 'Umrah case invoice index missing'; end if;
 if not exists(select 1 from pg_indexes where schemaname='public' and indexname='umrah_pilgrims_case_branch_idx') then raise exception 'Umrah pilgrim case/branch index missing'; end if;
 if not exists(select 1 from pg_indexes where schemaname='public' and indexname='umrah_arrangements_case_branch_idx') then raise exception 'Umrah arrangement case/branch index missing'; end if;
end $$;
do $$
begin
 if not exists(select 1 from information_schema.columns where table_schema='public' and table_name='umrah_cases' and column_name='group_id') then raise exception 'Umrah case group link missing'; end if;
 if not exists(select 1 from information_schema.columns where table_schema='public' and table_name='umrah_cases' and column_name='invoice_id') then raise exception 'Umrah case invoice link missing'; end if;
end $$;
