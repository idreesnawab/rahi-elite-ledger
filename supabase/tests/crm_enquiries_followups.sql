\set ON_ERROR_STOP on
begin;
do $$ begin
 if to_regclass('public.crm_leads') is null or to_regclass('public.crm_followups') is null then raise exception 'CRM tables missing'; end if;
 if not (select relrowsecurity from pg_class where oid='public.crm_leads'::regclass) then raise exception 'CRM leads RLS disabled'; end if;
 if not (select relrowsecurity from pg_class where oid='public.crm_followups'::regclass) then raise exception 'CRM followups RLS disabled'; end if;
 if has_table_privilege('anon','public.crm_leads','select') then raise exception 'Anonymous CRM access unexpectedly granted'; end if;
 if not has_table_privilege('authenticated','public.crm_leads','select') then raise exception 'Authenticated CRM read grant missing'; end if;
 if (select count(*) from pg_policies where schemaname='public' and tablename='crm_leads')<>4 then raise exception 'CRM lead policies incomplete'; end if;
 if (select count(*) from pg_policies where schemaname='public' and tablename='crm_followups')<>4 then raise exception 'CRM follow-up policies incomplete'; end if;
end $$;
do $$
begin
 if (select count(*) from pg_trigger where tgrelid in ('public.crm_leads'::regclass,'public.crm_followups'::regclass) and not tgisinternal and tgname in ('crm_leads_branch_guard','crm_followups_branch_guard'))<>2 then
  raise exception 'CRM branch integrity triggers missing';
 end if;
end $$;
rollback;
