-- Tighten anonymous RPC access for the V11 accounting functions.
revoke all on function public.receive_customer_payment(uuid,numeric,date,text,text,text) from anon, public;
grant execute on function public.receive_customer_payment(uuid,numeric,date,text,text,text) to authenticated;

revoke all on function public.receive_customer_payment(uuid,numeric,date,text,text,text,uuid) from anon, public;
grant execute on function public.receive_customer_payment(uuid,numeric,date,text,text,text,uuid) to authenticated;

revoke all on function public.refund_customer_payment(uuid,numeric,date,text,text,text,uuid) from anon, public;
grant execute on function public.refund_customer_payment(uuid,numeric,date,text,text,text,uuid) to authenticated;

revoke all on function public.restore_customer_refund_record(jsonb) from anon, public;
grant execute on function public.restore_customer_refund_record(jsonb) to authenticated;

-- This is a trigger-only function; direct RPC execution is not needed.
revoke all on function public.protect_customer_refund_parent_links() from anon, authenticated, public;
