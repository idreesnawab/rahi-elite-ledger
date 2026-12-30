-- Consolidate overlapping authenticated RLS policies without changing access semantics.
-- Owner retains full CRUD. Managers retain existing staff-membership controls.
-- Members retain read access to their own membership/permission/profile rows.
begin;

drop policy if exists v11_permissions_owner_all on public.branch_member_permissions;
drop policy if exists v11_permissions_self_read on public.branch_member_permissions;
create policy v11_permissions_select on public.branch_member_permissions
  for select to authenticated using (public.is_owner() or user_id = (select auth.uid()));
create policy v11_permissions_insert on public.branch_member_permissions
  for insert to authenticated with check (public.is_owner());
create policy v11_permissions_update on public.branch_member_permissions
  for update to authenticated using (public.is_owner()) with check (public.is_owner());
create policy v11_permissions_delete on public.branch_member_permissions
  for delete to authenticated using (public.is_owner());

drop policy if exists v11_membership_owner_all on public.branch_memberships;
drop policy if exists v11_manager_staff_delete on public.branch_memberships;
drop policy if exists v11_manager_staff_insert on public.branch_memberships;
drop policy if exists v11_manager_staff_read on public.branch_memberships;
drop policy if exists v11_membership_self_read on public.branch_memberships;
drop policy if exists v11_manager_staff_update on public.branch_memberships;
create policy v11_memberships_select on public.branch_memberships
  for select to authenticated using (
    public.is_owner()
    or (role = 'staff'::text and public.v11_is_manager_for_branch(branch_id))
    or user_id = (select auth.uid())
  );
create policy v11_memberships_insert on public.branch_memberships
  for insert to authenticated with check (
    public.is_owner()
    or (role = 'staff'::text and public.v11_is_manager_for_branch(branch_id))
  );
create policy v11_memberships_update on public.branch_memberships
  for update to authenticated using (
    public.is_owner()
    or (role = 'staff'::text and public.v11_is_manager_for_branch(branch_id))
  ) with check (
    public.is_owner()
    or (role = 'staff'::text and public.v11_is_manager_for_branch(branch_id))
  );
create policy v11_memberships_delete on public.branch_memberships
  for delete to authenticated using (
    public.is_owner()
    or (role = 'staff'::text and public.v11_is_manager_for_branch(branch_id))
  );

drop policy if exists branches_owner_all on public.branches;
drop policy if exists branches_member_select on public.branches;
create policy v11_branches_select on public.branches
  for select to authenticated using (public.is_owner() or public.has_branch_access(id));
create policy v11_branches_insert on public.branches
  for insert to authenticated with check (public.is_owner());
create policy v11_branches_update on public.branches
  for update to authenticated using (public.is_owner()) with check (public.is_owner());
create policy v11_branches_delete on public.branches
  for delete to authenticated using (public.is_owner());

drop policy if exists v11_profiles_owner_all on public.profiles;
drop policy if exists v11_profiles_self_read on public.profiles;
create policy v11_profiles_select on public.profiles
  for select to authenticated using (public.is_owner() or id = (select auth.uid()));
create policy v11_profiles_insert on public.profiles
  for insert to authenticated with check (public.is_owner());
create policy v11_profiles_update on public.profiles
  for update to authenticated using (public.is_owner()) with check (public.is_owner());
create policy v11_profiles_delete on public.profiles
  for delete to authenticated using (public.is_owner());

commit;
