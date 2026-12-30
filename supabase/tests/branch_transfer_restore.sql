insert into auth.users(id) values ('11111111-1111-4111-8111-111111111111') on conflict(id) do nothing;
insert into public.branches(id,is_active) values
 ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',true),
 ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',true),
 ('cccccccc-cccc-4ccc-8ccc-cccccccccccc',true)
on conflict(id) do nothing;

do $$
declare v_proc regprocedure; v_id uuid; v_record jsonb;
begin
  v_proc := to_regprocedure('public.restore_v11_branch_transfer_record(jsonb,uuid)');
  if v_proc is null then raise exception 'branch transfer restore RPC is missing'; end if;
  if not (select prosecdef from pg_proc where oid=v_proc) then
    raise exception 'branch transfer restore RPC must be SECURITY DEFINER';
  end if;
  if not exists (
    select 1 from pg_proc p
    where p.oid=v_proc
      and array_to_string(p.proconfig,',') like '%search_path=pg_catalog, public, auth%'
  ) then
    raise exception 'branch transfer restore RPC must pin its search_path';
  end if;
  if has_function_privilege('anon',v_proc,'execute') then
    raise exception 'anon must not execute branch transfer restore RPC';
  end if;
  if not has_function_privilege('authenticated',v_proc,'execute') then
    raise exception 'authenticated owner needs RPC execute grant';
  end if;
  v_record := jsonb_build_object(
    'id','dddddddd-dddd-4ddd-8ddd-dddddddddddd',
    'from_branch_id','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
    'to_branch_id','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
    'amount',1250,'currency','PKR','transfer_date','2026-12-25',
    'status','pending','notes','Backup restore test',
    'created_at','2026-12-25T12:00:00Z','updated_at','2026-12-25T12:00:00Z'
  );
  v_id := public.restore_v11_branch_transfer_record(v_record,'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
  if not exists(select 1 from public.branch_transfers where id=v_id and amount=1250 and status='pending') then
    raise exception 'branch transfer restore did not insert the record';
  end if;
  v_record := jsonb_set(v_record,'{amount}','1500'::jsonb);
  perform public.restore_v11_branch_transfer_record(v_record,'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
  if not exists(select 1 from public.branch_transfers where id=v_id and amount=1500) then
    raise exception 'branch transfer restore did not safely update a matching record ID';
  end if;
  begin
    perform public.restore_v11_branch_transfer_record(v_record,'cccccccc-cccc-4ccc-8ccc-cccccccccccc');
    raise exception 'wrong-branch transfer restore was accepted';
  exception when others then
    if sqlerrm='wrong-branch transfer restore was accepted' then raise; end if;
  end;
end $$;
