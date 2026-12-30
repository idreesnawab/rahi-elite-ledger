do $$
begin
 if not exists(select 1 from pg_class where oid='public.travel_quotes'::regclass and relrowsecurity) then raise exception 'travel_quotes RLS disabled'; end if;
 if not exists(select 1 from pg_class where oid='public.agency_documents'::regclass and relrowsecurity) then raise exception 'agency_documents RLS disabled'; end if;
 if has_table_privilege('anon','public.travel_quotes','select') or has_table_privilege('anon','public.agency_documents','select') then raise exception 'anon must not read quotations or documents'; end if;
 if (select count(*) from pg_policies where schemaname='public' and tablename='travel_quotes')<>4 then raise exception 'quotation RLS policy set incomplete'; end if;
 if (select count(*) from pg_policies where schemaname='public' and tablename='agency_documents')<>4 then raise exception 'document RLS policy set incomplete'; end if;
 if not exists(select 1 from storage.buckets where id='rahi-private-documents' and public=false and file_size_limit=26214400) then raise exception 'private document bucket missing or misconfigured'; end if;
 if (select count(*) from pg_policies where schemaname='storage' and tablename='objects' and policyname like 'rahi_private_documents_%')<>4 then raise exception 'private document storage policies incomplete'; end if;
end $$;
