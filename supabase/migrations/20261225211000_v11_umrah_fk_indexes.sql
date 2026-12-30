-- Cover Umrah foreign keys with indexes for efficient branch-scoped joins and deletes.
create index if not exists umrah_cases_group_branch_idx on public.umrah_cases(group_id,branch_id);
create index if not exists umrah_cases_invoice_branch_idx on public.umrah_cases(invoice_id,branch_id);
create index if not exists umrah_groups_created_by_idx on public.umrah_groups(created_by);
create index if not exists umrah_pilgrims_branch_idx on public.umrah_pilgrims(branch_id);
create index if not exists umrah_pilgrims_case_branch_idx on public.umrah_pilgrims(umrah_case_id,branch_id);
create index if not exists umrah_arrangements_created_by_idx on public.umrah_arrangements(created_by);
create index if not exists umrah_arrangements_case_branch_idx on public.umrah_arrangements(umrah_case_id,branch_id);
