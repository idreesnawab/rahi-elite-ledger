-- Align SECURITY DEFINER accounting RPCs with the per-member permission matrix.
-- This grants no new default access: v11_has_permission preserves owner/manager defaults
-- and requires an explicit saved permission for staff.
do $migration$
declare
  r record;
  v_definition text;
  v_original text;
begin
  for r in
    select p.oid, p.proname, pg_get_function_identity_arguments(p.oid) as args
    from pg_proc p
    join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public'
      and (
        p.proname in ('create_supplier_bill','pay_supplier_bill','refund_customer_payment')
        or (p.proname='receive_customer_payment' and pg_get_function_identity_arguments(p.oid) in (
          'p_invoice_id uuid, p_amount numeric, p_payment_date date, p_payment_method text, p_reference text, p_notes text',
          'p_invoice_id uuid, p_amount numeric, p_payment_date date, p_payment_method text, p_reference text, p_notes text, p_request_id uuid'
        ))
      )
  loop
    v_definition := pg_get_functiondef(r.oid);
    v_original := v_definition;

    if r.proname='create_supplier_bill' then
      v_definition := replace(v_definition,
        'IF NOT public.v11_can_manage_branch(v_branch_id) THEN',
        'IF NOT public.v11_has_permission(v_branch_id, ''supplier_bills'', ''add'') THEN');
      v_definition := replace(v_definition,
        'if not public.v11_can_manage_branch(v_branch_id) then',
        'if not public.v11_has_permission(v_branch_id, ''supplier_bills'', ''add'') then');
    elsif r.proname='pay_supplier_bill' then
      v_definition := replace(v_definition,
        'IF NOT public.v11_can_manage_branch(v_existing.branch_id) THEN',
        'IF NOT public.v11_has_permission(v_existing.branch_id, ''supplier_payments'', ''add'') THEN');
      v_definition := replace(v_definition,
        'IF NOT public.v11_can_manage_branch(v_bill.branch_id) THEN',
        'IF NOT public.v11_has_permission(v_bill.branch_id, ''supplier_payments'', ''add'') THEN');
      v_definition := replace(v_definition,
        'if not public.v11_can_manage_branch(v_existing.branch_id) then raise exception ''Branch access denied''; end if;',
        'if not public.v11_has_permission(v_existing.branch_id, ''supplier_payments'', ''add'') then raise exception ''Branch access denied''; end if;');
      v_definition := replace(v_definition,
        'if not public.v11_can_manage_branch(v_bill.branch_id) then',
        'if not public.v11_has_permission(v_bill.branch_id, ''supplier_payments'', ''add'') then');
    elsif r.proname='receive_customer_payment' then
      v_definition := replace(v_definition,
        'IF NOT public.v11_can_manage_branch(v_invoice.branch_id) THEN',
        'IF NOT public.v11_has_permission(v_invoice.branch_id, ''customer_payments'', ''add'') THEN');
      v_definition := replace(v_definition,
        'IF NOT public.v11_can_manage_branch(v_existing.branch_id) THEN',
        'IF NOT public.v11_has_permission(v_existing.branch_id, ''customer_payments'', ''add'') THEN');
      v_definition := replace(v_definition,
        'if not public.v11_can_manage_branch(v_invoice.branch_id) then',
        'if not public.v11_has_permission(v_invoice.branch_id, ''customer_payments'', ''add'') then');
      v_definition := replace(v_definition,
        'if not public.v11_can_manage_branch(v_existing.branch_id) then raise exception ''Branch access denied''; end if;',
        'if not public.v11_has_permission(v_existing.branch_id, ''customer_payments'', ''add'') then raise exception ''Branch access denied''; end if;');
      v_definition := replace(v_definition,
        'if not public.v11_can_manage_branch(v_invoice.branch_id) then raise exception ''Manager or owner access required''; end if;',
        'if not public.v11_has_permission(v_invoice.branch_id, ''customer_payments'', ''add'') then raise exception ''Customer payment permission required''; end if;');
    elsif r.proname='refund_customer_payment' then
      v_definition := replace(v_definition,
        'if not public.v11_can_manage_branch(v_existing_branch) then raise exception ''Branch access denied''; end if;',
        'if not public.v11_has_permission(v_existing_branch, ''customer_refunds'', ''add'') then raise exception ''Branch access denied''; end if;');
      v_definition := replace(v_definition,
        'if not public.v11_can_manage_branch(v_payment.branch_id) then',
        'if not public.v11_has_permission(v_payment.branch_id, ''customer_refunds'', ''add'') then');
    end if;

    if v_definition = v_original then
      raise exception 'No permission guard was updated for %.%', r.proname, r.args;
    end if;
    execute v_definition;
  end loop;
end;
$migration$;
