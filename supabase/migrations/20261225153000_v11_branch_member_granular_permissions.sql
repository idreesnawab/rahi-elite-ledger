-- Per-member, per-branch permissions for RAHI ELITE V11.
create table if not exists public.branch_member_permissions (
  id uuid primary key default gen_random_uuid(),
  branch_id uuid not null references public.branches(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  permissions jsonb not null default '{}'::jsonb,
  updated_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint branch_member_permissions_unique unique (branch_id,user_id),
  constraint branch_member_permissions_object check (jsonb_typeof(permissions) = 'object')
);
alter table public.branch_member_permissions enable row level security;
revoke all on public.branch_member_permissions from anon;
grant select, insert, update, delete on public.branch_member_permissions to authenticated;
drop policy if exists v11_permissions_owner_all on public.branch_member_permissions;
create policy v11_permissions_owner_all on public.branch_member_permissions
for all to authenticated using (public.is_owner()) with check (public.is_owner());
drop policy if exists v11_permissions_self_read on public.branch_member_permissions;
create policy v11_permissions_self_read on public.branch_member_permissions
for select to authenticated using (user_id = (select auth.uid()));

create or replace function public.v11_has_permission(p_branch_id uuid,p_module text,p_action text)
returns boolean language plpgsql stable security definer
set search_path = pg_catalog, public
as $function$
declare v_role text; v_value text;
begin
  if auth.uid() is null then return false; end if;
  if public.is_owner() then return true; end if;
  select bm.role into v_role from public.branch_memberships bm
  where bm.branch_id=p_branch_id and bm.user_id=auth.uid() and bm.is_active=true limit 1;
  if v_role is null then return false; end if;
  select bmp.permissions #>> array[p_module,p_action] into v_value
  from public.branch_member_permissions bmp
  where bmp.branch_id=p_branch_id and bmp.user_id=auth.uid() limit 1;
  if v_value is not null then return v_value='true'; end if;
  if v_role='manager' then return true; end if;
  if v_role='staff' then return p_module in ('customers','bookings','tickets','visas','umrah_cases') and p_action in ('view','add','edit'); end if;
  return false;
end;
$function$;
revoke all on function public.v11_has_permission(uuid,text,text) from public, anon;
grant execute on function public.v11_has_permission(uuid,text,text) to authenticated;

do $block$
declare r record; cmd text; action_name text; policy_name text; predicate text;
begin
  for r in select * from (values
    ('customers','customers'),('bookings','bookings'),('tickets','tickets'),('visas','visas'),('umrah_cases','umrah_cases'),
    ('transactions','transactions'),('suppliers','suppliers'),('invoices','invoices'),('customer_payments','customer_payments'),
    ('customer_refunds','customer_refunds'),('supplier_bills','supplier_bills'),('supplier_payments','supplier_payments')
  ) as x(table_name,module_name)
  loop
    foreach cmd in array array['select','insert','update','delete'] loop
      action_name := case cmd when 'select' then 'view' when 'insert' then 'add' when 'update' then 'edit' else 'delete' end;
      policy_name := 'v11_permission_'||r.table_name||'_'||cmd;
      execute format('drop policy if exists %I on public.%I',policy_name,r.table_name);
      predicate := format('public.v11_has_permission(branch_id,%L,%L)',r.module_name,action_name);
      if cmd='insert' then
        execute format('create policy %I on public.%I as restrictive for insert to authenticated with check (%s)',policy_name,r.table_name,predicate);
      elsif cmd='update' then
        execute format('create policy %I on public.%I as restrictive for update to authenticated using (%s) with check (%s)',policy_name,r.table_name,predicate,predicate);
      else
        execute format('create policy %I on public.%I as restrictive for %s to authenticated using (%s)',policy_name,r.table_name,cmd,predicate);
      end if;
    end loop;
  end loop;
end;
$block$;
create index if not exists branch_member_permissions_user_branch_idx on public.branch_member_permissions(user_id,branch_id);
