-- Idempotent replay tests for cashbook and inter-branch transfers.
INSERT INTO auth.users(id) VALUES ('11111111-1111-4111-8111-111111111111') ON CONFLICT(id) DO NOTHING;
INSERT INTO public.branches(id,is_active) VALUES
 ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',true),
 ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',true)
ON CONFLICT(id) DO UPDATE SET is_active=true;

DO $test$
DECLARE
 v_cash uuid := 'cccccccc-cccc-4ccc-8ccc-cccccccccccc';
 v_branch uuid := 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee';
 v_id uuid; v_id2 uuid; v_count integer; v_result jsonb; v_rejected boolean := false;
BEGIN
 v_id := public.create_cashbook_transfer_idempotent(
  'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',CURRENT_DATE,100,'PKR','cash','Cash in Hand','bank','Test Bank','REF-1','offline retry',v_cash,'11111111-1111-4111-8111-111111111112','11111111-1111-4111-8111-111111111113');
 v_id2 := public.create_cashbook_transfer_idempotent(
  'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',CURRENT_DATE,100,'PKR','cash','Cash in Hand','bank','Test Bank','REF-1','offline retry',v_cash,'11111111-1111-4111-8111-111111111112','11111111-1111-4111-8111-111111111113');
 IF v_id<>v_id2 THEN RAISE EXCEPTION 'cashbook retry returned a different transfer'; END IF;
 SELECT count(*) INTO v_count FROM public.transactions WHERE cashbook_transfer_id=v_id;
 IF v_count<>2 OR NOT EXISTS(SELECT 1 FROM public.transactions WHERE id='11111111-1111-4111-8111-111111111112' AND cashbook_transfer_id=v_id) OR NOT EXISTS(SELECT 1 FROM public.transactions WHERE id='11111111-1111-4111-8111-111111111113' AND cashbook_transfer_id=v_id) THEN RAISE EXCEPTION 'cashbook retry duplicated, lost or changed local ledger IDs: %',v_count; END IF;
 BEGIN
  PERFORM public.create_cashbook_transfer_idempotent(
   'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',CURRENT_DATE,101,'PKR','cash','Cash in Hand','bank','Test Bank','REF-1','offline retry',v_cash,'11111111-1111-4111-8111-111111111112','11111111-1111-4111-8111-111111111113');
 EXCEPTION WHEN OTHERS THEN v_rejected:=true;
 END;
 IF NOT v_rejected THEN RAISE EXCEPTION 'cashbook request ID accepted mismatched payload'; END IF;

 v_result:=public.v11_request_branch_transfer_idempotent(
  'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',250,'PKR',CURRENT_DATE,'branch retry',v_branch);
 v_result:=public.v11_request_branch_transfer_idempotent(
  'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',250,'PKR',CURRENT_DATE,'branch retry',v_branch);
 SELECT count(*) INTO v_count FROM public.branch_transfers WHERE id=v_branch;
 IF v_count<>1 THEN RAISE EXCEPTION 'branch request retry created duplicate requests'; END IF;
 PERFORM public.v11_approve_branch_transfer(v_branch);
 PERFORM public.v11_approve_branch_transfer(v_branch);
 PERFORM public.v11_complete_branch_transfer_idempotent(v_branch,'22222222-2222-4222-8222-222222222223','22222222-2222-4222-8222-222222222224');
 PERFORM public.v11_complete_branch_transfer_idempotent(v_branch,'22222222-2222-4222-8222-222222222223','22222222-2222-4222-8222-222222222224');
 SELECT count(*) INTO v_count FROM public.transactions WHERE transfer_id=v_branch;
 IF v_count<>2 OR NOT EXISTS(SELECT 1 FROM public.transactions WHERE id='22222222-2222-4222-8222-222222222223' AND transfer_id=v_branch) OR NOT EXISTS(SELECT 1 FROM public.transactions WHERE id='22222222-2222-4222-8222-222222222224' AND transfer_id=v_branch) THEN RAISE EXCEPTION 'branch completion retry duplicated, lost or changed local ledger IDs: %',v_count; END IF;
END;
$test$;
