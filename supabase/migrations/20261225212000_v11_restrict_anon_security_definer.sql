-- Remove inherited anonymous and PUBLIC execution from every SECURITY DEFINER
-- function exposed in public. Explicit grants to authenticated remain unchanged.
-- Trigger-only routines remain non-callable as RPCs unless separately granted.
DO $migration$
DECLARE
  r record;
BEGIN
  FOR r IN
    SELECT p.oid::regprocedure AS function_signature
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND p.prosecdef
  LOOP
    EXECUTE format(
      'REVOKE EXECUTE ON FUNCTION %s FROM anon, PUBLIC',
      r.function_signature
    );
  END LOOP;
END
$migration$;
