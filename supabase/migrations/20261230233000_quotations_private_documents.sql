-- Phase E: branch-scoped travel quotations and private customer document metadata/storage.
create table if not exists public.travel_quotes (
 id uuid primary key default gen_random_uuid(),
 branch_id uuid not null references public.branches(id) on delete cascade,
 customer_id uuid not null,
 quote_number text not null,
 quote_date date not null default current_date,
 valid_until date,
 destination text,
 currency text not null default 'PKR' check(currency in ('PKR','SAR','USD')),
 items jsonb not null default '[]'::jsonb check(jsonb_typeof(items)='array'),
 subtotal numeric(14,2) not null default 0 check(subtotal>=0),
 discount numeric(14,2) not null default 0 check(discount>=0 and discount<=subtotal),
 total numeric(14,2) not null default 0 check(total>=0),
 status text not null default 'draft' check(status in ('draft','sent','accepted','rejected','expired','converted')),
 notes text,
 converted_booking_id uuid,
 created_by uuid not null references auth.users(id),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 unique(branch_id,quote_number),
 constraint travel_quotes_total_matches check(total=subtotal-discount),
 constraint travel_quotes_customer_branch_fk foreign key(customer_id,branch_id) references public.customers(id,branch_id) on delete restrict,
 constraint travel_quotes_booking_branch_fk foreign key(converted_booking_id,branch_id) references public.bookings(id,branch_id) on delete restrict,
 constraint travel_quotes_dates check(valid_until is null or valid_until>=quote_date)
);
create table if not exists public.agency_documents (
 id uuid primary key default gen_random_uuid(),
 branch_id uuid not null references public.branches(id) on delete cascade,
 customer_id uuid,
 booking_id uuid,
 document_type text not null check(length(trim(document_type)) between 1 and 80),
 document_name text not null check(length(trim(document_name)) between 1 and 180),
 reference_number text,
 issue_date date,
 expiry_date date,
 file_name text,
 file_path text,
 mime_type text,
 file_size_bytes bigint check(file_size_bytes is null or file_size_bytes between 0 and 26214400),
 notes text,
 created_by uuid not null references auth.users(id),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint agency_documents_customer_branch_fk foreign key(customer_id,branch_id) references public.customers(id,branch_id) on delete restrict,
 constraint agency_documents_booking_branch_fk foreign key(booking_id,branch_id) references public.bookings(id,branch_id) on delete restrict,
 constraint agency_documents_dates check(expiry_date is null or issue_date is null or expiry_date>=issue_date)
);
create or replace function public.v11_validate_quote_document_links() returns trigger
language plpgsql security invoker set search_path=public,pg_temp as $fn$
declare v_customer uuid;
begin
 if tg_table_name='travel_quotes' then
  new.updated_at=now();
 elsif tg_table_name='agency_documents' then
  if new.booking_id is not null then
   select b.customer_id into v_customer from public.bookings b where b.id=new.booking_id and b.branch_id=new.branch_id;
   if not found then raise exception 'Document booking must belong to the same branch'; end if;
   if new.customer_id is null then new.customer_id=v_customer;
   elsif new.customer_id<>v_customer then raise exception 'Document customer must match its booking customer'; end if;
  end if;
  new.updated_at=now();
 end if;
 return new;
