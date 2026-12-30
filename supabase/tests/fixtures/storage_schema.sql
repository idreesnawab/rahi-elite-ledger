create schema if not exists storage;
create table if not exists storage.buckets(id text primary key,name text not null unique,public boolean not null default false,file_size_limit bigint,allowed_mime_types text[]);
create table if not exists storage.objects(id uuid primary key default gen_random_uuid(),bucket_id text references storage.buckets(id),name text not null,created_at timestamptz not null default now(),updated_at timestamptz not null default now());
alter table storage.objects enable row level security;
