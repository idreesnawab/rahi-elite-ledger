# Phase E — Quotations and Document Centre

# Phase E — quotations and document centre

Implemented on the isolated development branch only.

- Branch-scoped travel quotations with customer link, quote date/expiry, destination, multi-line items, currency, subtotal, discount, total, lifecycle status, search/filter, edit/delete and print/PDF output.
- Accepted quotations can be converted into existing V11 bookings. Conversion creates no payment or accounting posting; the quote is linked to the new booking to prevent a repeat conversion.
- Branch-scoped customer/booking document register with type, reference, issue/expiry dates, notes and optional private attachment.
- Attachments use a non-public Supabase Storage bucket, 25 MB limit, allow-listed PDF/JPEG/PNG/WebP types and short-lived signed links. Storage RLS checks the branch and existing customer permission family.
- Quotation and document metadata use the encrypted IndexedDB/outbox pipeline and remain available offline after device unlock. File upload/open requires internet; first login and cross-device sync also require connectivity.
- No existing accounting tables or production data are changed. Migration must be applied only through the controlled release process after tests; it has not been applied to production Supabase.
- All quotation values are reference-only until the normal V11 booking/invoice/payment workflow is used.
