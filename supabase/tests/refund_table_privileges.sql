DO $$
BEGIN
  IF has_table_privilege('anon', 'public.customer_refunds', 'SELECT')
     OR has_table_privilege('anon', 'public.customer_refunds', 'INSERT')
     OR has_table_privilege('anon', 'public.customer_refunds', 'UPDATE')
     OR has_table_privilege('anon', 'public.customer_refunds', 'DELETE') THEN
    RAISE EXCEPTION 'Anonymous role still has customer_refunds table privileges';
  END IF;

  IF NOT has_table_privilege('authenticated', 'public.customer_refunds', 'SELECT') THEN
    RAISE EXCEPTION 'Authenticated role lost required customer_refunds SELECT privilege';
  END IF;
END;
$$;
