-- Restrict the obsolete non-idempotent customer payment RPC overload.
-- The V11 frontend exclusively calls the request-id overload, which supports
-- idempotency and remains executable by authenticated users.
REVOKE EXECUTE ON FUNCTION public.receive_customer_payment(uuid, numeric, date, text, text, text) FROM authenticated;
REVOKE EXECUTE ON FUNCTION public.receive_customer_payment(uuid, numeric, date, text, text, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.receive_customer_payment(uuid, numeric, date, text, text, text, uuid) TO authenticated;
