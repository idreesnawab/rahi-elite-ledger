do $$
declare v_proc regprocedure;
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
end $$;
