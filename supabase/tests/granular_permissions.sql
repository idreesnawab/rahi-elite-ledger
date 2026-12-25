-- Structural security checks for granular member permissions.
do $$
begin
  if to_regclass('public.branch_member_permissions') is null then
    raise exception 'branch_member_permissions table missing';
  end if;
  if not (select relrowsecurity from pg_class where oid='public.branch_member_permissions'::regclass) then
    raise exception 'RLS is not enabled on branch_member_permissions';
  end if;
  if has_function_privilege('anon','public.v11_has_permission(uuid,text,text)','execute') then
    raise exception 'anon must not execute v11_has_permission';
  end if;
  if not has_function_privilege('authenticated','public.v11_has_permission(uuid,text,text)','execute') then
    raise exception 'authenticated must execute v11_has_permission';
  end if;
  if (select count(*) from pg_policies where schemaname='public' and policyname like 'v11_permission_%') < 48 then
    raise exception 'Expected restrictive permission policies for all protected table operations';
  end if;
end $$;
