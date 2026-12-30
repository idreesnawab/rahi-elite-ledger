-- The refund ledger is an authenticated, branch-scoped table. RLS remains the row-level guard;
-- remove the anonymous role's table-level grants as defense in depth.
REVOKE ALL PRIVILEGES ON TABLE public.customer_refunds FROM anon;
