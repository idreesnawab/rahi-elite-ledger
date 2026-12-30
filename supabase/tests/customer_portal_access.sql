do $$
declare v_fn oid;
begin
 if not exists(select 1 from pg_class where oid='public.customer_portal_access'::regclass and relrowsecurity) then raise exception 'Customer portal access RLS is disabled'; end if;
 if has_table_privilege('anon','public.customer_portal_access','select') or has_table_privilege('anon','public.customer_portal_access','insert') then raise exception 'Anonymous role can access portal mapping'; end if;
 if has_table_privilege('authenticated','public.customer_portal_access','delete') then raise exception 'Portal mappings can be hard-deleted'; end if;
 if not exists(select 1 from pg_policies where schemaname='public' and tablename='customer_portal_access' and policyname='customer_portal_access_staff_insert') then raise exception 'Staff provisioning policy missing'; end if;
 if not exists(select 1 from pg_policies where schemaname='public' and tablename='customer_portal_access' and policyname='customer_portal_access_staff_update') then raise exception 'Staff deactivate policy missing'; end if;
 select p.oid into v_fn from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='customer_portal_snapshot' and p.pronargs=0;
 if v_fn is null then raise exception 'Portal snapshot RPC missing'; end if;
 if not (select prosecdef from pg_proc where oid=v_fn) then raise exception 'Portal snapshot must be SECURITY DEFINER'; end if;
 if has_function_privilege('anon',v_fn,'EXECUTE') or has_function_privilege('public',v_fn,'EXECUTE') then raise exception 'Portal snapshot exposed to anon/PUBLIC'; end if;
 if not has_function_privilege('authenticated',v_fn,'EXECUTE') then raise exception 'Authenticated customers cannot call portal snapshot'; end if;
 if (select proconfig from pg_proc where oid=v_fn) is null then raise exception 'Portal RPC search_path must be pinned'; end if;
 if not exists(select 1 from pg_constraint where conrelid='public.customer_portal_access'::regclass and contype='f' and confrelid='public.customers'::regclass) then raise exception 'Portal mapping is not constrained to a real customer'; end if;
end $$;
