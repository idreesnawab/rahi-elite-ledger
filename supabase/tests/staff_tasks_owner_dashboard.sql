do $$
begin
 if not exists(select 1 from pg_class where oid='public.staff_tasks'::regclass and relrowsecurity) then raise exception 'staff_tasks RLS disabled'; end if;
 if not exists(select 1 from pg_class where oid='public.staff_task_activity'::regclass and relrowsecurity) then raise exception 'staff_task_activity RLS disabled'; end if;
 if has_table_privilege('anon','public.staff_tasks','select') or has_table_privilege('anon','public.staff_task_activity','select') then raise exception 'anon can read staff task data'; end if;
 if (select count(*) from pg_policies where schemaname='public' and tablename='staff_tasks')<>4 then raise exception 'staff task policies incomplete'; end if;
 if not exists(select 1 from pg_policies where schemaname='public' and tablename='branch_memberships' and policyname='staff_tasks_manager_member_list') then raise exception 'task managers cannot read the active branch roster'; end if;
 if not exists(select 1 from pg_policies where schemaname='public' and tablename='profiles' and policyname='staff_tasks_team_profile_read') then raise exception 'task manager profile names are not visible'; end if;
 if not exists(select 1 from pg_policies where schemaname='public' and tablename='staff_task_activity' and policyname='staff_task_activity_select') then raise exception 'staff task activity select policy missing'; end if;
 if not exists(select 1 from pg_policies where schemaname='public' and tablename='staff_task_activity' and policyname='staff_task_activity_owner_restore_insert') then raise exception 'owner activity restore insert policy missing'; end if;
 if not exists(select 1 from pg_policies where schemaname='public' and tablename='staff_task_activity' and policyname='staff_task_activity_owner_restore_update') then raise exception 'owner activity restore update policy missing'; end if;
 if not exists(select 1 from pg_trigger where tgname='staff_tasks_activity' and not tgisinternal) then raise exception 'task activity trigger missing'; end if;
 if not exists(select 1 from pg_trigger where tgname='staff_tasks_validate' and not tgisinternal) then raise exception 'task validation trigger missing'; end if;
end $$;