end $fn$;
drop trigger if exists travel_quotes_updated_at_guard on public.travel_quotes;
create trigger travel_quotes_updated_at_guard before insert or update on public.travel_quotes for each row execute function public.v11_validate_quote_document_links();
drop trigger if exists agency_documents_branch_link_guard on public.agency_documents;
create trigger agency_documents_branch_link_guard before insert or update on public.agency_documents for each row execute function public.v11_validate_quote_document_links();
create index if not exists travel_quotes_branch_date_idx on public.travel_quotes(branch_id,quote_date desc);
create index if not exists travel_quotes_customer_idx on public.travel_quotes(customer_id);
create index if not exists agency_documents_branch_created_idx on public.agency_documents(branch_id,created_at desc);
create index if not exists agency_documents_customer_idx on public.agency_documents(customer_id);
create index if not exists agency_documents_booking_idx on public.agency_documents(booking_id);
alter table public.travel_quotes enable row level security;
alter table public.agency_documents enable row level security;
revoke all on public.travel_quotes,public.agency_documents from public,anon;
grant select,insert,update,delete on public.travel_quotes,public.agency_documents to authenticated;
drop policy if exists travel_quotes_select on public.travel_quotes;
create policy travel_quotes_select on public.travel_quotes for select to authenticated using(public.v11_has_permission(branch_id,'bookings','view'));
drop policy if exists travel_quotes_insert on public.travel_quotes;
create policy travel_quotes_insert on public.travel_quotes for insert to authenticated with check(public.v11_has_permission(branch_id,'bookings','add') and created_by=(select auth.uid()));
drop policy if exists travel_quotes_update on public.travel_quotes;
create policy travel_quotes_update on public.travel_quotes for update to authenticated using(public.v11_has_permission(branch_id,'bookings','edit')) with check(public.v11_has_permission(branch_id,'bookings','edit'));
drop policy if exists travel_quotes_delete on public.travel_quotes;
create policy travel_quotes_delete on public.travel_quotes for delete to authenticated using(public.v11_has_permission(branch_id,'bookings','delete'));
drop policy if exists agency_documents_select on public.agency_documents;
create policy agency_documents_select on public.agency_documents for select to authenticated using(public.v11_has_permission(branch_id,'customers','view'));
drop policy if exists agency_documents_insert on public.agency_documents;
create policy agency_documents_insert on public.agency_documents for insert to authenticated with check(public.v11_has_permission(branch_id,'customers','add') and created_by=(select auth.uid()));
drop policy if exists agency_documents_update on public.agency_documents;
create policy agency_documents_update on public.agency_documents for update to authenticated using(public.v11_has_permission(branch_id,'customers','edit')) with check(public.v11_has_permission(branch_id,'customers','edit'));
drop policy if exists agency_documents_delete on public.agency_documents;
create policy agency_documents_delete on public.agency_documents for delete to authenticated using(public.v11_has_permission(branch_id,'customers','delete'));
-- Private bucket: object paths are {branch_uuid}/{document_uuid}/{filename}.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('rahi-private-documents','rahi-private-documents',false,26214400,array['application/pdf','image/jpeg','image/png','image/webp'])
on conflict(id) do update set public=false,file_size_limit=26214400,allowed_mime_types=excluded.allowed_mime_types;
drop policy if exists rahi_private_documents_read on storage.objects;
create policy rahi_private_documents_read on storage.objects for select to authenticated using(bucket_id='rahi-private-documents' and exists(select 1 from public.agency_documents d where d.id::text=split_part(name,'/',2) and d.branch_id::text=split_part(name,'/',1) and public.v11_has_permission(d.branch_id,'customers','view')));
drop policy if exists rahi_private_documents_insert on storage.objects;
create policy rahi_private_documents_insert on storage.objects for insert to authenticated with check(bucket_id='rahi-private-documents' and exists(select 1 from public.agency_documents d where d.id::text=split_part(name,'/',2) and d.branch_id::text=split_part(name,'/',1) and public.v11_has_permission(d.branch_id,'customers','add')));
drop policy if exists rahi_private_documents_update on storage.objects;
create policy rahi_private_documents_update on storage.objects for update to authenticated using(bucket_id='rahi-private-documents' and exists(select 1 from public.agency_documents d where d.id::text=split_part(name,'/',2) and d.branch_id::text=split_part(name,'/',1) and public.v11_has_permission(d.branch_id,'customers','edit'))) with check(bucket_id='rahi-private-documents' and exists(select 1 from public.agency_documents d where d.id::text=split_part(name,'/',2) and d.branch_id::text=split_part(name,'/',1) and public.v11_has_permission(d.branch_id,'customers','edit')));
drop policy if exists rahi_private_documents_delete on storage.objects;
create policy rahi_private_documents_delete on storage.objects for delete to authenticated using(bucket_id='rahi-private-documents' and exists(select 1 from public.agency_documents d where d.id::text=split_part(name,'/',2) and d.branch_id::text=split_part(name,'/',1) and public.v11_has_permission(d.branch_id,'customers','delete')));
