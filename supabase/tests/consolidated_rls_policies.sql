do $test$
declare n integer;
begin
  select count(*) into n
  from (
    select tablename,cmd
    from pg_policies
    where schemaname='public'
      and tablename in ('branch_member_permissions','branch_memberships','branches','profiles')
      and 'authenticated'=any(roles)
    group by tablename,cmd
    having count(*)>1
  ) duplicates;
  if n<>0 then raise exception 'Found % duplicate authenticated permissive policy groups',n; end if;

  if not exists (
    select 1 from pg_policies
    where schemaname='public' and tablename='branch_memberships'
      and policyname='v11_memberships_select' and cmd='SELECT'
      and qual like '%v11_is_manager_for_branch%' and qual like '%auth.uid%'
  ) then raise exception 'Branch membership SELECT policy lost manager/self access'; end if;

  if not exists (
    select 1 from pg_policies
    where schemaname='public' and tablename='branch_member_permissions'
      and policyname='v11_permissions_select' and cmd='SELECT'
      and qual like '%is_owner%' and qual like '%auth.uid%'
  ) then raise exception 'Branch permission SELECT policy lost owner/self access'; end if;
end;
$test$;
