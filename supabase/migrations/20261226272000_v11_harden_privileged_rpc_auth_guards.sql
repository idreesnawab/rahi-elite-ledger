-- Add explicit authenticated-session checks to privileged accounting RPCs.
-- These RPCs remain SECURITY DEFINER because they perform atomic multi-table
-- accounting operations; each now verifies auth.uid() before reading or writing.
BEGIN;

CREATE OR REPLACE FUNCTION public.create_supplier_bill(
  p_supplier_id uuid, p_bill_no text, p_bill_date date,
  p_amount numeric, p_currency text, p_notes text
) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE
  v_bill_id uuid;
  v_currency text;
  v_branch_id uuid;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  SELECT branch_id INTO v_branch_id
  FROM public.suppliers WHERE id = p_supplier_id;

  IF NOT FOUND THEN RAISE EXCEPTION 'Supplier not found'; END IF;
  IF NOT public.v11_has_permission(v_branch_id, 'supplier_bills', 'add') THEN
    RAISE EXCEPTION 'Manager or owner access required';
  END IF;
  IF p_amount IS NULL OR p_amount <= 0 THEN
    RAISE EXCEPTION 'Bill amount must be greater than zero';
  END IF;

  v_currency := upper(trim(COALESCE(p_currency, 'PKR')));
  IF v_currency NOT IN ('PKR','SAR','USD') THEN
    RAISE EXCEPTION 'Unsupported currency';
  END IF;

  INSERT INTO public.supplier_bills (
    supplier_id, branch_id, bill_no, bill_type, bill_date,
    total_amount, paid_amount, currency, status, notes, created_by
  )
  VALUES (
    p_supplier_id, v_branch_id, NULLIF(trim(p_bill_no), ''), 'regular',
    COALESCE(p_bill_date, CURRENT_DATE), p_amount, 0, v_currency,
    'Pending', NULLIF(trim(p_notes), ''), auth.uid()
  )
  RETURNING id INTO v_bill_id;

  RETURN jsonb_build_object('success', true, 'bill_id', v_bill_id, 'branch_id', v_branch_id);
END;
$function$;

