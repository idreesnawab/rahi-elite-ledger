-- Server-enforced idempotency for offline cashbook and branch-transfer replay.
BEGIN;

ALTER TABLE public.cashbook_transfers
  ADD COLUMN IF NOT EXISTS request_id uuid;
CREATE UNIQUE INDEX IF NOT EXISTS cashbook_transfers_request_id_uidx
  ON public.cashbook_transfers(request_id) WHERE request_id IS NOT NULL;

CREATE OR REPLACE FUNCTION public.create_cashbook_transfer_idempotent(
 p_branch_id uuid,p_date date,p_amount numeric,p_currency text,
 p_from_type text,p_from_name text,p_to_type text,p_to_name text,
 p_reference text,p_notes text,p_request_id uuid,p_expense_transaction_id uuid,p_income_transaction_id uuid
) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog, public
AS $function$
DECLARE
 v_id uuid; v_from_name text; v_to_name text; v_existing public.cashbook_transfers%ROWTYPE;
 v_date date; v_currency text;
BEGIN
 IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
 IF p_request_id IS NULL OR p_expense_transaction_id IS NULL OR p_income_transaction_id IS NULL OR p_expense_transaction_id=p_income_transaction_id THEN RAISE EXCEPTION 'Stable transfer and ledger IDs required'; END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended(p_request_id::text,0));
 SELECT * INTO v_existing FROM public.cashbook_transfers WHERE request_id=p_request_id;
 IF FOUND THEN
  IF NOT public.v11_has_permission(v_existing.branch_id,'cashbook','add') THEN RAISE EXCEPTION 'Cashbook permission required'; END IF;
  v_from_name:=CASE WHEN p_from_type='cash' THEN 'Cash in Hand' ELSE nullif(trim(p_from_name),'') END;
  v_to_name:=CASE WHEN p_to_type='cash' THEN 'Cash in Hand' ELSE nullif(trim(p_to_name),'') END;
  IF v_existing.branch_id IS DISTINCT FROM p_branch_id
   OR v_existing.transfer_date IS DISTINCT FROM coalesce(p_date,current_date)
   OR v_existing.amount IS DISTINCT FROM p_amount
   OR v_existing.currency IS DISTINCT FROM upper(coalesce(p_currency,''))
   OR v_existing.from_account_type IS DISTINCT FROM p_from_type
   OR v_existing.from_account_name IS DISTINCT FROM v_from_name
   OR v_existing.to_account_type IS DISTINCT FROM p_to_type
   OR v_existing.to_account_name IS DISTINCT FROM v_to_name
   OR v_existing.reference IS DISTINCT FROM nullif(trim(p_reference),'')
   OR v_existing.notes IS DISTINCT FROM nullif(trim(p_notes),'') THEN
    RAISE EXCEPTION 'Transfer request ID was already used with different details';
  END IF;
  IF NOT EXISTS(SELECT 1 FROM public.transactions WHERE id=p_expense_transaction_id AND cashbook_transfer_id=v_existing.id AND type='Expense') OR NOT EXISTS(SELECT 1 FROM public.transactions WHERE id=p_income_transaction_id AND cashbook_transfer_id=v_existing.id AND type='Income') THEN RAISE EXCEPTION 'Transfer request ID was reused with different ledger IDs or incomplete ledger pair'; END IF;
  RETURN v_existing.id;
 END IF;
 IF NOT public.v11_has_permission(p_branch_id,'cashbook','add') THEN RAISE EXCEPTION 'Cashbook add permission required'; END IF;
 IF p_amount IS NULL OR p_amount<=0 THEN RAISE EXCEPTION 'Amount must be greater than zero'; END IF;
 v_currency:=upper(coalesce(p_currency,''));
 IF v_currency NOT IN ('PKR','SAR','USD') THEN RAISE EXCEPTION 'Invalid currency'; END IF;
 IF p_from_type NOT IN ('cash','bank') OR p_to_type NOT IN ('cash','bank') THEN RAISE EXCEPTION 'Invalid account type'; END IF;
 v_from_name:=CASE WHEN p_from_type='cash' THEN 'Cash in Hand' ELSE nullif(trim(p_from_name),'') END;
 v_to_name:=CASE WHEN p_to_type='cash' THEN 'Cash in Hand' ELSE nullif(trim(p_to_name),'') END;
 IF v_from_name IS NULL OR v_to_name IS NULL THEN RAISE EXCEPTION 'Bank account names are required'; END IF;
 IF p_from_type=p_to_type AND lower(v_from_name)=lower(v_to_name) THEN RAISE EXCEPTION 'Choose two different accounts'; END IF;
 v_date:=coalesce(p_date,current_date);
 INSERT INTO public.cashbook_transfers(id,branch_id,transfer_date,amount,currency,from_account_type,from_account_name,to_account_type,to_account_name,reference,notes,created_by,request_id)
 VALUES(p_request_id,p_branch_id,v_date,p_amount,v_currency,p_from_type,v_from_name,p_to_type,v_to_name,nullif(trim(p_reference),''),nullif(trim(p_notes),''),auth.uid(),p_request_id)
 RETURNING id INTO v_id;
 INSERT INTO public.transactions(id,type,amount,currency,transaction_date,description,category,branch_id,account_type,account_name,reference,cashbook_transfer_id)
 VALUES(p_expense_transaction_id,'Expense',p_amount,v_currency,v_date,'Transfer to '||v_to_name,'Cash/Bank Transfer',p_branch_id,p_from_type,v_from_name,nullif(trim(p_reference),''),v_id);
 INSERT INTO public.transactions(id,type,amount,currency,transaction_date,description,category,branch_id,account_type,account_name,reference,cashbook_transfer_id)
 VALUES(p_income_transaction_id,'Income',p_amount,v_currency,v_date,'Transfer from '||v_from_name,'Cash/Bank Transfer',p_branch_id,p_to_type,v_to_name,nullif(trim(p_reference),''),v_id);
 RETURN v_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.v11_request_branch_transfer_idempotent(
 p_from_branch_id uuid,p_to_branch_id uuid,p_amount numeric,p_currency text,
 p_transfer_date date,p_notes text,p_transfer_id uuid
) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog, public
AS $function$
DECLARE v_existing public.branch_transfers%ROWTYPE; v_currency text;
BEGIN
 IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
 IF p_transfer_id IS NULL THEN RAISE EXCEPTION 'Transfer ID required'; END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended(p_transfer_id::text,0));
 SELECT * INTO v_existing FROM public.branch_transfers WHERE id=p_transfer_id;
 IF FOUND THEN
  IF NOT public.is_owner() AND NOT public.v11_is_manager_for_branch(v_existing.from_branch_id) THEN RAISE EXCEPTION 'Source branch manager or owner required'; END IF;
  IF v_existing.from_branch_id IS DISTINCT FROM p_from_branch_id OR v_existing.to_branch_id IS DISTINCT FROM p_to_branch_id
   OR v_existing.amount IS DISTINCT FROM p_amount OR v_existing.currency IS DISTINCT FROM upper(coalesce(p_currency,''))
   OR v_existing.transfer_date IS DISTINCT FROM coalesce(p_transfer_date,current_date)
   OR v_existing.notes IS DISTINCT FROM nullif(trim(p_notes),'') THEN
    RAISE EXCEPTION 'Transfer ID was already used with different details';
  END IF;
  RETURN jsonb_build_object('success',true,'transfer_id',p_transfer_id,'status',v_existing.status,'duplicate',true);
 END IF;
 IF p_from_branch_id IS NULL OR p_to_branch_id IS NULL OR p_from_branch_id=p_to_branch_id THEN RAISE EXCEPTION 'Two different branches are required'; END IF;
 IF NOT public.is_owner() AND NOT public.v11_is_manager_for_branch(p_from_branch_id) THEN RAISE EXCEPTION 'Source branch manager or owner required'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.branches WHERE id=p_to_branch_id AND is_active=true) THEN RAISE EXCEPTION 'Destination branch must be active'; END IF;
 IF p_amount IS NULL OR p_amount<=0 THEN RAISE EXCEPTION 'Transfer amount must be greater than zero'; END IF;
 v_currency:=upper(coalesce(p_currency,''));
 IF v_currency NOT IN ('PKR','SAR','USD') THEN RAISE EXCEPTION 'Unsupported currency'; END IF;
 INSERT INTO public.branch_transfers(id,from_branch_id,to_branch_id,amount,currency,transfer_date,status,notes,requested_by)
 VALUES(p_transfer_id,p_from_branch_id,p_to_branch_id,p_amount,v_currency,coalesce(p_transfer_date,current_date),'pending',nullif(trim(p_notes),''),auth.uid());
 RETURN jsonb_build_object('success',true,'transfer_id',p_transfer_id,'status','pending','duplicate',false);
