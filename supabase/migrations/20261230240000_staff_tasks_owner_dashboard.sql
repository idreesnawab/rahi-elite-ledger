-- Phase F: branch-scoped staff tasks and immutable task activity history.
begin;
create table if not exists public.staff_tasks(
 id uuid primary key default gen_random_uuid(),
 branch_id uuid not null references public.branches(id) on delete cascade,
 title text not null check(length(trim(title)) between 2 and 180),
 description text,
 assigned_to uuid not null references auth.users(id) on delete restrict,
 created_by uuid not null references auth.users(id) on delete restrict,
 due_date date,
 priority text not null default 'normal' check(priority in ('low','normal','high','urgent')),
 status text not null default 'open' check(status in ('open','in_progress','blocked','done','cancelled')),
 related_customer_id uuid,
 related_booking_id uuid,
 completed_at timestamptz,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint staff_tasks_customer_branch_fk foreign key(related_customer_id,branch_id) references public.customers(id,branch_id) on delete restrict,
 constraint staff_tasks_booking_branch_fk foreign key(related_booking_id,branch_id) references public.bookings(id,branch_id) on delete restrict
);
create table if not exists public.staff_task_activity(
 id uuid primary key default gen_random_uuid(),
 branch_id uuid not null references public.branches(id) on delete cascade,
 task_id uuid not null references public.staff_tasks(id) on delete cascade,
 actor_id uuid not null references auth.users(id),
 action text not null check(action in ('created','updated','status_changed')),
 details jsonb not null default '{}'::jsonb check(jsonb_typeof(details)='object'),
 created_at timestamptz not null default now()
);
-- Managers with task-assignment permission may read the active team roster
-- and matching profile names, without receiving permission to edit team access.
drop policy if exists staff_tasks_manager_member_list on public.branch_memberships;
create policy staff_tasks_manager_member_list on public.branch_memberships
 for select to authenticated using(public.v11_has_permission(branch_id,'staff_tasks','add'));
drop policy if exists staff_tasks_team_profile_read on public.profiles;
create policy staff_tasks_team_profile_read on public.profiles
 for select to authenticated using(public.is_owner() or exists(
  select 1 from public.branch_memberships m
  where m.user_id=profiles.id and m.is_active=true
   and public.v11_has_permission(m.branch_id,'staff_tasks','view')
 ));
create index if not exists staff_tasks_branch_status_due_idx on public.staff_tasks(branch_id,status,due_date);
create index if not exists staff_tasks_assignee_idx on public.staff_tasks(branch_id,assigned_to,status,due_date);
create index if not exists staff_task_activity_task_date_idx on public.staff_task_activity(task_id,created_at desc);
create or replace function public.v11_validate_staff_task() returns trigger
language plpgsql security invoker set search_path=public,pg_temp as $task$
begin
 if not exists(select 1 from public.branch_memberships m where m.branch_id=new.branch_id and m.user_id=new.assigned_to and m.is_active=true) and not public.is_owner() then
  raise exception 'Assigned employee must be an active member of this branch';
 end if;
 if tg_op='UPDATE' then
  if new.branch_id<>old.branch_id or new.created_by<>old.created_by then raise exception 'Task branch and creator are immutable'; end if;
  if old.assigned_to=auth.uid() and not public.v11_has_permission(old.branch_id,'staff_tasks','edit') then
   if (to_jsonb(new)-'status'-'completed_at'-'updated_at')<>(to_jsonb(old)-'status'-'completed_at'-'updated_at') then
    raise exception 'Assigned staff may only update task status';
   end if;
  end if;
 end if;
 new.updated_at=now();
 if new.status='done' then new.completed_at=coalesce(new.completed_at,now()); else new.completed_at=null; end if;
 return new;
end $task$;
create or replace function public.v11_log_staff_task_activity() returns trigger
language plpgsql security definer set search_path=public,pg_temp as $log$
declare v_action text; v_details jsonb;
begin
 if tg_op='INSERT' then v_action:='created';v_details:=jsonb_build_object('title',new.title,'assigned_to',new.assigned_to,'status',new.status);
 else v_action:=case when old.status is distinct from new.status then 'status_changed' else 'updated' end;
  v_details:=jsonb_build_object('title',new.title,'assigned_to',new.assigned_to,'status',new.status,'previous_status',old.status);
 end if;
 insert into public.staff_task_activity(branch_id,task_id,actor_id,action,details)
 values(new.branch_id,new.id,coalesce(auth.uid(),new.created_by),v_action,v_details);
 return new;
end $log$;
drop trigger if exists staff_tasks_validate on public.staff_tasks;
create trigger staff_tasks_validate before insert or update on public.staff_tasks for each row execute function public.v11_validate_staff_task();
drop trigger if exists staff_tasks_activity on public.staff_tasks;
create trigger staff_tasks_activity after insert or update on public.staff_tasks for each row execute function public.v11_log_staff_task_activity();
alter table public.staff_tasks enable row level security;
alter table public.staff_task_activity enable row level security;
revoke all on public.staff_tasks,public.staff_task_activity from public,anon;
grant select,insert,update,delete on public.staff_tasks to authenticated;
grant select,insert,update on public.staff_task_activity to authenticated;
drop policy if exists staff_tasks_select on public.staff_tasks;
create policy staff_tasks_select on public.staff_tasks for select to authenticated using(public.v11_has_permission(branch_id,'staff_tasks','view') or assigned_to=(select auth.uid()));
drop policy if exists staff_tasks_insert on public.staff_tasks;
create policy staff_tasks_insert on public.staff_tasks for insert to authenticated with check(public.v11_has_permission(branch_id,'staff_tasks','add') and created_by=(select auth.uid()));
drop policy if exists staff_tasks_update on public.staff_tasks;
create policy staff_tasks_update on public.staff_tasks for update to authenticated using(public.v11_has_permission(branch_id,'staff_tasks','edit') or assigned_to=(select auth.uid())) with check(public.v11_has_permission(branch_id,'staff_tasks','edit') or assigned_to=(select auth.uid()));
drop policy if exists staff_tasks_delete on public.staff_tasks;
create policy staff_tasks_delete on public.staff_tasks for delete to authenticated using(public.v11_has_permission(branch_id,'staff_tasks','delete'));
drop policy if exists staff_task_activity_owner_restore_insert on public.staff_task_activity;
create policy staff_task_activity_owner_restore_insert on public.staff_task_activity for insert to authenticated with check(public.is_owner());
drop policy if exists staff_task_activity_owner_restore_update on public.staff_task_activity;
create policy staff_task_activity_owner_restore_update on public.staff_task_activity for update to authenticated using(public.is_owner()) with check(public.is_owner());
drop policy if exists staff_task_activity_select on public.staff_task_activity;
create policy staff_task_activity_select on public.staff_task_activity for select to authenticated using(public.v11_has_permission(branch_id,'staff_tasks','view') or exists(select 1 from public.staff_tasks t where t.id=task_id and t.assigned_to=(select auth.uid())));
revoke all on function public.v11_validate_staff_task() from public,anon;
revoke all on function public.v11_log_staff_task_activity() from public,anon,authenticated;
commit;