CREATE OR REPLACE FUNCTION public.pay_supplier_bill(
  p_bill_id uuid, p_amount numeric, p_payment_date date,
  p_payment_method text, p_reference text, p_notes text, p_request_id uuid
) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE
  v_bill public.supplier_bills%ROWTYPE;
  v_existing public.supplier_payments%ROWTYPE;
  v_transaction_id uuid;
  v_payment_id uuid;
  v_balance numeric;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;
  IF p_request_id IS NULL THEN RAISE EXCEPTION 'Payment request ID required'; END IF;
  IF p_amount IS NULL OR p_amount <= 0 THEN
    RAISE EXCEPTION 'Payment amount must be greater than zero';
  END IF;

  PERFORM pg_advisory_xact_lock(hashtextextended(p_request_id::text, 0));
  SELECT * INTO v_existing FROM public.supplier_payments
  WHERE idempotency_key = p_request_id;

  IF FOUND THEN
    IF NOT public.v11_has_permission(v_existing.branch_id, 'supplier_payments', 'add') THEN
      RAISE EXCEPTION 'Branch access denied';
    END IF;
    RETURN jsonb_build_object(
      'payment_id', v_existing.id, 'transaction_id', v_existing.transaction_id, 'duplicate', true
    );
  END IF;

  SELECT * INTO v_bill FROM public.supplier_bills WHERE id = p_bill_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Supplier bill not found'; END IF;
  IF NOT public.v11_has_permission(v_bill.branch_id, 'supplier_payments', 'add') THEN
    RAISE EXCEPTION 'Manager or owner access required';
  END IF;
  IF upper(coalesce(v_bill.currency, '')) NOT IN ('PKR','SAR','USD') THEN
    RAISE EXCEPTION 'Unsupported bill currency';
  END IF;

  v_balance := v_bill.total_amount - v_bill.paid_amount;
  IF p_amount > v_balance THEN RAISE EXCEPTION 'Payment exceeds outstanding balance'; END IF;

  INSERT INTO public.transactions (
    type, category, description, amount, transaction_date, currency, branch_id, transfer_id
  )
  VALUES (
    'Expense', 'Supplier Payment',
    'Payment for supplier bill ' || COALESCE(v_bill.bill_no, v_bill.id::text),
    p_amount, COALESCE(p_payment_date, CURRENT_DATE), upper(v_bill.currency), v_bill.branch_id, NULL
  )
  RETURNING id INTO v_transaction_id;

  INSERT INTO public.supplier_payments (
    supplier_id, bill_id, amount, currency, payment_date, payment_method,
    reference, notes, transaction_id, created_by, idempotency_key, branch_id
  )
  VALUES (
    v_bill.supplier_id, v_bill.id, p_amount, upper(v_bill.currency),
    COALESCE(p_payment_date, CURRENT_DATE), NULLIF(trim(p_payment_method), ''),
    NULLIF(trim(p_reference), ''), NULLIF(trim(p_notes), ''),
    v_transaction_id, auth.uid(), p_request_id, v_bill.branch_id
  )
  RETURNING id INTO v_payment_id;

  UPDATE public.supplier_bills
  SET paid_amount = paid_amount + p_amount,
      status = CASE
        WHEN paid_amount + p_amount >= total_amount THEN 'Paid'
        WHEN paid_amount + p_amount > 0 THEN 'Partial'
        ELSE 'Pending'
      END
  WHERE id = v_bill.id;

  RETURN jsonb_build_object(
    'payment_id', v_payment_id, 'transaction_id', v_transaction_id, 'duplicate', false
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.v11_approve_branch_transfer(p_transfer_id uuid)
RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE
  v_transfer public.branch_transfers%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  SELECT * INTO v_transfer FROM public.branch_transfers WHERE id=p_transfer_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Transfer not found'; END IF;
  IF NOT public.is_owner() AND NOT public.v11_is_manager_for_branch(v_transfer.to_branch_id) THEN
    RAISE EXCEPTION 'Destination branch manager approval required';
  END IF;
  IF v_transfer.status <> 'pending' THEN
    RAISE EXCEPTION 'Only pending transfers can be approved';
  END IF;
  UPDATE public.branch_transfers
  SET status='approved', approved_by=auth.uid(), updated_at=now()
  WHERE id=p_transfer_id;
  RETURN jsonb_build_object('success',true,'transfer_id',p_transfer_id,'status','approved');
END;
$function$;

CREATE OR REPLACE FUNCTION public.v11_complete_branch_transfer(p_transfer_id uuid)
RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE
  v_transfer public.branch_transfers%ROWTYPE;
  v_expense_id uuid;
  v_income_id uuid;
  v_count integer;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  SELECT * INTO v_transfer FROM public.branch_transfers WHERE id=p_transfer_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Transfer not found'; END IF;
  IF NOT public.is_owner() AND NOT public.v11_is_manager_for_branch(v_transfer.from_branch_id) THEN
    RAISE EXCEPTION 'Source branch manager or owner required';
  END IF;
  IF v_transfer.status <> 'approved' THEN RAISE EXCEPTION 'Transfer must be approved first'; END IF;

  SELECT count(*) INTO v_count FROM public.transactions WHERE transfer_id=p_transfer_id;
  IF v_count <> 0 THEN RAISE EXCEPTION 'Transfer ledger entries already exist'; END IF;

  INSERT INTO public.transactions(
    type,category,description,amount,transaction_date,currency,branch_id,transfer_id
  )
  VALUES(
    'Expense','Branch Transfer','Transfer sent to branch '||v_transfer.to_branch_id::text,
    v_transfer.amount,v_transfer.transfer_date,v_transfer.currency,v_transfer.from_branch_id,p_transfer_id
  ) RETURNING id INTO v_expense_id;

  INSERT INTO public.transactions(
    type,category,description,amount,transaction_date,currency,branch_id,transfer_id
  )
  VALUES(
    'Income','Branch Transfer','Transfer received from branch '||v_transfer.from_branch_id::text,
    v_transfer.amount,v_transfer.transfer_date,v_transfer.currency,v_transfer.to_branch_id,p_transfer_id
  ) RETURNING id INTO v_income_id;

  UPDATE public.branch_transfers
  SET status='completed',completed_by=auth.uid(),updated_at=now()
  WHERE id=p_transfer_id;

  RETURN jsonb_build_object(
    'success',true,'transfer_id',p_transfer_id,
    'expense_transaction_id',v_expense_id,'income_transaction_id',v_income_id,'status','completed'
  );
END;
$function$;

-- This SECURITY DEFINER function is a trigger-only validator, not an RPC.
-- Trigger execution does not require callers to hold EXECUTE on the trigger function.
REVOKE EXECUTE ON FUNCTION public.v11_validate_linked_branch_records() FROM PUBLIC, anon, authenticated;

COMMIT;
