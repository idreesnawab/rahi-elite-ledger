-- Regression test for the V11 branch-transfer linked-record guard.
-- The CI fixture provides the V11 tables; the migration under test replaces the trigger function.
DROP TRIGGER IF EXISTS uat_branch_transfer_validation ON public.transactions;
CREATE TRIGGER uat_branch_transfer_validation
BEFORE INSERT OR UPDATE ON public.transactions
FOR EACH ROW EXECUTE FUNCTION public.v11_validate_linked_branch_records();

DO $test$
DECLARE
    v_from uuid;
    v_to uuid;
    v_transfer uuid;
    v_count integer;
    v_rejected boolean;
BEGIN
    INSERT INTO public.branches(is_active) VALUES (true) RETURNING id INTO v_from;
    INSERT INTO public.branches(is_active) VALUES (true) RETURNING id INTO v_to;

    INSERT INTO public.branch_transfers(from_branch_id,to_branch_id,amount,currency,transfer_date,status)
    VALUES (v_from,v_to,1250.00,'PKR',CURRENT_DATE,'approved')
    RETURNING id INTO v_transfer;

    INSERT INTO public.transactions(type,category,description,amount,transaction_date,currency,branch_id,transfer_id)
    VALUES ('Expense','Branch Transfer','UAT source transfer',1250.00,CURRENT_DATE,'PKR',v_from,v_transfer);

    INSERT INTO public.transactions(type,category,description,amount,transaction_date,currency,branch_id,transfer_id)
    VALUES ('Income','Branch Transfer','UAT destination transfer',1250.00,CURRENT_DATE,'PKR',v_to,v_transfer);

    SELECT count(*) INTO v_count FROM public.transactions WHERE transfer_id=v_transfer;
    IF v_count <> 2 THEN
        RAISE EXCEPTION 'FAIL: expected two valid transfer ledger entries, got %',v_count;
    END IF;

    v_rejected := false;
    BEGIN
        INSERT INTO public.transactions(type,category,description,amount,transaction_date,currency,branch_id,transfer_id)
        VALUES ('Expense','Branch Transfer','UAT invalid amount',1249.00,CURRENT_DATE,'PKR',v_from,v_transfer);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM = 'TEST_EXPECTED_FAILURE_NOT_RAISED' THEN RAISE; END IF;
        v_rejected := true;
    END;
    IF NOT v_rejected THEN RAISE EXCEPTION 'FAIL: transfer amount mismatch was accepted'; END IF;

    v_rejected := false;
    BEGIN
        INSERT INTO public.transactions(type,category,description,amount,transaction_date,currency,branch_id,transfer_id)
        VALUES ('Expense','Branch Transfer','UAT invalid currency',1250.00,CURRENT_DATE,'USD',v_from,v_transfer);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM = 'TEST_EXPECTED_FAILURE_NOT_RAISED' THEN RAISE; END IF;
        v_rejected := true;
    END;
    IF NOT v_rejected THEN RAISE EXCEPTION 'FAIL: transfer currency mismatch was accepted'; END IF;

    v_rejected := false;
    BEGIN
        INSERT INTO public.transactions(type,category,description,amount,transaction_date,currency,branch_id,transfer_id)
        VALUES ('Expense','Branch Transfer','UAT invalid branch',1250.00,CURRENT_DATE,'PKR',v_to,v_transfer);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM = 'TEST_EXPECTED_FAILURE_NOT_RAISED' THEN RAISE; END IF;
        v_rejected := true;
    END;
    IF NOT v_rejected THEN RAISE EXCEPTION 'FAIL: transfer branch mismatch was accepted'; END IF;
END
$test$;

DROP TRIGGER IF EXISTS uat_branch_transfer_validation ON public.transactions;
