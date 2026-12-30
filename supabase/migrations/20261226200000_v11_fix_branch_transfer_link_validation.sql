-- Fix branch-transfer linked-record validation.
-- The previous trigger assigned numeric amount and text currency into a UUID variable,
-- causing every completed transfer ledger insert to fail with invalid UUID syntax.
CREATE OR REPLACE FUNCTION public.v11_validate_linked_branch_records()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE
    v_branch uuid;
    v_customer uuid;
    v_transfer_amount numeric;
    v_transfer_currency text;
BEGIN
    IF TG_TABLE_NAME = 'bookings' THEN
        IF NEW.customer_id IS NOT NULL THEN
            SELECT branch_id INTO v_branch FROM public.customers WHERE id = NEW.customer_id;
            IF FOUND AND NEW.branch_id IS DISTINCT FROM v_branch THEN
                RAISE EXCEPTION 'V11 SECURITY: Booking and customer must belong to the same branch.';
            END IF;
        END IF;
    ELSIF TG_TABLE_NAME = 'invoices' THEN
        IF NEW.customer_id IS NOT NULL THEN
            SELECT branch_id INTO v_branch FROM public.customers WHERE id = NEW.customer_id;
            IF FOUND AND NEW.branch_id IS DISTINCT FROM v_branch THEN
                RAISE EXCEPTION 'V11 SECURITY: Invoice and customer branch mismatch.';
            END IF;
        END IF;
        IF NEW.booking_id IS NOT NULL THEN
            SELECT branch_id, customer_id INTO v_branch, v_customer FROM public.bookings WHERE id = NEW.booking_id;
            IF FOUND THEN
                IF NEW.branch_id IS DISTINCT FROM v_branch THEN
                    RAISE EXCEPTION 'V11 SECURITY: Invoice and booking branch mismatch.';
                END IF;
                IF NEW.customer_id IS NOT NULL AND v_customer IS NOT NULL AND NEW.customer_id IS DISTINCT FROM v_customer THEN
                    RAISE EXCEPTION 'V11 SECURITY: Invoice customer does not match booking customer.';
                END IF;
            END IF;
        END IF;
    ELSIF TG_TABLE_NAME = 'tickets' THEN
        IF NEW.customer_id IS NOT NULL THEN
            SELECT branch_id INTO v_branch FROM public.customers WHERE id = NEW.customer_id;
            IF FOUND AND NEW.branch_id IS DISTINCT FROM v_branch THEN
                RAISE EXCEPTION 'V11 SECURITY: Ticket and customer branch mismatch.';
            END IF;
        END IF;
        IF NEW.booking_id IS NOT NULL THEN
            SELECT branch_id, customer_id INTO v_branch, v_customer FROM public.bookings WHERE id = NEW.booking_id;
            IF FOUND THEN
                IF NEW.branch_id IS DISTINCT FROM v_branch THEN
                    RAISE EXCEPTION 'V11 SECURITY: Ticket and booking branch mismatch.';
                END IF;
                IF NEW.customer_id IS NOT NULL AND v_customer IS NOT NULL AND NEW.customer_id IS DISTINCT FROM v_customer THEN
                    RAISE EXCEPTION 'V11 SECURITY: Ticket customer does not match booking customer.';
                END IF;
            END IF;
        END IF;
    ELSIF TG_TABLE_NAME = 'visas' THEN
        IF NEW.customer_id IS NOT NULL THEN
            SELECT branch_id INTO v_branch FROM public.customers WHERE id = NEW.customer_id;
            IF FOUND AND NEW.branch_id IS DISTINCT FROM v_branch THEN
                RAISE EXCEPTION 'V11 SECURITY: Visa and customer branch mismatch.';
            END IF;
        END IF;
    ELSIF TG_TABLE_NAME = 'supplier_bills' THEN
        SELECT branch_id INTO v_branch FROM public.suppliers WHERE id = NEW.supplier_id;
        IF FOUND AND NEW.branch_id IS DISTINCT FROM v_branch THEN
            RAISE EXCEPTION 'V11 SECURITY: Supplier bill and supplier branch mismatch.';
        END IF;
    ELSIF TG_TABLE_NAME = 'supplier_payments' THEN
        SELECT branch_id, supplier_id INTO v_branch, v_customer FROM public.supplier_bills WHERE id = NEW.bill_id;
        IF NEW.bill_id IS NOT NULL AND FOUND THEN
            IF NEW.branch_id IS DISTINCT FROM v_branch THEN
                RAISE EXCEPTION 'V11 SECURITY: Supplier payment and bill branch mismatch.';
            END IF;
            IF NEW.supplier_id IS DISTINCT FROM v_customer THEN
                RAISE EXCEPTION 'V11 SECURITY: Payment supplier does not match bill supplier.';
            END IF;
        END IF;
        SELECT branch_id INTO v_branch FROM public.suppliers WHERE id = NEW.supplier_id;
        IF FOUND AND NEW.branch_id IS DISTINCT FROM v_branch THEN
            RAISE EXCEPTION 'V11 SECURITY: Supplier payment and supplier branch mismatch.';
        END IF;
    ELSIF TG_TABLE_NAME = 'customer_payments' THEN
        IF NEW.invoice_id IS NOT NULL THEN
            SELECT branch_id, customer_id INTO v_branch, v_customer FROM public.invoices WHERE id = NEW.invoice_id;
            IF FOUND THEN
                IF NEW.branch_id IS DISTINCT FROM v_branch THEN
                    RAISE EXCEPTION 'V11 SECURITY: Customer payment and invoice branch mismatch.';
                END IF;
                IF NEW.customer_id IS NOT NULL AND v_customer IS NOT NULL AND NEW.customer_id IS DISTINCT FROM v_customer THEN
                    RAISE EXCEPTION 'V11 SECURITY: Payment customer does not match invoice customer.';
                END IF;
            END IF;
        END IF;
        IF NEW.customer_id IS NOT NULL THEN
            SELECT branch_id INTO v_branch FROM public.customers WHERE id = NEW.customer_id;
            IF FOUND AND NEW.branch_id IS DISTINCT FROM v_branch THEN
                RAISE EXCEPTION 'V11 SECURITY: Customer payment and customer branch mismatch.';
            END IF;
        END IF;
    ELSIF TG_TABLE_NAME = 'transactions' THEN
        IF NEW.customer_id IS NOT NULL THEN
            SELECT branch_id INTO v_branch FROM public.customers WHERE id = NEW.customer_id;
            IF FOUND AND NEW.branch_id IS DISTINCT FROM v_branch THEN
                RAISE EXCEPTION 'V11 SECURITY: Transaction and customer branch mismatch.';
            END IF;
        END IF;
        IF NEW.booking_id IS NOT NULL THEN
            SELECT branch_id, customer_id INTO v_branch, v_customer FROM public.bookings WHERE id = NEW.booking_id;
            IF FOUND THEN
                IF NEW.branch_id IS DISTINCT FROM v_branch THEN
                    RAISE EXCEPTION 'V11 SECURITY: Transaction and booking branch mismatch.';
                END IF;
                IF NEW.customer_id IS NOT NULL AND v_customer IS NOT NULL AND NEW.customer_id IS DISTINCT FROM v_customer THEN
                    RAISE EXCEPTION 'V11 SECURITY: Transaction customer does not match booking customer.';
                END IF;
            END IF;
        END IF;
        IF NEW.transfer_id IS NOT NULL THEN
            SELECT
                CASE
                    WHEN lower(NEW.type) = 'expense' THEN from_branch_id
                    WHEN lower(NEW.type) = 'income' THEN to_branch_id
                    ELSE NULL
                END,
                amount,
                currency
            INTO v_branch, v_transfer_amount, v_transfer_currency
            FROM public.branch_transfers
            WHERE id = NEW.transfer_id;
            IF FOUND THEN
                IF v_branch IS NULL OR NEW.branch_id IS DISTINCT FROM v_branch THEN
                    RAISE EXCEPTION 'V11 SECURITY: Transfer transaction has incorrect branch or type.';
                END IF;
                IF NEW.amount IS DISTINCT FROM v_transfer_amount THEN
                    RAISE EXCEPTION 'V11 SECURITY: Transfer transaction amount mismatch.';
                END IF;
                IF NEW.currency IS DISTINCT FROM v_transfer_currency THEN
                    RAISE EXCEPTION 'V11 SECURITY: Transfer transaction currency mismatch.';
                END IF;
            END IF;
        END IF;
    END IF;
    RETURN NEW;
END;
$function$;
