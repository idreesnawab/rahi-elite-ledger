# Phase H — Customer Portal & WhatsApp Helper

## Delivered on isolated development branch
- Added a standalone authenticated customer portal at `customer-portal.html`.
- Portal sign-in uses existing Supabase Auth. There is no public self-registration or anonymous data access.
- Agency staff with the existing Customers edit permission can provision one authenticated Supabase user UUID against one customer record and disable access later. Access is disabled rather than hard-deleted.
- Added `customer_portal_snapshot()`, a SECURITY DEFINER RPC with a pinned search path. It verifies the authenticated user has one active portal mapping for an active branch and returns only that mapped customer's safe projection.
- Portal projection contains customer name/email, booking service/destination/dates/status, invoice number/service/date/amount/paid/currency/status, flight airline/route/dates/status, and visa country/type/dates/status.
- Explicitly excluded passports, PNRs, applicant identity data, supplier costs, airline costs, commission, internal notes, CRM notes, staff activity and private document files.
- Portal access mappings are intentionally not included in routine branch JSON backups. They are security credentials and must be re-provisioned after recovery rather than silently re-enabling external access.
- Added an editable WhatsApp message helper in CRM with enquiry, booking, document, visa and payment reminder templates. It opens a `wa.me` chat with a prefilled draft; it never sends automatically and requires the staff member to review and press Send in WhatsApp.
- Customer portal page is deliberately network-only and excluded from offline navigation fallback/cache. The staff-side WhatsApp helper is included in the app shell.

## Provisioning requirement
1. The customer must first have an authenticated Supabase Auth account. There is no public sign-up form.
2. An authorized agency user obtains the customer's Auth User UUID from the trusted Supabase Auth user list and links it to the exact customer record in CRM → Customer Portal Access.
3. Give the customer the portal URL `https://rahieliteledger.netlify.app/customer-portal.html` and their account credentials through a trusted channel.
4. Disable access from the CRM panel if the customer should no longer view the portal.

## Verification
- Added static regression checks for the portal's data allowlist, authentication, mapping RLS, RPC grants, manual WhatsApp behavior and network-only portal routing.
- Added isolated PostgreSQL migration/security test for the mapping table and RPC privileges.
- CI workflow now runs the Phase H checks.
- No production Supabase migration, production deploy, customer account provisioning or live customer-data test was performed.
- Live browser testing with a real customer Auth account remains a release acceptance task.

## Security and cost boundary
- No automated WhatsApp Business API or message delivery is included; `wa.me` click-to-chat is free and user-controlled.
- Portal is read-only. Customers cannot edit bookings, invoices, payments or case statuses.
- Portal access is explicitly granted by staff; possession of a customer phone number or email alone does not grant access.
- Existing production data and the production `main` branch remain untouched.
