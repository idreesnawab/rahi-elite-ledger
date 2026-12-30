do $$
begin
 if not exists(select 1 from pg_class where oid='public.service_operations'::regclass and relrowsecurity) then raise exception 'service_operations RLS disabled'; end if;
 if has_table_privilege('anon','public.service_operations','select') then raise exception 'anon must not read service operations'; end if;
 if not has_table_privilege('authenticated','public.service_operations','select') then raise exception 'authenticated select grant missing'; end if;
 if (select count(*) from pg_policies where schemaname='public' and tablename='service_operations')<>4 then raise exception 'RLS policy set incomplete'; end if;
 if not exists(select 1 from information_schema.table_constraints where table_schema='public' and table_name='service_operations' and constraint_name='service_operations_booking_branch_fk') then raise exception 'booking branch integrity missing'; end if;
end $$;
