do $$
begin
  if not exists (
    select 1 from information_schema.tables
    where table_schema='public' and table_name='backup_history'
  ) then raise exception 'backup_history table is missing'; end if;
  if not (select relrowsecurity from pg_class where oid='public.backup_history'::regclass) then
    raise exception 'backup_history must have RLS enabled';
  end if;
  if has_table_privilege('anon','public.backup_history','select')
     or has_table_privilege('anon','public.backup_history','insert') then
    raise exception 'anon must not access backup_history';
  end if;
  if not has_table_privilege('authenticated','public.backup_history','select')
     or not has_table_privilege('authenticated','public.backup_history','insert') then
    raise exception 'authenticated owner needs select and insert grants';
  end if;
  if has_table_privilege('authenticated','public.backup_history','update')
     or has_table_privilege('authenticated','public.backup_history','delete') then
    raise exception 'backup history must be append-only for client users';
  end if;
  if not exists(select 1 from pg_policies where schemaname='public' and tablename='backup_history' and policyname='backup_history_owner_select') then
    raise exception 'owner select policy is missing';
  end if;
  if not exists(select 1 from pg_policies where schemaname='public' and tablename='backup_history' and policyname='backup_history_owner_insert') then
    raise exception 'owner insert policy is missing';
  end if;
end $$;
