-- Verify customer deletion is blocked when linked business history exists.
begin;

do $test$
declare
  v_customer_id uuid;
  v_blocked boolean := false;
begin
  insert into public.customers(branch_id, name)
  values ((select id from public.branches limit 1), 'V11 DELETE GUARD TEST')
  returning id into v_customer_id;

  insert into public.bookings(branch_id, customer_id)
  values ((select branch_id from public.customers where id=v_customer_id), v_customer_id);

  begin
    delete from public.customers where id=v_customer_id;
  exception when foreign_key_violation then
    v_blocked := true;
  end;

  if not v_blocked then
    raise exception 'Customer delete was not blocked when a booking was linked';
  end if;

  delete from public.bookings where customer_id=v_customer_id;
  delete from public.customers where id=v_customer_id;
end;
$test$;

rollback;
