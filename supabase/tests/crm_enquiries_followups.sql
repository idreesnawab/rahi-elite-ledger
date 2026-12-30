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
end $;
-- Verify database-enforced branch boundaries for customer links and follow-ups.
do $
declare b1 uuid:=gen_random_uuid(); b2 uuid:=gen_random_uuid(); c1 uuid:=gen_random_uuid(); l1 uuid:=gen_random_uuid();
begin
 insert into auth.users(id) values('11111111-1111-4111-8111-111111111111') on conflict do nothing;
 insert into public.branches(id) values(b1),(b2);
 insert into public.customers(id,branch_id,name) values(c1,b1,'CRM test customer');
 begin
  insert into public.crm_leads(id,branch_id,customer_id,customer_name,created_by)
  values(gen_random_uuid(),b2,c1,'Wrong branch link',auth.uid());
  raise exception 'Cross-branch customer link was unexpectedly accepted';
 exception when others then
  if sqlerrm not like 'CRM customer must belong to the same branch%' then raise; end if;
 end;
 insert into public.crm_leads(id,branch_id,customer_id,customer_name,created_by)
 values(l1,b1,c1,'Valid CRM lead',auth.uid());
 begin
  insert into public.crm_followups(branch_id,lead_id,due_at,title,created_by)
  values(b2,l1,now(),'Wrong branch follow-up',auth.uid());
  raise exception 'Cross-branch follow-up was unexpectedly accepted';
 exception when others then
  if sqlerrm not like 'CRM follow-up must belong to the same branch%' then raise; end if;
 end;
end $;
rollback;
