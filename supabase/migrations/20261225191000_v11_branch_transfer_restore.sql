create or replace function public.restore_v11_branch_transfer_record(
  p_record jsonb,
  p_active_branch_id uuid
) returns uuid
language plpgsql
security definer
set search_path = pg_catalog, public, auth
as $function$
declare
  v_id uuid;
  v_from uuid;
  v_to uuid;
  v_requested_by uuid;
  v_approved_by uuid;
  v_completed_by uuid;
  v_amount numeric;
  v_currency text;
  v_status text;
  v_date date;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if not public.is_owner() then raise exception 'Owner permission required for branch transfer restore'; end if;
  if jsonb_typeof(p_record) <> 'object' then raise exception 'Invalid branch transfer backup record'; end if;

  v_id := (p_record->>'id')::uuid;
  v_from := (p_record->>'from_branch_id')::uuid;
  v_to := (p_record->>'to_branch_id')::uuid;
  v_amount := (p_record->>'amount')::numeric;
  v_currency := upper(coalesce(p_record->>'currency',''));
  v_status := p_record->>'status';
  v_date := (p_record->>'transfer_date')::date;
  v_requested_by := nullif(p_record->>'requested_by','')::uuid;
  v_approved_by := nullif(p_record->>'approved_by','')::uuid;
  v_completed_by := nullif(p_record->>'completed_by','')::uuid;

  if v_id is null or v_from is null or v_to is null or v_from=v_to then
    raise exception 'Invalid branch transfer identifiers';
  end if;
  if p_active_branch_id is null or (v_from<>p_active_branch_id and v_to<>p_active_branch_id) then
    raise exception 'Transfer does not belong to the selected branch';
  end if;
  if not exists(select 1 from public.branches where id=v_from)
     or not exists(select 1 from public.branches where id=v_to) then
    raise exception 'One or both transfer branches no longer exist';
  end if;
  if v_amount is null or v_amount<=0 or v_currency not in ('PKR','SAR','USD')
     or v_status not in ('pending','approved','rejected','completed','cancelled') then
    raise exception 'Invalid branch transfer amount, currency or status';
  end if;
  if v_date is null then raise exception 'Transfer date is required'; end if;

  if v_requested_by is null or not exists(select 1 from auth.users where id=v_requested_by) then
    v_requested_by := auth.uid();
  end if;
  if v_approved_by is not null and not exists(select 1 from auth.users where id=v_approved_by) then
    v_approved_by := null;
  end if;
  if v_completed_by is not null and not exists(select 1 from auth.users where id=v_completed_by) then
    v_completed_by := null;
  end if;

  insert into public.branch_transfers(
    id,from_branch_id,to_branch_id,amount,currency,transfer_date,status,notes,
    requested_by,approved_by,completed_by,created_at,updated_at
  ) values (
    v_id,v_from,v_to,v_amount,v_currency,v_date,v_status,
    nullif(p_record->>'notes',''),v_requested_by,v_approved_by,v_completed_by,
    coalesce(nullif(p_record->>'created_at','')::timestamptz,now()),
    coalesce(nullif(p_record->>'updated_at','')::timestamptz,now())
  )
  on conflict(id) do update set
    from_branch_id=excluded.from_branch_id,
    to_branch_id=excluded.to_branch_id,
    amount=excluded.amount,
    currency=excluded.currency,
    transfer_date=excluded.transfer_date,
    status=excluded.status,
    notes=excluded.notes,
    requested_by=excluded.requested_by,
    approved_by=excluded.approved_by,
    completed_by=excluded.completed_by,
    updated_at=excluded.updated_at;

  return v_id;
end;
$function$;

revoke all on function public.restore_v11_branch_transfer_record(jsonb,uuid) from public,anon;
grant execute on function public.restore_v11_branch_transfer_record(jsonb,uuid) to authenticated;
