create table if not exists public.backup_history (
  id uuid primary key default gen_random_uuid(),
  branch_id uuid not null references public.branches(id) on delete cascade,
  action_type text not null default 'backup' check (action_type in ('backup','restore')),
  file_name text not null,
  file_size_bytes bigint not null default 0 check (file_size_bytes >= 0),
  record_count integer not null default 0 check (record_count >= 0),
  table_counts jsonb not null default '{}'::jsonb check (jsonb_typeof(table_counts) = 'object'),
  checksum_sha256 text,
  status text not null default 'completed' check (status in ('completed','partial')),
  created_by uuid not null references auth.users(id) on delete restrict,
  created_at timestamptz not null default now(),
  constraint backup_history_checksum_format check (checksum_sha256 is null or checksum_sha256 ~ '^[0-9a-f]{64}$')
);
create index if not exists backup_history_branch_created_idx
  on public.backup_history(branch_id, created_at desc);
alter table public.backup_history enable row level security;
revoke all on public.backup_history from anon, authenticated;
grant select, insert on public.backup_history to authenticated;
drop policy if exists backup_history_owner_select on public.backup_history;
create policy backup_history_owner_select on public.backup_history
  for select to authenticated using (public.is_owner());
drop policy if exists backup_history_owner_insert on public.backup_history;
create policy backup_history_owner_insert on public.backup_history
  for insert to authenticated with check (public.is_owner() and created_by = (select auth.uid()));