END;
$function$;

CREATE OR REPLACE FUNCTION public.v11_approve_branch_transfer(p_transfer_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE v_transfer public.branch_transfers%ROWTYPE;
BEGIN
 IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
 SELECT * INTO v_transfer FROM public.branch_transfers WHERE id=p_transfer_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Transfer not found'; END IF;
 IF NOT public.is_owner() AND NOT public.v11_is_manager_for_branch(v_transfer.to_branch_id) THEN RAISE EXCEPTION 'Destination branch manager approval required'; END IF;
 IF v_transfer.status IN ('approved','completed') THEN
  RETURN jsonb_build_object('success',true,'transfer_id',p_transfer_id,'status',v_transfer.status,'duplicate',true);
 END IF;
 IF v_transfer.status <> 'pending' THEN RAISE EXCEPTION 'Only pending transfers can be approved'; END IF;
 UPDATE public.branch_transfers SET status='approved',approved_by=auth.uid(),updated_at=now() WHERE id=p_transfer_id;
 RETURN jsonb_build_object('success',true,'transfer_id',p_transfer_id,'status','approved','duplicate',false);
END;
$function$;

CREATE OR REPLACE FUNCTION public.v11_complete_branch_transfer(p_transfer_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE v_transfer public.branch_transfers%ROWTYPE; v_expense_id uuid; v_income_id uuid; v_count integer;
BEGIN
 IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
 SELECT * INTO v_transfer FROM public.branch_transfers WHERE id=p_transfer_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Transfer not found'; END IF;
 IF NOT public.is_owner() AND NOT public.v11_is_manager_for_branch(v_transfer.from_branch_id) THEN RAISE EXCEPTION 'Source branch manager or owner required'; END IF;
 IF v_transfer.status='completed' THEN
  SELECT count(*),(array_agg(id) FILTER (WHERE type='Expense'))[1],(array_agg(id) FILTER (WHERE type='Income'))[1]
   INTO v_count,v_expense_id,v_income_id FROM public.transactions WHERE transfer_id=p_transfer_id;
  IF v_count<>2 OR v_expense_id IS NULL OR v_income_id IS NULL THEN RAISE EXCEPTION 'Completed transfer ledger pair is incomplete'; END IF;
  RETURN jsonb_build_object('success',true,'transfer_id',p_transfer_id,'expense_transaction_id',v_expense_id,'income_transaction_id',v_income_id,'status','completed','duplicate',true);
 END IF;
 IF v_transfer.status <> 'approved' THEN RAISE EXCEPTION 'Transfer must be approved first'; END IF;
 SELECT count(*) INTO v_count FROM public.transactions WHERE transfer_id=p_transfer_id;
 IF v_count<>0 THEN RAISE EXCEPTION 'Transfer ledger entries already exist'; END IF;
 INSERT INTO public.transactions(type,category,description,amount,transaction_date,currency,branch_id,transfer_id)
 VALUES('Expense','Branch Transfer','Transfer sent to branch '||v_transfer.to_branch_id::text,v_transfer.amount,v_transfer.transfer_date,v_transfer.currency,v_transfer.from_branch_id,p_transfer_id)
 RETURNING id INTO v_expense_id;
 INSERT INTO public.transactions(type,category,description,amount,transaction_date,currency,branch_id,transfer_id)
 VALUES('Income','Branch Transfer','Transfer received from branch '||v_transfer.from_branch_id::text,v_transfer.amount,v_transfer.transfer_date,v_transfer.currency,v_transfer.to_branch_id,p_transfer_id)
 RETURNING id INTO v_income_id;
 UPDATE public.branch_transfers SET status='completed',completed_by=auth.uid(),updated_at=now() WHERE id=p_transfer_id;
 RETURN jsonb_build_object('success',true,'transfer_id',p_transfer_id,'expense_transaction_id',v_expense_id,'income_transaction_id',v_income_id,'status','completed','duplicate',false);
END;
$function$;

REVOKE ALL ON FUNCTION public.create_cashbook_transfer_idempotent(uuid,date,numeric,text,text,text,text,text,text,text,uuid,uuid,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.create_cashbook_transfer_idempotent(uuid,date,numeric,text,text,text,text,text,text,text,uuid,uuid,uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.v11_request_branch_transfer_idempotent(uuid,uuid,numeric,text,date,text,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.v11_request_branch_transfer_idempotent(uuid,uuid,numeric,text,date,text,uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.v11_complete_branch_transfer_idempotent(
 p_transfer_id uuid,p_expense_transaction_id uuid,p_income_transaction_id uuid
) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog, public
AS $function$
DECLARE v_transfer public.branch_transfers%ROWTYPE; v_count integer;
BEGIN
 IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
 IF p_expense_transaction_id IS NULL OR p_income_transaction_id IS NULL OR p_expense_transaction_id=p_income_transaction_id THEN RAISE EXCEPTION 'Stable ledger IDs required'; END IF;
 SELECT * INTO v_transfer FROM public.branch_transfers WHERE id=p_transfer_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Transfer not found'; END IF;
 IF NOT public.is_owner() AND NOT public.v11_is_manager_for_branch(v_transfer.from_branch_id) THEN RAISE EXCEPTION 'Source branch manager or owner required'; END IF;
 SELECT count(*) INTO v_count FROM public.transactions WHERE transfer_id=p_transfer_id;
 IF v_transfer.status='completed' THEN
  IF v_count<>2 OR NOT EXISTS(SELECT 1 FROM public.transactions WHERE id=p_expense_transaction_id AND transfer_id=p_transfer_id AND type='Expense')
   OR NOT EXISTS(SELECT 1 FROM public.transactions WHERE id=p_income_transaction_id AND transfer_id=p_transfer_id AND type='Income') THEN
   RAISE EXCEPTION 'Completed transfer ledger pair does not match the original request';
  END IF;
  RETURN jsonb_build_object('success',true,'transfer_id',p_transfer_id,'expense_transaction_id',p_expense_transaction_id,'income_transaction_id',p_income_transaction_id,'status','completed','duplicate',true);
 END IF;
 IF v_transfer.status<>'approved' OR v_count<>0 THEN RAISE EXCEPTION 'Transfer must be approved and have no existing ledger entries'; END IF;
 INSERT INTO public.transactions(id,type,category,description,amount,transaction_date,currency,branch_id,transfer_id)
 VALUES(p_expense_transaction_id,'Expense','Branch Transfer','Transfer sent to branch '||v_transfer.to_branch_id::text,v_transfer.amount,v_transfer.transfer_date,v_transfer.currency,v_transfer.from_branch_id,p_transfer_id);
 INSERT INTO public.transactions(id,type,category,description,amount,transaction_date,currency,branch_id,transfer_id)
 VALUES(p_income_transaction_id,'Income','Branch Transfer','Transfer received from branch '||v_transfer.from_branch_id::text,v_transfer.amount,v_transfer.transfer_date,v_transfer.currency,v_transfer.to_branch_id,p_transfer_id);
 UPDATE public.branch_transfers SET status='completed',completed_by=auth.uid(),updated_at=now() WHERE id=p_transfer_id;
 RETURN jsonb_build_object('success',true,'transfer_id',p_transfer_id,'expense_transaction_id',p_expense_transaction_id,'income_transaction_id',p_income_transaction_id,'status','completed','duplicate',false);
END;
$function$;
REVOKE ALL ON FUNCTION public.v11_complete_branch_transfer_idempotent(uuid,uuid,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.v11_complete_branch_transfer_idempotent(uuid,uuid,uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.v11_approve_branch_transfer(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.v11_approve_branch_transfer(uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.v11_complete_branch_transfer(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.v11_complete_branch_transfer(uuid) TO authenticated;

COMMIT;
