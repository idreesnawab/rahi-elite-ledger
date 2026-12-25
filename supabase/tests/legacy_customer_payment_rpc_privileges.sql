DO $$
DECLARE
  v_legacy regprocedure := to_regprocedure('public.receive_customer_payment(uuid,numeric,date,text,text,text)');
  v_idempotent regprocedure := to_regprocedure('public.receive_customer_payment(uuid,numeric,date,text,text,text,uuid)');
BEGIN
  IF v_legacy IS NULL OR v_idempotent IS NULL THEN
    RAISE EXCEPTION 'Expected customer payment RPC overloads are missing';
  END IF;
  IF has_function_privilege('authenticated', v_legacy, 'EXECUTE') THEN
    RAISE EXCEPTION 'Legacy non-idempotent payment RPC must not be executable by authenticated';
  END IF;
  IF has_function_privilege('anon', v_legacy, 'EXECUTE') THEN
    RAISE EXCEPTION 'Legacy non-idempotent payment RPC must not be executable by anon';
  END IF;
  IF NOT has_function_privilege('authenticated', v_idempotent, 'EXECUTE') THEN
    RAISE EXCEPTION 'Idempotent V11 payment RPC must remain executable by authenticated';
  END IF;
  IF has_function_privilege('anon', v_idempotent, 'EXECUTE') THEN
    RAISE EXCEPTION 'Idempotent V11 payment RPC must not be executable by anon';
  END IF;
END $$;
